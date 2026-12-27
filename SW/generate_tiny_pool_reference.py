"""Export independent sample pooling and unmodified FP32 head references."""
import json
import argparse
from pathlib import Path
import torch
from data.dataset import SpikingDS
from tiny_four_layer_reference import BASE, WORK, load_model, read_words, unpack, write_rows
from tiny_conv1_integer_reference import divide_even

OUT = Path(__file__).resolve().parent.parent/'HW/verification/tiny_pool'


def header(model):
    path=Path(__file__).resolve().parent/'ps_classifier/tiny_classifier_params.h'
    path.parent.mkdir(parents=True,exist_ok=True)
    assert tuple(model.fc1.weight.shape)==(64,64) and tuple(model.fc1.bias.shape)==(64,)
    assert tuple(model.fc2.weight.shape)==(20,64) and tuple(model.fc2.bias.shape)==(20,)
    assert int(model.conv4.observer_output.zero_point)==118
    assert abs(float(model.conv4.observer_output.scale)-0.09917560964822769)<1e-10
    def arr(name,tensor):
        data=tensor.detach().cpu().reshape(-1).tolist()
        return f'static const float {name}[{len(data)}] = {{\n'+''.join(f'{float(x).hex()}f,\n' for x in data)+'};\n'
    text='#ifndef TINY_CLASSIFIER_PARAMS_H\n#define TINY_CLASSIFIER_PARAMS_H\n'
    text+=f'#define CONV4_OUTPUT_SCALE {float(model.conv4.observer_output.scale).hex()}f\n'
    text+=f'#define CONV4_OUTPUT_ZERO {int(model.conv4.observer_output.zero_point)}\n'
    for name in ('fc1','fc2'):
        layer=getattr(model,name)
        text+=arr(name+'_weight',layer.weight)+arr(name+'_bias',layer.bias)
    path.write_text(text+'#endif\n')


def stages(model, pooled):
    deq=model.conv4.observer_output.dequantize_tensor(pooled.to(torch.float32))
    fc1=model.fc1(deq)
    relu=torch.relu(fc1)
    logits=model.fc2(relu)
    return {'pooled':pooled.to(torch.int64).tolist(),'dequantized':deq.tolist(),
            'fc1':fc1.tolist(),'relu':relu.tolist(),'logits':logits.tolist(),
            'prediction':int(logits.argmax())}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--config',type=Path,default=Path(__file__).resolve().parent/'configs/digits_tiny_aug.yaml')
    parser.add_argument('--base-dir',type=Path,default=BASE)
    parser.add_argument('--conv-dir',type=Path,default=WORK)
    parser.add_argument('--output-dir',type=Path,default=OUT)
    parser.add_argument('--skip-header',action='store_true')
    parser.add_argument('--datasets',nargs='+',default=['integrated_directed','random','sample_0','sample_1','sample_2'])
    args=parser.parse_args()
    torch.set_num_threads(1)
    cfg,model=load_model(args.config)
    args.output_dir.mkdir(parents=True,exist_ok=True)
    if not args.skip_header: header(model)
    report={}
    with torch.no_grad():
        for name in args.datasets:
            events=read_words(args.base_dir/name/'events.mem')
            x=unpack(read_words(args.conv_dir/name/'conv4.mem'),64)
            assert len(events)==len(x)
            start=0; rows=[]
            for i,event in enumerate(events):
                if event & 2:
                    part=x[start:i+1]
                    assert len(part)>0
                    rows.append(divide_even(part.sum(dim=0),len(part)).clamp(0,255))
                    start=i+1
            assert start==len(events)
            pooled=torch.stack(rows)
            write_rows(args.output_dir/name/'pooled.mem',pooled)
            item={'samples':len(rows),'events':len(events)}
            if name.startswith('sample_'):
                sample=int(name.split('_')[1])
                data=SpikingDS(files=[str(Path(__file__).resolve().parent/f'datasets/hdspikes/processed/test/{sample}.pt')],config=cfg,train=False)[0]
                data.batch=torch.zeros(data.num_nodes,dtype=torch.long)
                for layer in range(1,5): data.x=getattr(model,f'conv{layer}')(data)
                original_mean=data.x.mean(dim=0).clamp(0,255).round().to(torch.int64)
                hardware_mean=pooled[0]
                item.update({'label':int(data.y.item()),'integer_conv':stages(model,hardware_mean),
                             'pytorch_conv':stages(model,original_mean)})
                item['pool_difference_count']=int((hardware_mean!=original_mean).sum())
                item['pool_max_abs_difference']=int((hardware_mean-original_mean).abs().max())
                # Isolate pooling implementation differences on identical Conv4 inputs.
                torch_mean=x.to(torch.float32).mean(dim=0).clamp(0,255).round().to(torch.int64)
                item['same_input_pool_mismatches']=int((torch_mean!=hardware_mean).sum())
                print(name,'label',item['label'],'integer_prediction',item['integer_conv']['prediction'],
                      'pytorch_prediction',item['pytorch_conv']['prediction'],
                      'pool_delta_count',item['pool_difference_count'],'same_input_mismatches',item['same_input_pool_mismatches'],flush=True)
            else: print(name,'events',len(events),'samples',len(rows),flush=True)
            report[name]=item
    (args.output_dir/'classifier_reference.json').write_text(json.dumps(report,indent=2)+'\n')
    print('wrote', args.output_dir, flush=True)


if __name__=='__main__': main()
