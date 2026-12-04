//============================================================
// QRS R-peak detector
//============================================================
module qrs_peak_detect #(
    parameter WIDTH           = 16,
    parameter THRESHOLD_HIGH  = 6000,
    parameter THRESHOLD_LOW   = 4000,
    parameter REFRAC_SAMPLES  = 180
)(
    input  wire             clk,
    input  wire             reset_n,
    input  wire [WIDTH-1:0] mag_sample,
    input  wire             mag_valid,
    output reg              r_peak_pulse
);

    reg armed;
    reg [$clog2(REFRAC_SAMPLES+1)-1:0] refrac_cnt;

    wire above_high = (mag_sample >= THRESHOLD_HIGH);
    wire below_low  = (mag_sample <= THRESHOLD_LOW);

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            armed        <= 1'b1;
            refrac_cnt   <= 'd0;
            r_peak_pulse <= 1'b0;
        end else begin
            r_peak_pulse <= 1'b0;

            if (mag_valid) begin
                if (refrac_cnt != 0) begin
                    refrac_cnt <= refrac_cnt - 1;
                    armed      <= 1'b0;
                end else begin
                    if (armed && above_high) begin
                        r_peak_pulse <= 1'b1;
                        armed        <= 1'b0;
                        refrac_cnt   <= REFRAC_SAMPLES - 1;
                    end else if (!armed && below_low) begin
                        armed <= 1'b1;
                    end
                end
            end
        end
    end

endmodule