//============================================================
// HRV Metrics Module (with CORRECTED Pearson Correlation)
//============================================================
module hrv_metrics (
    input  wire        clk,
    input  wire        reset_n,
    input  wire [31:0] rr_interval_ms,
    input  wire        rr_valid,
    output reg  [31:0] rmssd_out,
    output reg  [31:0] sdnn_out,
    output reg  [15:0] pnn50_out,
    output reg  signed [15:0] correlation_coeff,
    output reg         hrv_valid
);

    localparam RR_MIN_MS = 300;
    localparam RR_MAX_MS = 2000;

    // Basic statistics
    reg [31:0]  N;
    reg [63:0]  sum_rr;
    reg [63:0]  sum_rr2;
    reg [31:0]  prev_rr;
    reg         prev_valid;
    reg [63:0]  sum_drr2;
    reg [31:0]  N_diff;
    reg [31:0]  cnt_nn50;

    // Correlation coefficient accumulators
    reg [63:0]  sum_xy;
    reg [63:0]  sum_x;
    reg [63:0]  sum_y;
    reg [63:0]  sum_x2;
    reg [63:0]  sum_y2;
    reg [31:0]  N_corr;

    wire in_range = (rr_interval_ms >= RR_MIN_MS) &&
                    (rr_interval_ms <= RR_MAX_MS);

    wire signed [32:0] d_rr;
    assign d_rr = $signed({1'b0, rr_interval_ms}) -
                  $signed({1'b0, prev_rr});

    wire [32:0] abs_drr;
    assign abs_drr = d_rr[32] ? (~d_rr + 1'b1) : d_rr;

    wire [63:0] drr2;
    assign drr2 = abs_drr * abs_drr;

    wire [63:0] rr2;
    assign rr2 = rr_interval_ms * rr_interval_ms;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            N          <= 32'd0;
            sum_rr     <= 64'd0;
            sum_rr2    <= 64'd0;
            prev_rr    <= 32'd0;
            prev_valid <= 1'b0;
            sum_drr2   <= 64'd0;
            N_diff     <= 32'd0;
            cnt_nn50   <= 32'd0;

            sum_xy     <= 64'd0;
            sum_x      <= 64'd0;
            sum_y      <= 64'd0;
            sum_x2     <= 64'd0;
            sum_y2     <= 64'd0;
            N_corr     <= 32'd0;

            rmssd_out  <= 32'd0;
            sdnn_out   <= 32'd0;
            pnn50_out  <= 16'd0;
            correlation_coeff <= 16'sd0;
            hrv_valid  <= 1'b0;
        end else begin
            hrv_valid <= 1'b0;

            if (rr_valid && in_range) begin
                N       <= N + 1;
                sum_rr  <= sum_rr  + rr_interval_ms;
                sum_rr2 <= sum_rr2 + rr2;

                if (prev_valid) begin
                    sum_drr2 <= sum_drr2 + drr2;
                    N_diff   <= N_diff + 1;
                    if (abs_drr > 33'd50)
                        cnt_nn50 <= cnt_nn50 + 1;
                end

                if (prev_valid) begin
                    sum_xy <= sum_xy + (rr_interval_ms * prev_rr);
                    sum_x  <= sum_x  + rr_interval_ms;
                    sum_y  <= sum_y  + prev_rr;
                    sum_x2 <= sum_x2 + (rr_interval_ms * rr_interval_ms);
                    sum_y2 <= sum_y2 + (prev_rr * prev_rr);
                    N_corr <= N_corr + 1;
                end

                prev_rr    <= rr_interval_ms;
                prev_valid <= 1'b1;
                hrv_valid  <= 1'b1;
            end
        end
    end

    // --- RMSSD ---
    wire [63:0] mean_drr2 = (N_diff > 0) ? (sum_drr2 / N_diff) : 64'd0;
    wire [15:0] rmssd_tmp;
    isqrt32 u_sqrt_rmssd (.x(mean_drr2[31:0]), .y(rmssd_tmp));
    wire [31:0] rmssd_wire = {16'd0, rmssd_tmp};

    // --- SDNN ---
    wire [63:0] mean_rr    = (N > 0) ? (sum_rr  / N) : 64'd0;
    wire [63:0] mean_rr2   = (N > 0) ? (sum_rr2 / N) : 64'd0;
    wire [63:0] mean_rr_sq = mean_rr * mean_rr;
    wire [63:0] var_rr     = (mean_rr2 >= mean_rr_sq) ?
                             (mean_rr2 - mean_rr_sq) : 64'd0;
    wire [15:0] sdnn_tmp;
    isqrt32 u_sqrt_sdnn (.x(var_rr[31:0]), .y(sdnn_tmp));
    wire [31:0] sdnn_wire = {16'd0, sdnn_tmp};

    // --- pNN50 ---
    wire [31:0] pnn50_wire = (N_diff > 0) ?
                             ((cnt_nn50 * 32'd100) / N_diff) : 32'd0;

    // --- Pearson Correlation Coefficient ---
    wire [63:0] numerator_signed    = (N_corr * sum_xy) - (sum_x * sum_y);
    wire        numerator_negative  = numerator_signed[63];
    wire [63:0] numerator_abs       = numerator_negative ?
                                      (~numerator_signed + 1'b1) : numerator_signed;
    wire [63:0] denominator_x       = (N_corr * sum_x2) - (sum_x * sum_x);
    wire [63:0] denominator_y       = (N_corr * sum_y2) - (sum_y * sum_y);
    wire [63:0] denominator_product = denominator_x * denominator_y;
    wire [15:0] denominator_sqrt16;
    isqrt32 u_sqrt_corr (.x(denominator_product[31:0]), .y(denominator_sqrt16));
    wire [31:0] denominator_sqrt_full    = {16'd0, denominator_sqrt16};
    wire [31:0] correlation_scaled_abs   =
                (denominator_sqrt_full > 0) ?
                ((numerator_abs * 32'd1000) / denominator_sqrt_full) : 32'd0;
    wire [31:0] correlation_scaled       =
                (correlation_scaled_abs > 32'd1000) ? 32'd1000 : correlation_scaled_abs;
    wire signed [15:0] correlation_final =
                numerator_negative ?
                -$signed(correlation_scaled[15:0]) :
                 $signed(correlation_scaled[15:0]);

    // --- Register outputs ---
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rmssd_out         <= 32'd0;
            sdnn_out          <= 32'd0;
            pnn50_out         <= 16'd0;
            correlation_coeff <= 16'sd0;
        end else if (hrv_valid) begin
            rmssd_out <= rmssd_wire;
            sdnn_out  <= sdnn_wire;
            pnn50_out <= pnn50_wire[15:0];
            // Only output correlation if we have enough samples (>= 3 pairs)
            if (N_corr >= 3)
                correlation_coeff <= correlation_final;
            else
                correlation_coeff <= 16'sd0;
        end
    end

endmodule