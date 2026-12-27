"""Compare host C intermediate FP32 values with checkpoint PyTorch values."""
import json
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parent.parent
WORK=ROOT/'HW/verification/tiny_pool'


def main():
    report=json.loads((WORK/'classifier_reference.json').read_text())
    max_errors_integer={key:0.0 for key in ('dequantized','fc1','relu','logits')}
    max_errors_pytorch={key:0.0 for key in ('dequantized','fc1','relu','logits')}
    checks=0
    rtl_pool_errors=0
    for name in ('sample_0','sample_1','sample_2'):
        expected=report[name]['integer_conv']
        rtl_path=WORK/'sim'/f'{name}_rtl.mem'
        raw=int(rtl_path.read_text().strip(),16)
        rtl_pooled=[(raw>>(8*c))&255 for c in range(64)]
        diffs=[a-b for a,b in zip(rtl_pooled,expected['pooled'])]
        sample_pool_errors=sum(v!=0 for v in diffs)
        rtl_pool_errors+=sample_pool_errors
        assert sample_pool_errors==0,(name,sample_pool_errors,max(map(abs,diffs)))
        result=subprocess.run([str(WORK/'build/tiny_classifier_host')],input=' '.join(map(str,rtl_pooled))+'\n',text=True,capture_output=True,check=True)
        got=json.loads(result.stdout)
        pytorch=report[name]['pytorch_conv']
        for key in max_errors_integer:
            assert len(got[key])==len(expected[key])==len(pytorch[key])
            error_i=max(abs(a-b) for a,b in zip(got[key],expected[key]))
            error_p=max(abs(a-b) for a,b in zip(got[key],pytorch[key]))
            max_errors_integer[key]=max(max_errors_integer[key],error_i)
            max_errors_pytorch[key]=max(max_errors_pytorch[key],error_p)
            assert error_i<1e-4,(name,'integer',key,error_i)
            assert error_p<1e-4,(name,'pytorch',key,error_p)
            checks+=2*len(got[key])
        assert got['prediction']==expected['prediction'],(name,'rtl',got['prediction'],expected['prediction'])
        checks+=1
        assert got['prediction']==pytorch['prediction'],(name,'pytorch',got['prediction'],pytorch['prediction'])
        checks+=1
        print(name,'label',report[name]['label'],'integer_prediction',expected['prediction'],
              'pytorch_prediction',pytorch['prediction'],'rtl_c_prediction',got['prediction'],
              'rtl_pool_mismatches',sample_pool_errors,
              'max_logit_error_vs_integer',max(abs(a-b) for a,b in zip(got['logits'],expected['logits'])),
              'max_logit_error_vs_pytorch',max(abs(a-b) for a,b in zip(got['logits'],pytorch['logits'])))
    print('RTL_HOST_CLASSIFIER checks',checks,'rtl_pool_mismatches',rtl_pool_errors,
          'max_errors_vs_integer',max_errors_integer,'max_errors_vs_pytorch',max_errors_pytorch,'errors 0')


def compare_reference_only():
    """Keep the original direct PyTorch vs C comparison available for diagnosis."""
    report=json.loads((WORK/'classifier_reference.json').read_text())
    for name in ('sample_0','sample_1','sample_2'):
        for path in ('integer_conv','pytorch_conv'):
            expected=report[name][path]
            result=subprocess.run([str(WORK/'build/tiny_classifier_host')],input=' '.join(map(str,expected['pooled']))+'\n',text=True,capture_output=True,check=True)
            got=json.loads(result.stdout)
            assert got['prediction']==expected['prediction'],(name,path)
            assert max(abs(a-b) for a,b in zip(got['logits'],expected['logits']))<1e-4
    print('HOST_CLASSIFIER checks',checks,'max_errors',max_errors,'errors 0')


if __name__=='__main__': main()
