# 8-bit ALU in Verilog (with Exhaustive Self-Checking Testbench)

A parameterised, purely combinational ALU written in Verilog, verified against an independent reference model across **every possible input and opcode combination (524,288 vectors)**.

![Verilog](https://img.shields.io/badge/HDL-Verilog-blue)
![Simulator](https://img.shields.io/badge/Sim-ModelSim%20%7C%20Icarus-green)
![Status](https://img.shields.io/badge/Tests-0%20errors-brightgreen)

---

## Features

- 7 operations: `ADD`, `SUB`, `AND`, `OR`, `XOR`, unsigned compare (`CMPU`), signed compare (`CMPS`), plus a reserved opcode that outputs 0
- Status flags: **Carry**, **Overflow**, **Zero**, **Negative**
- `WIDTH` parameter on the RTL (default 8)
- **One shared adder** for ADD, SUB and both compares
- Self-checking testbench: directed corner cases + exhaustive sweep
- Prints `TEST PASSED` / `TEST FAILED` automatically

---

## Opcode Table

| `op[2:0]` | Mnemonic | Operation | Result `y` |
|-----------|----------|-----------|------------|
| `000` | ADD  | add | `a + b` |
| `001` | SUB  | subtract | `a - b` |
| `010` | AND  | bitwise AND | `a & b` |
| `011` | OR   | bitwise OR | `a \| b` |
| `100` | XOR  | bitwise XOR | `a ^ b` |
| `101` | CMPU | unsigned compare | `{0…0, gt, eq, lt}` |
| `110` | CMPS | signed compare | `{0…0, gt, eq, lt}` |
| `111` | ---  | reserved | `0` |

For the compare ops the result bits are `y[2]` = greater-than, `y[1]` = equal, `y[0]` = less-than (exactly one is set).

---

## Flags

| Flag | Meaning |
|------|---------|
| `carry` | Carry out of the adder for ADD / SUB / CMPx; `0` for logic ops. For subtraction, `carry = 1` means **no borrow** (`a >= b` unsigned). |
| `overflow` | Signed (two's complement) overflow for ADD / SUB / CMPx; `0` otherwise. |
| `zero` | `y == 0` |
| `negative` | `y[MSB]` |

> Note: for `CMPU` / `CMPS`, `zero` and `negative` describe the compare-result vector `y`, not the underlying subtraction.

---

## Design Notes

The main idea is hardware sharing, so the compare operations cost almost nothing extra:

- **One adder does four jobs.** `b` is conditionally inverted and carry-in is set to 1, so `a - b = a + ~b + 1`. ADD, SUB, CMPU and CMPS all use this same adder.
- **Unsigned less-than** = `~carry_out` of `(a - b)`, since a borrow means `a < b`.
- **Signed less-than** = `sign(a - b) XOR overflow` (the classic N ⊕ V rule).
- **Equality** reuses the `a ^ b` vector already built for the XOR operation (`eq = ~|(a ^ b)`).
- **Signed overflow** is detected when the (post-inversion) operands have the same sign but the result sign differs.

```
         +--------------------+
a -----> |                    |
         |  shared adder      | ---> sum / carry_out ---> add_res, c_out, v_out
b -----> |  a + (b ^ sub) + sub|
 sub_en  |                    |
         +--------------------+
                                  eq   = ~|(a ^ b)
                                  lt_u = ~c_out
                                  lt_s = N ^ V
                                         |
 op ------------------------> result mux --> y  --> zero, negative
```

---

## Repository Structure

```
.
├── rtl/
│   └── alu.v          # ALU design
├── tb/
│   └── tb_alu.v       # Self-checking testbench
├── sim/
│   └── run.do         # ModelSim / Questa script
└── README.md
```

---

## Verification

The testbench (`tb/tb_alu.v`) has two phases:

**Phase 1: Directed corner cases (19 vectors)**
Printed as a readable table. Includes carry-out with zero result (`0xFF + 0x01`), signed overflow (`0x7F + 0x01`, `0x80 + 0x80`, `0x80 - 0x01`), borrow and negative results, equal operands, and cases where signed and unsigned compares disagree (`0xF0` vs `0x10`).

**Phase 2: Exhaustive sweep**
All 8 opcodes × 256 values of `a` × 256 values of `b` = **524,288 vectors**. Each result (`y`, carry, overflow, zero, negative) is compared against a reference model written with plain integer arithmetic, independent of the RTL structure.

Total checks reported = 19 directed + 524,288 exhaustive = **524,307**.

### Expected output

```
Phase 1: directed corner cases
  ADD   a=05 (   5)  b=03 (   3)  ->  y=08  C=0 V=0 Z=0 N=0
  ...
Phase 1 done: 19 checks, 0 errors
Phase 2: exhaustive (8 ops x 256 x 256 = 524288 vectors)
 Total checks : 524307
 Errors       : 0
 TEST PASSED
```

---

## How to Run

### Option A: ModelSim / Questa

From the `sim/` directory:

```tcl
do run.do
```

Batch mode (no GUI):

```
vsim -c -do "do run.do; quit -f"
```

`run.do` compiles the RTL and testbench, opens the wave window (GUI only) and runs to completion.

### Option B: Icarus Verilog (free)

```bash
iverilog -g2005 -o alu.vvp rtl/alu.v tb/tb_alu.v
vvp alu.vvp
```

Optional waveform dump (the file is large because of the exhaustive sweep):

```bash
iverilog -g2005 -DVCD -o alu.vvp rtl/alu.v tb/tb_alu.v
vvp alu.vvp
gtkwave tb_alu.vcd
```

---

## Limitations

- The RTL is parameterised by `WIDTH`, but the testbench reference model is written for **8 bits** (it uses fixed bit positions and constants), so the testbench only validates `WIDTH = 8`.
- The design is purely combinational. There is no clock, so pipelining and timing closure are not covered here.

---

## Possible Extensions

- Shift and rotate operations
- Generalise the testbench to any `WIDTH`
- Synthesise and report area / timing for a target library
- Add a registered (pipelined) version

---

## Author

**Mithun**
[GitHub](https://github.com/your-username) · [LinkedIn](https://www.linkedin.com/in/your-profile)
