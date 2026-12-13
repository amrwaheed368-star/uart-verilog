# uart-verilog

A small, synthesizable UART core in plain Verilog-2001-style RTL: a parameterised
baud generator, a transmitter, a receiver and a top-level wrapper, plus a
self-checking testbench that runs under Icarus Verilog.

The core sends and receives 8 data bits, LSB first, with one start bit and one
stop bit (8N1). No parity, no flow control. Data width and stop-bit count are
parameters; the baud rate is derived from the clock frequency.

## Block diagram

```
                     uart_top
  +---------------------------------------------------+
  |                                                   |
  |   +----------------+                              |
  |   |  uart_baud_gen |                              |
  |   |                |-- tick   (1x bit rate) ------+--> uart_tx
  |   |  CLK_FREQ/BAUD |                              |
  |   |                |-- tick16 (16x oversampling)--+--> uart_rx
  |   +----------------+                              |
  |                                                   |
  |   tx_data[DATA_BITS-1:0] --> uart_tx --> tx ---->|---> serial out
  |   tx_valid  ------------->     ^                  |
  |   tx_ready  <-------------     |                  |
  |                                                   |
  |   rx (serial in) --------> uart_rx --> rx_data ---|---> to user logic
  |                             |     --> rx_valid    |
  |                             +-----> rx_frame_err  |
  +---------------------------------------------------+
```

Transmit path: user logic presents `tx_data` with `tx_valid` while `tx_ready`
is high. The transmitter waits for the next bit-rate tick, drives the start bit,
then shifts out the data bits LSB first and one stop bit.

Receive path: the receiver watches for a falling edge on `rx`, waits half a bit
period (8 of the 16x ticks) to land in the middle of the start bit, then samples
every 16 ticks. `rx_valid` pulses for one clock when a byte is complete, and
`rx_frame_err` pulses if the stop bit was low.

## Files

| Path | Contents |
| --- | --- |
| `rtl/uart_baud_gen.v` | Bit-rate tick and 16x oversampling tick generator |
| `rtl/uart_tx.v` | Transmitter |
| `rtl/uart_rx.v` | Receiver with 16x oversampling and framing check |
| `rtl/uart_top.v` | Wrapper that wires the three blocks together |
| `tb/tb_uart.v` | Self-checking loopback testbench |
| `Makefile` | Build and simulation targets |

## Parameters

`uart_baud_gen`, `uart_top`:

| Parameter | Default | Meaning |
| --- | --- | --- |
| `CLK_FREQ` | `50_000_000` | Input clock frequency in Hz |
| `BAUD` | `115_200` | Line rate in bits per second |
| `DATA_BITS` | `8` | Data bits per frame (`uart_top`, `uart_tx`, `uart_rx`) |
| `STOP_BITS` | `1` | Stop bits per frame (`uart_top`, `uart_tx`, `uart_rx`) |

The baud generator needs `CLK_FREQ / (BAUD * 16)` to be at least 1. For
`CLK_FREQ = 50 MHz` and `BAUD = 115200` the divider is 27 clocks per
oversampling tick, and one bit lasts 434 clock cycles.

## Ports

### uart_baud_gen

| Port | Dir | Width | Description |
| --- | --- | --- | --- |
| `clk` | in | 1 | System clock |
| `rst_n` | in | 1 | Active-low synchronous reset |
| `tick16` | out | 1 | One-clock pulse every `CLK_FREQ/(BAUD*16)` cycles |
| `tick` | out | 1 | One-clock pulse every `CLK_FREQ/BAUD` cycles |

### uart_tx

| Port | Dir | Width | Description |
| --- | --- | --- | --- |
| `clk` | in | 1 | System clock |
| `rst_n` | in | 1 | Active-low reset |
| `tick` | in | 1 | Bit-rate tick from `uart_baud_gen` |
| `data` | in | `DATA_BITS` | Byte to send |
| `valid` | in | 1 | Assert with `data` when `ready` is high |
| `tx` | out | 1 | Serial output, idles high |
| `ready` | out | 1 | High when the transmitter can accept a byte |

