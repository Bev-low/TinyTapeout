## How it works

This project is a 12-bit forward Number Theoretic Transform (NTT) butterfly
accelerator using modulus 3329, as used in Kyber/ML-KEM. It accepts two
operands, A and B, and a twiddle-factor index k, then calculates:

```text
t = (B * zeta[k]) mod 3329
X = (A + t) mod 3329
Y = (A - t) mod 3329
```

Inputs are unsigned 12-bit values (0 to 4095). Values greater than or equal
to 3329 are reduced before calculation. Outputs are in the range 0 to 3328.
The ROM holds 128 ordinary-residue twiddle factors:
`zeta[k] = 17^bitreverse7(k) mod 3329`. They are not Montgomery encoded.

The design has four modules:

- `project.v`: Tiny Tapeout interface and a shared 24-bit packet register.
- `control.v`: input/output sequencing, operation control and index register.
- `butterfly.v`: sequential modular multiplication and modular add/subtract.
- `twiddle_rom.v`: twiddle-factor lookup.

Multiplication uses modular doubling and conditional addition over 24 clock
cycles, followed by one result cycle. No general-purpose multiplier or divider
is used. Two 12-bit operands are packed into three 8-bit transfers; the two
results are returned in the same way.

An external CPU or microcontroller stores the polynomial and schedules the
butterflies. For a full Kyber forward NTT, the host uses stages with lengths
128, 64, 32, 16, 8, 4 and 2, and programs the appropriate twiddle index for
each group. The chip does not contain full-polynomial RAM or an autonomous
NTT sequencer. Inverse NTT and complete ML-KEM operations are not implemented.

The initial clock target is 1 MHz and the requested size is one tile.
Physical fit and maximum clock frequency require confirmation by the
selected Tiny Tapeout implementation flow.

## How to test

Select the project on the Tiny Tapeout board. Supply a clock and hold
`rst_n` low for at least two clock cycles, then release it away from a rising
clock edge. The selected design must have `ena` high. Reset clears pending
operations and sets the twiddle index to 1.

### Pin assignments

| Pins | Direction | Function |
|---|---|---|
| `ui_in[7:0]` | Input | Operand byte or twiddle index |
| `uo_out[7:0]` | Output | Current result byte; zero when VALID is low |
| `uio[2:0]` | Input | Command code |
| `uio[3]` | Input | Command STROBE |
| `uio[4]` | Output | BUSY: calculation in progress |
| `uio[5]` | Output | VALID: result byte available |
| `uio[6]` | Output | READY: idle or accepting operand bytes |
| `uio[7]` | Output | Reserved, always zero |

The upper four bidirectional pins are always outputs (`uio_oe = 0xF0`);
the host must not drive them. Commands and input data must be stable before
the rising clock edge. Each rising edge with STROBE high accepts one command
when that command is valid for the current state. Keep STROBE low between
commands, unless intentionally transferring one command per clock.
The interface is synchronous; it does not synchronize asynchronous inputs.

### Commands

| Command | Code | Accepted when | Operation |
|---|---|---|---|
| BEGIN | 1 | Idle or loading | Start/restart a three-byte input packet |
| BYTE | 2 | Loading | Accept one byte; the third starts calculation |
| SET_K | 3 | Idle | Set k from `ui_in[6:0]`; bit 7 is ignored |
| READ | 4 | VALID is high | Consume the currently displayed output byte |

Other commands and commands sent in the wrong state are ignored. SET_K is
not accepted during loading, even though READY is high. The host must track
its packet state. The index is retained until another valid SET_K or reset.

### Transaction sequence

1. While idle, issue SET_K with the required index (0 to 127).
2. Issue BEGIN.
3. Issue BYTE three times, sending `A[11:4]`, then `{A[3:0], B[11:8]}`,
   then `B[7:0]`.
4. Wait until VALID is high. With no enable pauses, it asserts 27 clocks
   after the rising edge accepting the third input byte.
5. Sample `uo_out` before each READ command. The three bytes are `X[11:4]`,
   then `{X[3:0], Y[11:8]}`, then `Y[7:0]`.
6. The third READ returns the controller to idle, ready for a new packet.

Output data is retained until READ. If ena goes low, all state freezes and
commands are ignored; reset still works. Poll VALID rather than relying on
a fixed delay when enable pauses are possible.

### Worked example

Select k=0, giving zeta=1, and use A=1, B=2.

| Step | Command code | `ui_in` |
|---|---|---|
| Select twiddle | 3 | `0x00` |
| Start packet | 1 | `0x00` (ignored) |
| First byte | 2 | `0x00` |
| Second byte | 2 | `0x10` |
| Third byte | 2 | `0x02` |

Assert STROBE for each command. Wait for VALID. Read and consume the three
output bytes: `0x00`, `0x3D`, `0x00`. These reconstruct X=3 and Y=3328.
Both results are modulo 3329; Y represents -1.

### Simulation

Install the dependencies in `test/requirements.txt` and Icarus Verilog, then
run `make -C test` from the project root. The supplied Cocotb suite checks
known values, all twiddle indices, random arithmetic, packet transfers,
reset/enable behavior and a CPU-driven full forward NTT. Do not insert
`cocotb.pass_test()` at the start of these tests: that would bypass the checks.

Python syntax and reference mathematics have been checked. RTL simulation,
gate-level testing and physical implementation have not yet been completed.

## External hardware

- A Tiny Tapeout development board with this project selected.
- An external microcontroller or FPGA to supply operands and commands and
  read result/status pins. It can also generate the project clock and reset.
- Suitable GPIO connections with a shared ground and voltage levels
  compatible with the development board.

No VGA display, framebuffer, external RAM chip or dedicated PMOD is required.
For a full NTT, the host stores the coefficients in its own memory.