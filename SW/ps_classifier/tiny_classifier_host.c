#include "tiny_classifier.h"
#include <stdio.h>
#include <stdint.h>

static void vector(const char *name,const float *x,int n) {
    printf("\"%s\":[",name);
    for(int i=0;i<n;i++) printf(i ? ",%.9g" : "%.9g",(double)x[i]);
    printf("],");
}
int main(void) {
    uint8_t input[64]; unsigned value;
    tiny_classifier_result result;
    for(int i=0;i<64;i++) {
        if(scanf("%u",&value)!=1 || value>255) {fprintf(stderr,"Expected 64 byte values\n"); return 2;}
        input[i]=(uint8_t)value;
    }
    tiny_classify(input,&result);
    printf("{"); vector("dequantized",result.dequantized,64); vector("fc1",result.fc1,64);
    vector("relu",result.relu,64); vector("logits",result.logits,20);
    printf("\"prediction\":%d}\n",result.prediction);
    return 0;
}
