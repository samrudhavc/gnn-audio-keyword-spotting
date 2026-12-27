"""Resumable full SHD test evaluation of integer Conv1-4 + mean pool + FP32 head.

Run from SW/. Progress is atomically checkpointed after every sample. No model
training or quantization is performed. Optional --limit is useful for timing.
"""
import argparse
import json
import os
import time
from pathlib import Path

import torch
import yaml
import dotmap
from torch_geometric.utils import add_self_loops, remove_self_loops
from data.dataset import SpikingDS
from models.recognition import LNRecognition
from tiny_conv1_integer_reference import divide_even
from tiny_four_layer_reference import fixed_layer

ROOT=Path(__file__).resolve().parent
OUT=ROOT.parent/'HW/verification/tiny_pool/shd_test_progress.json'
CKPT=ROOT/'checkpoints/tiny_aug/quantized/best_model_tiny_quantized.ckpt'


def load_net(config_path):
    cfg=dotmap.DotMap(yaml.safe_load(config_path.read_text()))
    net=LNRecognition(config=cfg)
    for i in range(1,5):
        layer=getattr(net.model,f'conv{i}')
        layer.qlinear=torch.nn.Linear(layer.input_dim,layer.output_dim)
    state=torch.load(CKPT,map_location='cpu',weights_only=False)['state_dict']
    net.load_state_dict(state,strict=True);net.eval()
    return cfg,net.model


