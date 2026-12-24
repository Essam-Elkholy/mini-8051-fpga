# Mini-8051 on FPGA

A small 8-bit processor written in Verilog that runs part of the 8051 instruction set. We built it for our Microprocessor and Microcontroller course and tested it on an Altera Cyclone III development board (EP3C120F780C7).

You can step through a program one phase at a time with a push button and watch the current instruction, the accumulator, R0 and the PC on the LCD.

![The board running the processor](docs/images/board-running.jpg)

## What it has

- 16 instructions (listed below)
- 256 bytes of program ROM, which can be rewritten over JTAG without recompiling
- 16 bytes of data RAM at 30H-3FH
- CY, AC, OV and P flags, plus a zero indicator
- Output on the LCD, the 7-segment display and the LEDs
- Manual stepping, or auto run at 1 or 2 steps per second

It uses 1,754 logic elements (about 1% of the chip) and meets timing at 50 MHz.

## Instructions

| Group | Instructions |
|---|---|
| Move | `MOV A,#data` `MOV R0,#data` `MOV R1,#data` `MOV A,direct` `MOV direct,A` |
| Arithmetic | `ADD A,#data` `ADD A,R0` `SUBB A,R1` `INC A` |
| Logic | `ANL A,#data` `RL A` `CLR C` |
| Jumps | `SJMP rel` `JZ rel` `DJNZ R0,rel` |
| Other | `NOP` |

The opcodes are the same as on a real 8051, so a normal assembler works as long as you stick to these instructions.

## How it works

Each instruction goes through three phases:

1. **Fetch**: read the opcode and the next byte from ROM
2. **Decode**: hold the instruction, ready to run
3. **Execute**: update the registers, flags and PC

Each step moves to the next phase, so one instruction takes three steps. LED5-LED7 show which phase you are in.

| LCD during `ADD A,#06` | LED7 (execute) and LED4 (zero) on |
|---|---|
| ![LCD](docs/images/lcd-add-instruction.jpg) | ![LEDs](docs/images/status-leds.jpg) |

## Running it on the board

1. Open `mini_8051.qpf` in Quartus II (we used 13.1 Web Edition) and select the `mini_8051` revision.
2. Compile and program the FPGA. It starts with `programs/demo.hex`.
3. To load another program, open **Tools > In-System Memory Content Editor**, import a `.hex` file into `PROM` and write it to the device.
4. Press `CPU_RESET`.

Before programming, the LCD only shows a row of solid blocks ([photo](docs/images/board-before-programming.jpg)).

If something on the board isn't responding, the `board_sanity_test` and `lcd_test` revisions check the hardware without the processor.

### Controls

| Control | What it does |
|---|---|
| `USER_PB0` | Next step (manual mode) |
| `USER_PB1` | Change the 7-segment page: PC/ACC, R0/R1, RAM address/data |
| `CPU_RESET` | Restart the program |
| DIP switch SW6.1 | 1 = auto run, 0 = manual |
| DIP switch SW6.2 | Auto speed: 1 = 1 Hz, 0 = 2 Hz |
| LED0-LED4 | CY, AC, OV, P, Z |
| LED5-LED7 | Fetch, decode, execute |

## Test programs

| File | What it does | Final ACC |
|---|---|---|
| `program1.hex` | 6 × 4 by repeated addition | 18H (24) |
| `program2.hex` | 12 ÷ 3 by repeated subtraction | 04H |
| `program3.hex` | ADD and SUBB flags | 00H, Z = 1 |
| `program4.hex` | Rotate and mask | 20H |

These values are from simulation. We also ran program 1 on the board and got 18H. Here it is:

```asm
        MOV A, #00H
        MOV R0, #04H
        CLR C
LOOP:   ADD A, #06H
        DJNZ R0, LOOP
        MOV 30H, A
HALT:   SJMP HALT
```

`demo.asm` goes through all 16 instructions in a loop.

## Simulation

The testbench runs the demo program and checks the PC, registers and flags after every instruction. It also covers overflow, borrow and an unknown opcode.

With ModelSim:

```
vlib work
vlog +define+SIMULATION rtl/mini_8051_core.v rtl/prog_rom.v sim/tb_mini_8051.v
vsim -c tb_mini_8051 -do "run -all; quit -f"
```

With Icarus Verilog:

```
iverilog -DSIMULATION -o tb.vvp rtl/mini_8051_core.v rtl/prog_rom.v sim/tb_mini_8051.v
vvp -n tb.vvp
```

It should end with `ALL MINI-8051 TESTS PASSED`.

## Limitations

- Direct addresses only work for 30H-3FH. Reading anywhere else gives 00H, and writes are ignored.
- Unsupported opcodes are skipped as one byte and shown as `UNK OP` on the LCD.
- There is no stack, interrupts, timers or serial port.

## Folders

```
rtl/          processor, ROM, displays, buttons and top module
sim/          testbench
tests/        board and LCD hardware tests
programs/     demo and test programs
constraints/  pins and timing
docs/         photos
```

## Team

- Essam Mohamed Elkholy
- Mohamed Awad Nabih
