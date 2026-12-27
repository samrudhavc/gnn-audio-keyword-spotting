#ifndef TINY_CLASSIFIER_H
#define TINY_CLASSIFIER_H
#include <stdint.h>
typedef struct {
    float dequantized[64];
    float fc1[64];
    float relu[64];
    float logits[20];
    int prediction;
} tiny_classifier_result;
void tiny_classify(const uint8_t pooled[64], tiny_classifier_result *result);
#endif