### uart_rx

| Port | Dir | Width | Description |
| --- | --- | --- | --- |
| `clk` | in | 1 | System clock |
| `rst_n` | in | 1 | Active-low reset |
| `tick16` | in | 1 | 16x tick from `uart_baud_gen` |
| `rx` | in | 1 | Serial input |
| `data` | out | `DATA_BITS` | Last byte received |
| `valid` | out | 1 | One-clock pulse when `data` is valid |
| `frame_err` | out | 1 | One-clock pulse when the stop bit was low |

### uart_top

| Port | Dir | Width | Description |
| --- | --- | --- | --- |
| `clk` | in | 1 | System clock |
| `rst_n` | in | 1 | Active-low reset |
| `tx_data` | in | `DATA_BITS` | Byte to transmit |
| `tx_valid` | in | 1 | Start a transmission |
| `tx_ready` | out | 1 | Transmitter can accept a byte |
| `tx` | out | 1 | Serial output |
| `rx` | in | 1 | Serial input |
| `rx_data` | out | `DATA_BITS` | Byte received |
| `rx_valid` | out | 1 | One-clock pulse when `rx_data` is valid |
| `rx_frame_err` | out | 1 | One-clock pulse on a framing error |

## Simulation

Requires Icarus Verilog 10 or newer (`iverilog` and `vvp` on the PATH).

```sh
make sim          # compile and run the testbench
make wave         # run, then point gtkwave at tb_uart.vcd
make lint         # elaborate the RTL only, no testbench
make clean
```

Or by hand:

```sh
iverilog -g2012 -Wall -o build/tb_uart rtl/*.v tb/tb_uart.v
vvp build/tb_uart
```

The testbench clocks the design at 50 MHz with `BAUD = 115200`, ties `tx` back
to `rx` (loopback) and checks:

1. seven single bytes sent one at a time: `0x55`, `0xA3`, `0x00`, `0xFF`,
   `0x01`, `0x80`, `0x7E`;
2. two bytes sent back to back: `0xDE`, `0xAD`;
3. a framing error: the line is held low past a full frame and the testbench
   checks that `rx_frame_err` fires.

It prints one line per check, a count of checks and errors, and `RESULT: PASS`
or `RESULT: FAIL`. A watchdog stops the run with a failure if it does not
finish within 5 ms of simulated time.

## What was verified

**Verified on:** Icarus Verilog 11.0 (stable), Linux x86-64, 13 December 2026.

Full run of the testbench above:

```
ok  : sent 0x55, received 0x55
ok  : sent 0xa3, received 0xa3
ok  : sent 0x00, received 0x00
ok  : sent 0xff, received 0xff
ok  : sent 0x01, received 0x01
ok  : sent 0x80, received 0x80
ok  : sent 0x7e, received 0x7e
ok  : sent 0xde, received 0xde
ok  : sent 0xad, received 0xad
ok  : framing error flagged as expected
---------------------------------------------
checks run : 17
errors     : 0
RESULT: PASS - all checks passed
---------------------------------------------
```

That covers simulation only. The design has not been synthesised, placed and
routed, or run on a board, so timing closure and hardware bring-up are still to
do.

## Notes and limits

- Clock domain: everything is synchronous to `clk`; `rst_n` is sampled on the
  clock, so it needs to be held low for a few cycles after power-up.
- The receiver needs an accurate clock: 16x oversampling tolerates a few
  percent of baud-rate error between the two ends, not more.
- There is no FIFO, no parity, no hardware flow control and no address or
  register interface. Add those around `uart_top` if a design needs them.

## License

MIT, see `LICENSE`. Copyright (c) 2026 Amr Waheed Mohamed Abdallah.
