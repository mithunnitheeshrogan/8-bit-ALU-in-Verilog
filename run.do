#==============================================================================
# ModelSim / Questa script for the 8-bit ALU
#
# Usage (from the ModelSim transcript window):
#     cd <path-to-project>/sim
#     do run.do
#
# Batch mode (no GUI, from a terminal inside sim/):
#     vsim -c -do "do run.do; quit -f"
#==============================================================================

# Fresh work library
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

# Compile RTL + testbench
vlog -work work ../rtl/alu.v
vlog -work work ../tb/tb_alu.v

# Load the simulation (+acc keeps internal signals visible for the wave window)
vsim -voptargs=+acc work.tb_alu

# Waveforms (only when running with the GUI)
if {![batch_mode]} {
    add wave -divider "Inputs"
    add wave -radix binary   /tb_alu/op
    add wave -radix hex      /tb_alu/a
    add wave -radix hex      /tb_alu/b
    add wave -divider "Outputs"
    add wave -radix hex      /tb_alu/y
    add wave                 /tb_alu/carry
    add wave                 /tb_alu/overflow
    add wave                 /tb_alu/zero
    add wave                 /tb_alu/negative
    add wave -divider "Expected"
    add wave -radix hex      /tb_alu/exp_y
    add wave -radix decimal  /tb_alu/errors
    add wave -divider "DUT internals"
    add wave                 /tb_alu/dut/sub_en
    add wave -radix hex      /tb_alu/dut/b_eff
    add wave -radix hex      /tb_alu/dut/sum
    add wave                 /tb_alu/dut/eq
    add wave                 /tb_alu/dut/lt_u
    add wave                 /tb_alu/dut/lt_s
}

run -all

# Zoom onto the 19 directed test vectors at the start (1 ns each)
if {![batch_mode]} {
    wave zoom range 0ns 20ns
}