def integer_conv_and_pool(net,data,graph_feature_quantization='pytorch'):
    edges,_=remove_self_loops(data.edge_index)
    edges,_=add_self_loops(edges,num_nodes=data.num_nodes)
    source,target=edges
    times=torch.round(data.pos[:,0]*1_000_000).to(torch.int64)
    channels=torch.round(data.pos[:,1]*700).to(torch.int64)
    dt=times[target]-times[source]
    offset=channels[source]-channels[target]
    if graph_feature_quantization=='pytorch':
        x=net.conv1.observer_input.quantize_tensor(data.x).to(torch.int64)
    elif graph_feature_quantization=='rtl_rational':
        # Mirror feature_gen_tiny_absolute: recover integer rounded means from
        # normalized float32 features, then use QMAX/denominator ties-to-even.
        mean_t=torch.round(data.x[:,0].to(torch.float64)*1_000_000).to(torch.int64)
        mean_f=torch.round(data.x[:,1].to(torch.float64)*700).to(torch.int64)
        qt=divide_even(mean_t*65535,1_000_000).clamp(0,65535)
        qf=divide_even(mean_f*65535,700).clamp(0,65535)
        x=torch.stack((qt,qf),dim=1)
    elif graph_feature_quantization=='rtl_integer_mean':
        # Match feature_gen_tiny_absolute exactly: accumulate absolute source
        # coordinates for each non-self edge, round each positive mean with
        # std::round semantics (half upward), then apply rational Q16 quant.
        edge_source,edge_target=data.edge_index
        counts=torch.zeros(data.num_nodes,dtype=torch.int64)
        sum_t=torch.zeros_like(counts);sum_f=torch.zeros_like(counts)
        counts.scatter_add_(0,edge_target,torch.ones_like(edge_target,dtype=torch.int64))
        sum_t.scatter_add_(0,edge_target,times[edge_source])
        sum_f.scatter_add_(0,edge_target,channels[edge_source])
        mean_t=torch.zeros_like(counts);mean_f=torch.zeros_like(counts)
        connected=counts>0
        mean_t[connected]=(sum_t[connected]+counts[connected]//2)//counts[connected]
        mean_f[connected]=(sum_f[connected]+counts[connected]//2)//counts[connected]
        qt=divide_even(mean_t*65535,1_000_000).clamp(0,65535)
        qf=divide_even(mean_f*65535,700).clamp(0,65535)
        x=torch.stack((qt,qf),dim=1)
    else:
        raise ValueError(f'unknown graph feature quantization {graph_feature_quantization!r}')
    msg=torch.cat((x[source,:2],
        divide_even(dt*2**32,20000*int(net.conv1.qscale_in))[:,None],
        divide_even((offset+100)*2**32,200*int(net.conv1.qscale_in))[:,None]),dim=1)
    acc=msg @ net.conv1.qlinear.weight.to(torch.int64).T + net.conv1.qlinear.bias.to(torch.int64)
    q=(divide_even(acc*int(net.conv1.qscale_m),2**32)+int(net.conv1.observer_output.zero_point)).clamp(0,255)
    x=torch.full((data.num_nodes,8),int(net.conv1.observer_output.zero_point),dtype=torch.int64)
    x.scatter_reduce_(0,target[:,None].expand(-1,8),q,reduce='amax',include_self=True)
    for layer in range(2,5):
        x=fixed_layer(getattr(net,f'conv{layer}'),x,source,target,dt,offset)
    pooled=divide_even(x.sum(dim=0),data.num_nodes).clamp(0,255).to(torch.float32)
    deq=net.conv4.observer_output.dequantize_tensor(pooled)
    logits=net.fc2(torch.relu(net.fc1(deq)))
    return x,pooled,logits


def save(doc):
    tmp=OUT.with_suffix('.json.tmp')
    tmp.write_text(json.dumps(doc,separators=(',',':'))+'\n')
    os.replace(tmp,OUT)


def summarize(records):
    if not records:return {}
    total=len(records)
    pyt_correct=sum(r['pytorch']==r['label'] for r in records)
    hw_correct=sum(r['integer']==r['label'] for r in records)
    agreement=sum(r['pytorch']==r['integer'] for r in records)
    integer_matrix=[[0 for _ in range(20)] for _ in range(20)]
    pytorch_matrix=[[0 for _ in range(20)] for _ in range(20)]
    for r in records:
        integer_matrix[r['label']][r['integer']]+=1
        pytorch_matrix[r['label']][r['pytorch']]+=1
    return {'completed':total,'pytorch_correct':pyt_correct,'integer_correct':hw_correct,
        'prediction_agreement':agreement,'pytorch_accuracy':pyt_correct/total,
        'integer_accuracy':hw_correct/total,'agreement_rate':agreement/total,
        'pytorch_mean_cross_entropy':sum(r.get('pytorch_loss',0.0) for r in records)/total,
        'integer_mean_cross_entropy':sum(r.get('integer_loss',0.0) for r in records)/total,
        'samples_with_any_pool_byte_difference':sum(r['pool_mismatch_channels']>0 for r in records),
        'total_pool_byte_channel_differences':sum(r['pool_mismatch_channels'] for r in records),
        'maximum_pool_byte_absolute_difference':max(r.get('pool_max_abs_difference',0) for r in records),
        'maximum_logit_absolute_difference':max(r['max_abs_logit_delta'] for r in records),
        'mean_max_logit_absolute_difference':sum(r.get('mean_abs_logit_delta',0.0) for r in records)/total,
        'pytorch_confusion_matrix_rows_true_columns_predicted':pytorch_matrix,
        'integer_confusion_matrix_rows_true_columns_predicted':integer_matrix}


def main():
    global OUT
    ap=argparse.ArgumentParser();ap.add_argument('--limit',type=int,default=0);ap.add_argument('--progress',type=Path,default=OUT)
    ap.add_argument('--config',type=Path,default=ROOT/'configs/digits_tiny_aug.yaml')
    ap.add_argument('--graph-feature-quantization',choices=('pytorch','rtl_rational','rtl_integer_mean'),default='pytorch')
    args=ap.parse_args();OUT=args.progress
    torch.set_num_threads(1)
    cfg,net=load_net(args.config)
    files=sorted((ROOT/'datasets/hdspikes/processed/test').glob('*.pt'),key=lambda p:int(p.stem))
    doc={'checkpoint':str(CKPT.relative_to(ROOT)),'checkpoint_sha256':__import__('hashlib').sha256(CKPT.read_bytes()).hexdigest(),
         'config':str(args.config.relative_to(ROOT) if args.config.is_relative_to(ROOT) else args.config),
         'graph_feature_quantization':args.graph_feature_quantization,
         'total_samples':len(files),'records':[]}
    if OUT.exists():
        old=json.loads(OUT.read_text())
        if (old.get('checkpoint')==doc['checkpoint'] and old.get('total_samples')==len(files)
            and old.get('config')==doc['config']
            and old.get('graph_feature_quantization')==doc['graph_feature_quantization']):doc=old
    done={r['sample'] for r in doc['records']}
    target_files=files[:args.limit] if args.limit else files
    t0=time.monotonic();added=0
    for index,path in enumerate(target_files):
        sample=int(path.stem)
        if sample in done:continue
        data=SpikingDS(files=[str(path)],config=cfg,train=False)[0]
        data.batch=torch.zeros(data.num_nodes,dtype=torch.long)
        with torch.no_grad():
            hwx,hwpool,hwlogits=integer_conv_and_pool(net,data,args.graph_feature_quantization)
            original=data.clone()
            for layer in range(1,5):original.x=getattr(net,f'conv{layer}')(original)
            torch_pool=net.pooling(original,net.conv4.observer_output)
            torch_logits=net.fc2(torch.relu(net.fc1(torch_pool)))
        py_q=net.conv4.observer_output.quantize_tensor(torch_pool).round().clamp(0,255).to(torch.int64)
        integer_pool=divide_even(hwx.sum(dim=0),data.num_nodes).clamp(0,255)
        label=int(data.y.item())
        pyt_loss=float(torch.nn.functional.cross_entropy(torch_logits.reshape(1,-1),data.y.reshape(1).long()))
        int_loss=float(torch.nn.functional.cross_entropy(hwlogits.reshape(1,-1),data.y.reshape(1).long()))
        logit_delta=(hwlogits-torch_logits).abs()
        row={'sample':sample,'label':int(data.y.item()),'events':int(data.num_nodes),
             'pytorch':int(torch_logits.argmax()),'integer':int(hwlogits.argmax()),
             'pool_mismatch_channels':int(integer_pool.ne(py_q).sum()),
             'pool_max_abs_difference':int((integer_pool-py_q).abs().max()),
             'pytorch_loss':pyt_loss,'integer_loss':int_loss}
        row['max_abs_logit_delta']=float(logit_delta.max())
        row['mean_abs_logit_delta']=float(logit_delta.mean())
        doc['records'].append(row);doc['records'].sort(key=lambda r:r['sample']);added+=1
        doc['summary']=summarize(doc['records']);doc['updated_unix']=int(time.time());save(doc)
        if added==1 or added%10==0:
            print(f"progress={len(doc['records'])}/{len(files)} sample={sample} label={row['label']} pytorch={row['pytorch']} integer={row['integer']} agreement={row['pytorch']==row['integer']} elapsed_s={time.monotonic()-t0:.1f}",flush=True)
    doc['summary']=summarize(doc['records']);save(doc)
    print(json.dumps(doc['summary'],indent=2),flush=True)

if __name__=='__main__':main()
