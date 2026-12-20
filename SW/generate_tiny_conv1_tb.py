import json
from pathlib import Path

with open("verify_hw_tiny/conv1_reference.json") as f:
    ref = json.load(f)

inputs = ref["input_vectors"]
weights = ref["weights"]
biases = ref["biases"]
expected = ref["integer_output"]

def sv_signed(value, width):
    value = int(value)

    if value < 0:
        return f"-{width}'sd{abs(value)}"

    return f"{width}'sd{value}"

lines = [
    "`timescale 1ns / 1ps",
    "",
    "module tb_tiny_conv1_mac;",
    "",
    "logic clk = 0;",
    "logic reset = 1;",
    "logic in_valid = 0;",
    "logic out_valid;",
    "logic signed [16:0] features [3:0];",
    "logic signed [16:0] weights [3:0];",
    "logic signed [31:0] bias;",
    "logic [7:0] result;",
    "integer errors = 0;",
    "",
    "always #5 clk = ~clk;",
    "",
    "vector_multiplication_tiny #(",
    "    .INPUT_DIM(4),",
    "    .PRECISION_IN(16),",
    "    .PRECISION_WEIGHT(16),",
    "    .PRECISION_OUT(8),",
    f"    .MULTIPLIER({ref['multiplier']}),",
    f"    .ZERO_POINT({ref['output_zero_point']})",
    ") dut (",
    "    .clk(clk),",
    "    .reset(reset),",
    "    .in_valid(in_valid),",
    "    .feature_matrix(features),",
    "    .weight_matrix(weights),",
    "    .bias(bias),",
    "    .output_matrix(result),",
    "    .out_valid(out_valid)",
    ");",
    "",
    "initial begin",
    "    repeat (3) @(negedge clk);",
    "    reset = 0;",
]

for test_id, vector in enumerate(inputs):

    for channel in range(len(weights)):

        lines.append("")
        lines.append(
            f"    // Test {test_id+1}, channel {channel}"
        )

        lines.append("    @(negedge clk);")

        for j, value in enumerate(vector):
            lines.append(
                f"    features[{j}] = "
                f"{sv_signed(value, 17)};"
            )

        for j, value in enumerate(weights[channel]):
            lines.append(
                f"    weights[{j}] = "
                f"{sv_signed(value, 17)};"
            )

        lines.append(
            f"    bias = "
            f"{sv_signed(biases[channel], 32)};"
        )

        lines.extend([
            "    in_valid = 1;",
            "    @(posedge clk);",
            "    #1;",
        ])

        exp = expected[test_id][channel]

        lines.extend([
            f"    if (!out_valid || result !== 8'd{exp}) begin",
            f'        $display("FAIL test={test_id+1} '
            f'channel={channel} expected={exp} got=%0d", result);',
            "        errors = errors + 1;",
            "    end else begin",
            f'        $display("PASS test={test_id+1} '
            f'channel={channel} result=%0d", result);',
            "    end",
        ])

lines.extend([
    "",
    "    @(negedge clk);",
    "    in_valid = 0;",
    "",
    "    if (errors == 0)",
    '        $display("ALL 48 TESTS PASSED");',
    "    else",
    '        $fatal(1, "FAILED: %0d errors", errors);',
    "",
    "    $finish;",
    "end",
    "endmodule",
])

out_dir = Path("../HW/tb")
out_dir.mkdir(parents=True, exist_ok=True)

path = out_dir / "tb_tiny_conv1_mac.sv"
path.write_text("\n".join(lines) + "\n")

print("Testbench generated:", path)
print("Total tests:", len(inputs) * len(weights))
