#include "tiny_classifier.h"
#include "tiny_classifier_params.h"
#include <float.h>

_Static_assert(sizeof(float)==4 && FLT_RADIX==2 && FLT_MANT_DIG==24,
               "Tiny classifier requires IEEE-754 binary32 float");

void tiny_classify(const uint8_t pooled[64], tiny_classifier_result *r) {
    for (int i=0;i<64;i++) r->dequantized[i]=((float)pooled[i]-CONV4_OUTPUT_ZERO)*CONV4_OUTPUT_SCALE;
    for (int o=0;o<64;o++) {
        float sum=fc1_bias[o];
        for (int i=0;i<64;i++) sum+=fc1_weight[o*64+i]*r->dequantized[i];
        r->fc1[o]=sum;
        r->relu[o]=sum>0.0f ? sum : 0.0f;
    }
    r->prediction=0;
    for (int o=0;o<20;o++) {
        float sum=fc2_bias[o];
        for (int i=0;i<64;i++) sum+=fc2_weight[o*64+i]*r->relu[i];
        r->logits[o]=sum;
        if (o && sum>r->logits[r->prediction]) r->prediction=o;
    }
}
