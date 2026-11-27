//=============================================================================
// File        : alu.v
// Description : 8-bit combinational ALU (parameterised width)
//
// Operations (op[2:0]):
//   000  ADD   y = a + b
//   001  SUB   y = a - b
//   010  AND   y = a & b
//   011  OR    y = a | b
//   100  XOR   y = a ^ b
//   101  CMPU  unsigned compare  -> y = {0..0, gt, eq, lt}
//   110  CMPS  signed   compare  -> y = {0..0, gt, eq, lt}
//   111  ---   reserved, y = 0
//
// Flags:
//   carry    : carry out of the adder for ADD/SUB/CMPx, 0 for logic ops.
//              For subtraction carry = 1 means NO borrow (a >= b unsigned).
//   overflow : signed (two's complement) overflow for ADD/SUB/CMPx, else 0.
//   zero     : y == 0
//   negative : y[MSB]
//
// Design notes:
//   * ADD, SUB and both compares share ONE adder: b is conditionally
//     inverted and carry-in = 1 performs a - b = a + ~b + 1.
//   * Equality reuses the a^b XOR vector already built for the XOR op.
//   * Unsigned less-than  = ~carry_out of (a - b)
//     Signed   less-than  = sign(a - b) XOR overflow
//=============================================================================
`timescale 1ns/1ps

module alu #(
    parameter WIDTH = 8
)(
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    input  wire [2:0]       op,
    output reg  [WIDTH-1:0] y,
    output wire             carry,
    output wire             overflow,
    output wire             zero,
    output wire             negative
);

    // ------------------------------------------------------------------
    // Opcode encoding
    // ------------------------------------------------------------------
    localparam [2:0] OP_ADD  = 3'b000,
                     OP_SUB  = 3'b001,
                     OP_AND  = 3'b010,
                     OP_OR   = 3'b011,
                     OP_XOR  = 3'b100,
                     OP_CMPU = 3'b101,
                     OP_CMPS = 3'b110;

    // ------------------------------------------------------------------
    // Shared adder / subtractor
    // ------------------------------------------------------------------
    wire sub_en   = (op == OP_SUB) | (op == OP_CMPU) | (op == OP_CMPS);
    wire arith_en = (op == OP_ADD) | sub_en;

    wire [WIDTH-1:0] b_eff = b ^ {WIDTH{sub_en}};          // ~b when subtracting
    wire [WIDTH:0]   sum   = {1'b0, a} + {1'b0, b_eff} + {{WIDTH{1'b0}}, sub_en};

    wire [WIDTH-1:0] add_res = sum[WIDTH-1:0];
    wire             c_out   = sum[WIDTH];

    // Signed overflow: operands (after inversion) have the same sign
    // but the result sign differs.
    wire v_out = (a[WIDTH-1] == b_eff[WIDTH-1]) &&
                 (add_res[WIDTH-1] != a[WIDTH-1]);

    // ------------------------------------------------------------------
    // Comparison (valid when sub_en = 1, i.e. during CMPU / CMPS)
    // ------------------------------------------------------------------
    wire [WIDTH-1:0] x_ab = a ^ b;                          // shared with XOR op
    wire eq     = ~|x_ab;
    wire lt_u   = ~c_out;                                   // borrow  => a < b
    wire lt_s   = add_res[WIDTH-1] ^ v_out;                 // N xor V => a < b
    wire gt_u   = ~lt_u & ~eq;
    wire gt_s   = ~lt_s & ~eq;

    // ------------------------------------------------------------------
    // Result multiplexer
    // ------------------------------------------------------------------
    always @(*) begin
        case (op)
            OP_ADD,
            OP_SUB : y = add_res;
            OP_AND : y = a & b;
            OP_OR  : y = a | b;
            OP_XOR : y = x_ab;
            OP_CMPU: y = {{(WIDTH-3){1'b0}}, gt_u, eq, lt_u};
            OP_CMPS: y = {{(WIDTH-3){1'b0}}, gt_s, eq, lt_s};
            default: y = {WIDTH{1'b0}};
        endcase
    end

    // ------------------------------------------------------------------
    // Flags
    // ------------------------------------------------------------------
    assign carry    = arith_en & c_out;
    assign overflow = arith_en & v_out;
    assign zero     = ~|y;
    assign negative = y[WIDTH-1];

endmodule
