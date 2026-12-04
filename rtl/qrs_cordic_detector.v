//============================================================
// QRS complex detection using CORDIC magnitude (pipelined)
// + HRV metrics: RMSSD, SDNN, pNN50, Correlation Coefficient
// + Bandpass filter (5-15 Hz) for noise reduction
//============================================================
module qrs_cordic_detector #(
    parameter FS_HZ          = 360,
    parameter DATA_WIDTH     = 16,
    parameter CORDIC_ITER    = 16,
    parameter THRESHOLD_MAG  = 8000
)(
    input  wire                         clk,
    input  wire                         reset_n,
    input  wire signed [DATA_WIDTH-1:0] ecg_sample,
    input  wire                         sample_valid,
    output wire                         r_peak_pulse,
    output wire [31:0]                  rr_interval_ms,
    output wire [15:0]                  bpm,
    output wire                         rr_valid,
    output wire [31:0]                  rmssd_out,
    output wire [31:0]                  sdnn_out,
    output wire [15:0]                  pnn50_out,
    output wire signed [15:0]           correlation_coeff,
    output wire                         hrv_valid
);

    // -----------------------------
    // 0) Bandpass filter (5-15 Hz)
    // -----------------------------
    wire signed [DATA_WIDTH-1:0] ecg_filtered;
    wire                         filter_valid;

    bandpass_filter_5_15 u_bpf (
        .clk       (clk),
        .reset_n   (reset_n),
        .ecg_in    (ecg_sample),
        .in_valid  (sample_valid),
        .ecg_out   (ecg_filtered),
        .out_valid (filter_valid)
    );

    // -----------------------------
    // 1) Simple differentiator
    // -----------------------------
    reg signed [DATA_WIDTH-1:0] ecg_prev;
    wire signed [DATA_WIDTH:0]   ecg_diff;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            ecg_prev <= 'd0;
        end else if (filter_valid) begin
            ecg_prev <= ecg_filtered;
        end
    end

    assign ecg_diff = ecg_filtered - ecg_prev;

    // -----------------------------
    // 2) Pipelined CORDIC magnitude
    // -----------------------------
    localparam CORDIC_W = CORDIC_ITER;

    wire signed [CORDIC_W-1:0] cordic_x_in;
    wire signed [CORDIC_W-1:0] cordic_y_in;

    assign cordic_x_in = ecg_filtered[DATA_WIDTH-1 -: CORDIC_W];
    assign cordic_y_in = ecg_diff    [DATA_WIDTH   -: CORDIC_W];

    wire [CORDIC_W-1:0] mag_out;
    wire                mag_valid;

    cordic_mag_pipelined #(
        .WIDTH (CORDIC_W),
        .ITER  (CORDIC_ITER)
    ) u_cordic (
        .clk       (clk),
        .reset_n   (reset_n),
        .x_in      (cordic_x_in),
        .y_in      (cordic_y_in),
        .in_valid  (filter_valid),
        .mag_out   (mag_out),
        .mag_valid (mag_valid)
    );

    // -----------------------------
    // 3) QRS / R-peak detector
    // -----------------------------
    qrs_peak_detect #(
        .WIDTH          (CORDIC_W),
        .THRESHOLD_HIGH (6000),
        .THRESHOLD_LOW  (4000),
        .REFRAC_SAMPLES (140)
    ) u_peak (
        .clk           (clk),
        .reset_n       (reset_n),
        .mag_sample    (mag_out),
        .mag_valid     (mag_valid),
        .r_peak_pulse  (r_peak_pulse)
    );

    // -----------------------------
    // 4) RR and BPM
    // -----------------------------
    rr_bpm_calc #(
        .FS_HZ (FS_HZ)
    ) u_rr (
        .clk            (clk),
        .reset_n        (reset_n),
        .sample_tick    (sample_valid),
        .r_peak_pulse   (r_peak_pulse),
        .rr_interval_ms (rr_interval_ms),
        .bpm            (bpm),
        .rr_valid       (rr_valid)
    );

    // -----------------------------
    // 5) HRV metrics (with correlation)
    // -----------------------------
    hrv_metrics u_hrv (
        .clk                (clk),
        .reset_n            (reset_n),
        .rr_interval_ms     (rr_interval_ms),
        .rr_valid           (rr_valid),
        .rmssd_out          (rmssd_out),
        .sdnn_out           (sdnn_out),
        .pnn50_out          (pnn50_out),
        .correlation_coeff  (correlation_coeff),
        .hrv_valid          (hrv_valid)
    );

endmodule