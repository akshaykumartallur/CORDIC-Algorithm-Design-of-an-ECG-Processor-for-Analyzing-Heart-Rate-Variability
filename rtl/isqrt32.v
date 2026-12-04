//============================================================
// Integer square root (32-bit input -> 16-bit output)
//============================================================
module isqrt32 (
    input  wire [31:0] x,
    output wire [15:0] y
);
    reg [31:0] rem;
    reg [15:0] root;
    reg [31:0] test;
    integer i;

    always @(*) begin
        rem  = 32'd0;
        root = 16'd0;
        for (i = 15; i >= 0; i = i - 1) begin
            rem  = {rem[29:0], x[2*i+1], x[2*i]};
            test = {root, 2'b01};
            if (rem >= {root, 1'b0, 1'b0} + 1) begin
                rem  = rem - ({root, 1'b0} + 1);
                root = {root[14:0], 1'b1};
            end else begin
                root = {root[14:0], 1'b0};
            end
        end
    end

    assign y = root;
endmodule