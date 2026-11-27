//=============================================================================
// File        : tb_alu.v
// Description : Self-checking testbench for the 8-bit ALU
//
//   Phase 1 : Directed corner cases (printed as a readable table)
//   Phase 2 : Exhaustive test - all 8 opcodes x 256 a x 256 b = 524,288
//             vectors, each compared against an independent reference
//             model written with integer arithmetic.
//
//   The test prints "TEST PASSED" / "TEST FAILED" at the end.
//=============================================================================
`timescale 1ns/1ps

module tb_alu;

    localparam WIDTH = 8;

    // Opcodes (must match alu.v)
    localparam [2:0] OP_ADD  = 3'b000,
                     OP_SUB  = 3'b001,
                     OP_AND  = 3'b010,
                     OP_OR   = 3'b011,
                     OP_XOR  = 3'b100,
                     OP_CMPU = 3'b101,
                     OP_CMPS = 3'b110,
                     OP_RSVD = 3'b111;

    // DUT signals
    reg  [WIDTH-1:0] a, b;
    reg  [2:0]       op;
    wire [WIDTH-1:0] y;
    wire             carry, overflow, zero, negative;

    // Expected values from the reference model
    reg  [WIDTH-1:0] exp_y;
    reg              exp_c, exp_v, exp_z, exp_n;

    // Bookkeeping
    integer errors;
    integer checks;
    integer i, j, k;

    // ------------------------------------------------------------------
    // DUT
    // ------------------------------------------------------------------
    alu #(.WIDTH(WIDTH)) dut (
        .a        (a),
        .b        (b),
        .op       (op),
        .y        (y),
        .carry    (carry),
        .overflow (overflow),
        .zero     (zero),
        .negative (negative)
    );

    // ------------------------------------------------------------------
    // Reference model (independent of the RTL implementation)
    // ------------------------------------------------------------------
    task ref_model;
        integer ua, ub, sa, sb, ures, sres;
        begin
            ua = a;
            ub = b;
            sa = a[7] ? (ua - 256) : ua;   // two's complement value
            sb = b[7] ? (ub - 256) : ub;

            exp_c = 1'b0;
            exp_v = 1'b0;

            case (op)
                OP_ADD: begin
                    ures  = ua + ub;
                    sres  = sa + sb;
                    exp_y = ures[7:0];
                    exp_c = (ures > 255);
                    exp_v = (sres > 127) || (sres < -128);
                end
                OP_SUB, OP_CMPU, OP_CMPS: begin
                    ures  = ua - ub;
                    sres  = sa - sb;
                    exp_c = (ua >= ub);                 // carry = NOT borrow
                    exp_v = (sres > 127) || (sres < -128);
                    if (op == OP_SUB)
                        exp_y = ures[7:0];
                    else if (op == OP_CMPU)
                        exp_y = {5'b0, (ua > ub), (ua == ub), (ua < ub)};
                    else
                        exp_y = {5'b0, (sa > sb), (sa == sb), (sa < sb)};
                end
                OP_AND : exp_y = a & b;
                OP_OR  : exp_y = a | b;
                OP_XOR : exp_y = a ^ b;
                default: exp_y = 8'h00;
            endcase

            exp_z = (exp_y == 8'h00);
            exp_n = exp_y[7];
        end
    endtask

    // ------------------------------------------------------------------
    // Apply one vector and check it
    // ------------------------------------------------------------------
    task apply_and_check;
        input [2:0]       t_op;
        input [WIDTH-1:0] t_a;
        input [WIDTH-1:0] t_b;
        input             verbose;
        begin
            op = t_op;
            a  = t_a;
            b  = t_b;
            #1;                             // let combinational logic settle
            ref_model;
            checks = checks + 1;

            if ({y, carry, overflow, zero, negative} !==
                {exp_y, exp_c, exp_v, exp_z, exp_n}) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("  ** MISMATCH %s a=%h b=%h : got y=%h CVZN=%b%b%b%b  exp y=%h CVZN=%b%b%b%b",
                             op_name(op), a, b, y, carry, overflow, zero, negative,
                             exp_y, exp_c, exp_v, exp_z, exp_n);
            end else if (verbose) begin
                $display("  %-4s  a=%h (%4d)  b=%h (%4d)  ->  y=%h  C=%b V=%b Z=%b N=%b",
                         op_name(op), a, $signed(a), b, $signed(b),
                         y, carry, overflow, zero, negative);
            end
        end
    endtask

    function [8*4-1:0] op_name;
        input [2:0] o;
        begin
            case (o)
                OP_ADD : op_name = "ADD ";
                OP_SUB : op_name = "SUB ";
                OP_AND : op_name = "AND ";
                OP_OR  : op_name = "OR  ";
                OP_XOR : op_name = "XOR ";
                OP_CMPU: op_name = "CMPU";
                OP_CMPS: op_name = "CMPS";
                default: op_name = "RSVD";
            endcase
        end
    endfunction

    // ------------------------------------------------------------------
    // Stimulus
    // ------------------------------------------------------------------
    initial begin
`ifdef VCD
        $dumpfile("tb_alu.vcd");
        $dumpvars(0, tb_alu);
