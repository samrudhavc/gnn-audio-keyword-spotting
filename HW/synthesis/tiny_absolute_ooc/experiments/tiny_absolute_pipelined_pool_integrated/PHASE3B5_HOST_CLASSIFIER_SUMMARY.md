# Phase 3B.5 host classifier verification

The unchanged host C classifier was run on the three actual pooled vectors captured from the Phase 3B.5 integrated RTL. The verifier read `results/pool_captures/sample_{0,1,2}_pipelined_pool.mem`; it did not regenerate or alter those captures, classifier parameters, or reference fixtures.

## Result

- Pooled bytes compared: **192**, with zero mismatches against both integer and PyTorch pooled references.
- Numerical checks: **1,470**, zero errors, tolerance `1e-4`.
- Maximum absolute logit difference against either reference: **7.6571e-6**.
- Actual host predictions match the Phase 3A protected host results, integer references, and PyTorch references for all three samples.

| SHD sample | Label | Host prediction | Phase 3A prediction | Numerical result | Classification result |
|---|---:|---:|---:|---|---|
| 0 | 10 | 10 | 10 | Pass | Correct |
| 1 | 11 | 18 | 18 | Pass | Misclassified by model, same as protected baseline |
| 2 | 7 | 7 | 7 | Pass | Correct |

The sample 1 label miss is a model classification error, not an RTL or host numerical mismatch. All three stages (dequantized features, FC1, ReLU, and FC2 logits) are within tolerance and prediction identity is preserved.

Maximum absolute deltas by stage:

| Stage | Max delta vs integer | Max delta vs PyTorch |
|---|---:|---:|
| Dequantized features | 4.7669e-9 | 4.7669e-9 |
| FC1 | 2.8603e-6 | 2.8603e-6 |
| ReLU | 2.8603e-6 | 2.8603e-6 |
| FC2 logits | 7.6571e-6 | 7.6571e-6 |

## Reproduction

From the timing worktree root:

```bash
python3 HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_pool_integrated/verify_phase3b5_pool_host.py
```

The existing host executable was reused from the Phase 3A integration results. Its tracked C sources and classifier parameter header remain unchanged. Full numerical details are in `results/host_classifier/phase3b5_host_classifier.json`; the separate `PHASE3B5_HOST_CLASSIFIER_SHA256SUMS.txt` records the verifier, result, captures, and inputs.
