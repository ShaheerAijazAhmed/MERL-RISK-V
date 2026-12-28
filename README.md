# MERL Single-Cycle RISC-V Processor

A single-cycle RISC-V processor covering a subset of RV32I, designed in Logisim and described in Verilog.

## Instructions supported

| Type | Instructions |
|---|---|
| Register | `add` `sub` `sll` `slt` `sltu` `xor` `srl` `sra` `or` `and` |
| Immediate | `addi` `slli` `slti` `sltiu` `xori` `srli` `srai` `ori` `andi` |
| Memory | `lw` `sw` |
| Branch and jump | `beq` `jal` |
| Upper immediate | `lui` |

## Files

| File | Contents |
|---|---|
| `MERL.circ` | Logisim circuit |
| `src/riscv_cpu.v` | Verilog processor |
| `tb/riscv_cpu_tb.v` | Testbench |
| `ALu Verilog.zip`, `Alu Verilog.png` | Earlier ALU work |

The Verilog was written with AI assistance (Claude) from the parts, settings and test programs of the circuit. It is not a wire-for-wire translation of it.

## Run the tests

With [Icarus Verilog](https://bleyer.org/icarus/):

```bash
iverilog -g2012 -o cpu.vvp src/riscv_cpu.v tb/riscv_cpu_tb.v
vvp cpu.vvp
```

The testbench runs four programs covering `add`, `addi`, `sw`, `lw`, `beq` and `jal`. The other listed instructions have no dedicated tests yet.
