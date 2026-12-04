//============================================================
// RR interval and BPM calculator
//============================================================
module rr_bpm_calc #(
    parameter FS_HZ = 360
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        sample_tick,
    input  wire        r_peak_pulse,
    output reg  [31:0] rr_interval_ms,
    output reg  [15:0] bpm,
    output reg         rr_valid
);

    reg [31:0] sample_count;
    reg        first_peak_seen;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sample_count    <= 32'd0;
            first_peak_seen <= 1'b0;
            rr_interval_ms  <= 32'd0;
            bpm             <= 16'd0;
            rr_valid        <= 1'b0;
        end else begin
            rr_valid <= 1'b0;

            if (sample_tick)
                sample_count <= sample_count + 1;

            if (r_peak_pulse) begin
                if (!first_peak_seen) begin
                    first_peak_seen <= 1'b1;
                    sample_count    <= 32'd0;
                end else begin
                    rr_interval_ms <= (sample_count * 32'd1000) / FS_HZ;

                    if (sample_count != 0)
                        bpm <= (FS_HZ * 32'd60) / sample_count;
                    else
                        bpm <= 16'd0;

                    rr_valid     <= 1'b1;
                    sample_count <= 32'd0;
                end
            end
        end
    end

endmodule