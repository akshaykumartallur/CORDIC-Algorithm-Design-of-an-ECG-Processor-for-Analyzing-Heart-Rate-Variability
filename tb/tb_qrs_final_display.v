`timescale 1ns/1ps

module tb_qrs_final_display;

    // -------------------------
    // Parameters
    // -------------------------
    localparam int FS_HZ      = 360;
    localparam int DATA_WIDTH = 16;
    localparam time CLK_PERIOD = 10ns;

    // -------------------------
    // DUT I/O signals
    // -------------------------
    logic clk;
    logic reset_n;

    logic signed [DATA_WIDTH-1:0] ecg_sample;
    logic                         sample_valid;

    logic                         r_peak_pulse;
    logic [31:0]                  rr_interval_ms;
    logic [15:0]                  bpm;
    logic                         rr_valid;

    // ---- HRV outputs ----
    logic [31:0]                  rmssd_out;
    logic [31:0]                  sdnn_out;
    logic [15:0]                  pnn50_out;
    logic signed [15:0]           correlation_coeff;
    logic                         hrv_valid;

    // -------------------------
    // TB accumulators
    // -------------------------
    logic [63:0] sum_rr_ms;
    int          rr_count;
    int          rr_min_ms;
    int          rr_max_ms;
    int          r_peak_count;
    int          sample_idx_save;

    // final results
    int    final_mean_rr_ms;
    int    final_avg_bpm;
    real   final_correlation;
    string final_disease_str;

    // -------------------------
    // Files & indices
    // -------------------------
    integer fd_in;
    integer fd_det;
    integer fd_summary;
    integer r;
    integer sample_int;
    integer sample_idx;

    // -------------------------
    // Clock
    // -------------------------
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // -------------------------
    // Instantiate DUT
    // -------------------------
    qrs_cordic_detector #(
        .FS_HZ      (FS_HZ),
        .DATA_WIDTH (DATA_WIDTH),
        .CORDIC_ITER(16)
    ) dut (
        .clk                (clk),
        .reset_n            (reset_n),
        .ecg_sample         (ecg_sample),
        .sample_valid       (sample_valid),
        .r_peak_pulse       (r_peak_pulse),
        .rr_interval_ms     (rr_interval_ms),
        .bpm                (bpm),
        .rr_valid           (rr_valid),
        .rmssd_out          (rmssd_out),
        .sdnn_out           (sdnn_out),
        .pnn50_out          (pnn50_out),
        .correlation_coeff  (correlation_coeff),
        .hrv_valid          (hrv_valid)
    );

    // -------------------------
    // Stimulus: feed ECG file
    // -------------------------
    initial begin
        sample_valid  = 1'b0;
        sample_idx    = -1;

        reset_n = 1'b0;
        repeat (10) @(posedge clk);
        reset_n = 1'b1;

        fd_in = $fopen("100_ecg.txt", "r");
        if (fd_in == 0) begin
            $display("ERROR: Could not open 100_ecg.txt");
            $finish;
        end else begin
            $display("Opened 100_ecg.txt for reading.");
        end

        fd_det     = $fopen("detection_samples.txt", "w");
        fd_summary = $fopen("final_summary.txt",     "w");

        while (!$feof(fd_in)) begin
            r = $fscanf(fd_in, "%d\n", sample_int);
            if (r == 1) begin
                sample_idx = sample_idx + 1;

                @(posedge clk);
                ecg_sample   <= sample_int[DATA_WIDTH-1:0];
                sample_valid <= 1'b1;

                @(posedge clk);
                sample_valid <= 1'b0;
            end else begin
                @(posedge clk);
            end
        end

        $display("EOF reached. Waiting for pipeline to flush...");
        repeat (1000) @(posedge clk);

        // --------------------------------------------------
        // Compute final metrics
        // --------------------------------------------------
        if (rr_count > 0) begin
            final_mean_rr_ms = sum_rr_ms / rr_count;
            if (final_mean_rr_ms > 0)
                final_avg_bpm = 60000 / final_mean_rr_ms;
            else
                final_avg_bpm = 0;

            final_correlation = correlation_coeff / 1000.0;

            if (final_avg_bpm < 60)
                final_disease_str = "BRADYCARDIA";
            else if (final_avg_bpm > 100)
                final_disease_str = "TACHYCARDIA";
            else if (sdnn_out > 100 || rmssd_out > 80 || pnn50_out > 20)
                final_disease_str = "ARRHYTHMIA_SUSPECTED";
            else
                final_disease_str = "NORMAL";
        end else begin
            final_mean_rr_ms  = 0;
            final_avg_bpm     = 0;
            final_correlation = 0.0;
            final_disease_str = "NO_RR_DETECTIONS";
        end

        $display("\n===== FINAL SUMMARY =====");
        $display("R-peaks detected       : %0d",  r_peak_count);
        $display("RR intervals collected : %0d",  rr_count);
        $display("Mean RR (ms)           : %0d",  final_mean_rr_ms);
        $display("Average HR (bpm)       : %0d",  final_avg_bpm);
        $display("RR min..max (ms)       : %0d .. %0d", rr_min_ms, rr_max_ms);
        $display("--- HRV Metrics ---");
        $display("RMSSD (ms)             : %0d ms",  rmssd_out);
        $display("SDNN  (ms)             : %0d ms",  sdnn_out);
        $display("pNN50 (%%)              : %0d %%",  pnn50_out);
        $display("Correlation Coeff (r)  : %0.3f",   final_correlation);
        $display("Disease classification : %s",      final_disease_str);
        $display("=========================\n");

        $fdisplay(fd_summary, "R_PEAK_COUNT,%0d",   r_peak_count);
        $fdisplay(fd_summary, "RR_COUNT,%0d",        rr_count);
        $fdisplay(fd_summary, "MEAN_RR_MS,%0d",      final_mean_rr_ms);
        $fdisplay(fd_summary, "AVG_BPM,%0d",         final_avg_bpm);
        $fdisplay(fd_summary, "RR_MIN_MS,%0d",       rr_min_ms);
        $fdisplay(fd_summary, "RR_MAX_MS,%0d",       rr_max_ms);
        $fdisplay(fd_summary, "RMSSD_MS,%0d",        rmssd_out);
        $fdisplay(fd_summary, "SDNN_MS,%0d",         sdnn_out);
        $fdisplay(fd_summary, "PNN50_PCT,%0d",       pnn50_out);
        $fdisplay(fd_summary, "CORRELATION_R,%0.3f", final_correlation);
        $fdisplay(fd_summary, "DISEASE,%s",          final_disease_str);

        $fclose(fd_in);
        $fclose(fd_det);
        $fclose(fd_summary);
        $finish;
    end

    // -------------------------
    // Monitor & accumulators
    // -------------------------
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sum_rr_ms       <= 64'd0;
            rr_count        <= 0;
            rr_min_ms       <= 32'h7fffffff;
            rr_max_ms       <= 0;
            r_peak_count    <= 0;
            sample_idx_save <= 0;
        end else begin
            if (r_peak_pulse) begin
                r_peak_count    <= r_peak_count + 1;
                sample_idx_save <= sample_idx;
                $fdisplay(fd_det, "%0d", sample_idx);
                $display("[%0t] R-peak #%0d detected at sample %0d",
                         $time, r_peak_count + 1, sample_idx);
            end

            if (rr_valid) begin
                sum_rr_ms <= sum_rr_ms + rr_interval_ms;
                rr_count  <= rr_count  + 1;
                if (rr_interval_ms < rr_min_ms) rr_min_ms <= rr_interval_ms;
                if (rr_interval_ms > rr_max_ms) rr_max_ms <= rr_interval_ms;
                $display("[%0t] RR=%0d ms  BPM=%0d  count=%0d",
                         $time, rr_interval_ms, bpm, rr_count);
            end

            if (hrv_valid) begin
                $display("[%0t] HRV update -> RMSSD=%0d ms  SDNN=%0d ms  pNN50=%0d%%  r=%0.3f",
                         $time, rmssd_out, sdnn_out, pnn50_out,
                         correlation_coeff / 1000.0);
            end
        end
    end

endmodule