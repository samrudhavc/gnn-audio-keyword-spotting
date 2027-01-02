# Phase 3C.5 actual captures through the protected host classifier

Phase 3C.6 ran `python3 -B host.py` from this directory. GCC 15.3.1 compiled the unchanged host using the documented Phase 2 flags also used for the protected host workflow. The available preceding host verifier is named verify_phase3b5_pool_host.py. It reused a binary. This run built a fresh binary in a unique directory.

```bash
gcc -std=c11 -O2 -ffp-contract=off -Wall -Wextra -Werror SW/ps_classifier/tiny_classifier.c SW/ps_classifier/tiny_classifier_host.c -lm -o HW/synthesis/tiny_absolute_ooc/experiments/tiny_absolute_pipelined_feature_integrated/phase3c6/runs/host_m9z2w_aw/classifier
```

The input came from each original full simulation's pool1.mem. Each 128-digit record matched the saved Phase 3C.5 compact copy. The least significant byte is channel 0. The prior sample_0 capture used the successful retry. Labels and predictions were read independently from the saved references and classifier output.

| SHD index | Label | C prediction | Capture file SHA256 |
|---|---:|---:|---|
| 0 | 10 | 10 | c6fd5a8ee3f7fa5b802dead4bfcd2f499a2aacc4d43a2718c2f347b72780f729 |
| 1 | 11 | 18 | c44d4a35727c9f0e374980d7592112427edeaa88839ad2b1c716d5d04d3c1078 |
| 2 | 7 | 7 | 238c144d06dcfb3306fe7ed0bbcf96480621fc8b0652011eccdf56858183af0d |

All 2,052 comparisons passed. The 192 unique bytes were checked against Phase 3B captures, integer .mem and both integer and PyTorch JSON arrays (768 byte comparisons). Against the two independent reference paths, dequantization, FC1 and ReLU each contributed 384 scalar checks and FC2 contributed 120. Maximum absolute differences were 4.76685e-9, 2.86030e-6, 2.86030e-6 and 7.65703125e-6 respectively, below the strict 1e-4 threshold. Twelve prediction checks cover both references, prior host output and argmax recomputed from C logits. File identity checks are additional. Sample 1 is a known model miss. No ARM execution or full-dataset accuracy claim. See host.json for all outputs and hashes.

```text
deee2fa0261b17420000f05819683d5edb476e82448d66880b3bec293ac8fb4c  SW/ps_classifier/tiny_classifier.c
9177fab52fe39416e39d4054174f10063774f4fa2102d42dc5f21d2d0eb81308  SW/ps_classifier/tiny_classifier.h
65172d8898ed6b42535d9dab891d98fdb24d1b9dfbd09890cfd679ce0ca1fbf0  SW/ps_classifier/tiny_classifier_host.c
7f0f83e4960af95e3d5c9db10b546a33c3d29d590985dcc0c6794ab856200993  SW/ps_classifier/tiny_classifier_params.h
```
