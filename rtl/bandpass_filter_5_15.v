//============================================================
// Bandpass filter (5-15 Hz @ 360 Hz)
//============================================================
module bandpass_filter_5_15 (
    input  wire        clk,
    input  wire        reset_n,
    input  wire signed [15:0] ecg_in,
    input  wire        in_valid,
    output reg  signed [15:0] ecg_out,
    output reg         out_valid
);
    localparam COEFF0 = 119;
    localparam COEFF1 = 206;
    localparam COEFF2 = 226;

    reg signed [15:0] delay [0:4];
    reg signed [31:0] sum;
    integer i;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            for (i = 0; i < 5; i = i + 1) delay[i] <= 16'sd0;
            out_valid <= 1'b0;
            ecg_out   <= 16'sd0;
        end else begin
            out_valid <= in_valid;

            if (in_valid) begin
                for (i = 4; i > 0; i = i - 1)
                    delay[i] <= delay[i-1];
                delay[0] <= ecg_in;

                sum = COEFF0 * (delay[0] + delay[4])
                    + COEFF1 * (delay[1] + delay[3])
                    + COEFF2 * (delay[2]);

                ecg_out <= sum / 876;
            end
        end
    end
endmodule