# Conv2-sized context-memory prototype OOC result

- Vivado 2025.2, build 6299465
- Target: `xczu7ev-ffvc1156-2-e`
- Top: `tiny_context_memory_bram`
- Parameters: DEPTH=700, DATA_WIDTH=64, ADDR_WIDTH=10
- Threads: 1
- XDC: repository `clock_10ns.xdc`, 10 ns clock
- Virtual-address limit: 6 GiB
- Timeout: 300 s
- RTL: `experiments/context_memory/tiny_context_memory_bram.sv`
- Exact command:

  ```text
  HW/synthesis/tiny_absolute_ooc/experiments/context_memory/run_context_memory_ooc.sh /tmp/tiny_context_memory_ooc_20261227
  ```

- `synth_design` runtime: 56 s
- Full process runtime: 1:36.47
- Peak RSS: 3,768,964 KiB
- Swap operations: 0
- Exit status: 0
- Synthesis diagnostics: 0 errors, 0 critical warnings, 0 synthesis warnings
- Report diagnostics: OOC clock-source and incomplete-connectivity warnings;
  one floorplanning advisory

## Results

| LUTs | Logic LUTs | LUTRAM | FFs | RAMB36 | RAMB18 | URAM | DSP |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 937 | 937 | 0 | 701 | 2 | 0 | 0 | 0 |

- WNS/TNS: +8.621 ns / 0 ns
- Failing endpoints: 0 / 701
- Unconstrained internal endpoints: 0
- Inputs lacking input delay: 88
- Outputs lacking output delay: 65
- Critical path: `valid_bits_reg[699]/C` → `read_valid_reg/D`
- Critical path delay / logic levels: 1.360 ns / 5
- Inference: logical 700×64 RAM_SDP, mapped to two RAMB36E2
- Read behavior: one-cycle registered read; read-first on same-address
  read/write
- Payload reset: none; validity mask clears synchronously

The timing numbers are synthesis estimates for the memory prototype only,
with no interface delays, placement, or routing. They do not establish
integrated Conv2 timing.