`endif
        errors = 0;
        checks = 0;
        a = 0; b = 0; op = 0;

        $display("============================================================");
        $display(" 8-bit ALU testbench");
        $display("============================================================");
        $display("Phase 1: directed corner cases");

        // Addition
        apply_and_check(OP_ADD, 8'h05, 8'h03, 1);   // simple
        apply_and_check(OP_ADD, 8'hFF, 8'h01, 1);   // carry out, zero
        apply_and_check(OP_ADD, 8'h7F, 8'h01, 1);   // signed overflow
        apply_and_check(OP_ADD, 8'h80, 8'h80, 1);   // carry + overflow

        // Subtraction
        apply_and_check(OP_SUB, 8'h09, 8'h04, 1);   // simple, no borrow
        apply_and_check(OP_SUB, 8'h04, 8'h09, 1);   // borrow, negative
        apply_and_check(OP_SUB, 8'h80, 8'h01, 1);   // -128 - 1 overflow
        apply_and_check(OP_SUB, 8'h3C, 8'h3C, 1);   // zero

        // Logic
        apply_and_check(OP_AND, 8'hF0, 8'h3C, 1);
        apply_and_check(OP_OR , 8'hF0, 8'h0F, 1);
        apply_and_check(OP_XOR, 8'hAA, 8'hFF, 1);
        apply_and_check(OP_XOR, 8'h5A, 8'h5A, 1);   // zero

        // Comparison: y = {00000, gt, eq, lt}
        apply_and_check(OP_CMPU, 8'h10, 8'h20, 1);  // 16 < 32
        apply_and_check(OP_CMPU, 8'h20, 8'h20, 1);  // equal
        apply_and_check(OP_CMPU, 8'hF0, 8'h10, 1);  // 240 > 16
        apply_and_check(OP_CMPS, 8'hF0, 8'h10, 1);  // -16 < 16  (signed differs!)
        apply_and_check(OP_CMPS, 8'h80, 8'h7F, 1);  // -128 < 127
        apply_and_check(OP_CMPS, 8'h7F, 8'h80, 1);  // 127 > -128

        apply_and_check(OP_RSVD, 8'h12, 8'h34, 1);  // reserved -> 0

        $display("Phase 1 done: %0d checks, %0d errors", checks, errors);

        // ----------------------------------------------------------
        $display("Phase 2: exhaustive (8 ops x 256 x 256 = 524288 vectors)");
        for (k = 0; k < 8; k = k + 1)
            for (i = 0; i < 256; i = i + 1)
                for (j = 0; j < 256; j = j + 1)
                    apply_and_check(k[2:0], i[7:0], j[7:0], 0);

        // ----------------------------------------------------------
        $display("============================================================");
        $display(" Total checks : %0d", checks);
        $display(" Errors       : %0d", errors);
        if (errors == 0)
            $display(" TEST PASSED");
        else
            $display(" TEST FAILED");
        $display("============================================================");
        $finish;
    end

endmodule
