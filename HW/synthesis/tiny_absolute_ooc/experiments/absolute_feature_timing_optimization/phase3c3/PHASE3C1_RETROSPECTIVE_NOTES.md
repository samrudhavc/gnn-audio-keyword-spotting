# Phase 3C.1 retrospective integrity note

Created 2027-01-02 after the Phase 3C.2 report identified that the Phase 3C.1 task had not left its requested checksum manifest. This is retrospective and was not present during Phase 3C.1.

The Phase 3C.1 report itself records original SHA-256 values for `validate_absolute_feature_arithmetic.py` and `arithmetic_validation_results.json`. Those two recorded values were independently recomputed from the existing files and match. The report and `INITIAL_UNTRACKED_PATHS.txt` did not have original self-hashes recorded in another contemporaneous artifact. Their hashes in `PHASE3C1_RETROSPECTIVE_SHA256SUMS.txt` describe the files as found on 2027-01-02; they cannot establish that those two files are unchanged from the initial Phase 3C.1 completion.

The four existing Phase 3C.1 artifacts were read and retained without edits during Phase 3C.2 and Phase 3C.3. The retrospective manifest is a current integrity baseline, with original provenance confirmed only for the validator and result JSON. No claim is made that this manifest existed during Phase 3C.1.
