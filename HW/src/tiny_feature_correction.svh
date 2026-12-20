// Automatically generated file.
// Tiny Conv1 input quantization.
// Do not edit manually.

function automatic logic [15:0]
correct_time_feature(
    input logic [14:0] mean_value,
    input logic [15:0] base_value
);
    begin
        case (mean_value)
            15'd3243: correct_time_feature = 16'd10626;
            15'd5458: correct_time_feature = 16'd17884;
            15'd5729: correct_time_feature = 16'd18772;
            15'd7514: correct_time_feature = 16'd24622;
            15'd7785: correct_time_feature = 16'd25510;
            15'd8486: correct_time_feature = 16'd27806;
            15'd10271: correct_time_feature = 16'd33656;
            15'd10430: correct_time_feature = 16'd34176;
            15'd10542: correct_time_feature = 16'd34544;
            15'd10701: correct_time_feature = 16'd35064;
            15'd10813: correct_time_feature = 16'd35432;
            15'd11243: correct_time_feature = 16'd36840;
            15'd12757: correct_time_feature = 16'd41802;
            15'd13028: correct_time_feature = 16'd42690;
            15'd13187: correct_time_feature = 16'd43210;
            15'd13299: correct_time_feature = 16'd43578;
            15'd13729: correct_time_feature = 16'd44986;
            15'd15673: correct_time_feature = 16'd51356;
            15'd15785: correct_time_feature = 16'd51724;
            15'd16215: correct_time_feature = 16'd53132;
            15'd16486: correct_time_feature = 16'd54020;
            15'd16598: correct_time_feature = 16'd54388;
            15'd18271: correct_time_feature = 16'd59870;
            15'd18542: correct_time_feature = 16'd60758;
            15'd18972: correct_time_feature = 16'd62166;
            15'd19084: correct_time_feature = 16'd62534;
            15'd19243: correct_time_feature = 16'd63054;
            default:
                correct_time_feature = base_value;
        endcase
    end
endfunction
