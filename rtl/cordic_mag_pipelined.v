//============================================================
// Pipelined CORDIC magnitude
//============================================================
module cordic_mag_pipelined #(
    parameter WIDTH = 16,
    parameter ITER  = 16
)(
    input  wire                    clk,
    input  wire                    reset_n,
    input  wire signed [WIDTH-1:0] x_in,
    input  wire signed [WIDTH-1:0] y_in,
    input  wire                    in_valid,
    output wire [WIDTH-1:0]        mag_out,
    output wire                    mag_valid
);

    reg signed [WIDTH-1:0] x [0:ITER];
    reg signed [WIDTH-1:0] y [0:ITER];
    reg                    v [0:ITER];
    integer i;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            for (i = 0; i <= ITER; i = i + 1) begin
                x[i] <= 'd0;
                y[i] <= 'd0;
                v[i] <= 1'b0;
            end
        end else begin
            x[0] <= x_in;
            y[0] <= y_in;
            v[0] <= in_valid;

            for (i = 0; i < ITER; i = i + 1) begin
                if (y[i] >= 0) begin
                    x[i+1] <= x[i] + (y[i] >>> i);
                    y[i+1] <= y[i] - (x[i] >>> i);
                end else begin
                    x[i+1] <= x[i] - (y[i] >>> i);
                    y[i+1] <= y[i] + (x[i] >>> i);
                end
                v[i+1] <= v[i];
            end
        end
    end

    assign mag_out   = x[ITER];
    assign mag_valid = v[ITER];

endmodule