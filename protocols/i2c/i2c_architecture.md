# I2C Master/Slave Architecture (`v2-sram-10core`)

The I2C protocol family is the most feature-complete in the emulator, with **7 microcode variants** covering master TX, master RX, slave TX, slave RX, 10-bit addressing (master and slave), and multi-master arbitration. Each variant runs on a single core emulating open-drain I2C on Pin 0 (SDA) and Pin 1 (SCL).

---

## Variant Matrix

| Program | Role | Features |
|---------|------|----------|
| `i2c_master.asm` | Master TX | Start condition, 8-bit write, clock stretching detection, timeout recovery |
| `i2c_master_rx.asm` | Master RX | 8-bit read with clock stretching support |
| `i2c_master_10bit.asm` | Master TX (10-bit) | 3-byte sequence: header + addr_low + data |
| `i2c_master_arb.asm` | Master TX + arbitration | SDA back-read during '1' bits, `0xEE` error code on loss |
| `i2c_slave.asm` | Slave RX | Start condition detection, 8-bit receive |
| `i2c_slave_10bit.asm` | Slave RX (10-bit) | 3-byte receive: header + addr_low + payload |
| `i2c_slave_tx.asm` | Slave TX | SCL-synchronised 8-bit transmit |

---

## Pin Mapping (Open-Drain Emulation)

| Pin | Signal | Emulation |
|-----|--------|-----------|
| 0 | SDA | `PIN_DIR` bit 0: `1` = drive low (output `0`), `0` = release (high-Z, pulled up externally) |
| 1 | SCL | `PIN_DIR` bit 1: `1` = drive low, `0` = release |

The key insight is that `PIN_DIR` doubles as the open-drain driver: setting a pin as output with `SET0` drives the line low, while setting it as input releases it to the pull-up. The 4 `PIN_DIR` states used:
- `0` = both released (high-Z)
- `1` = SDA driven low, SCL released
- `2` = SCL driven low, SDA released
- `3` = both driven low

---

## Master TX (`i2c_master.asm`)

1. **Start condition:** SDA low while SCL high (`PIN_DIR = 1`), wait 60 timer ticks, then pull SCL low (`PIN_DIR = 3`).
2. **Bit loop:** For each of 8 bits (MSB-first via SHL + JMPC):
   - Set SDA direction based on bit value.
   - Release SCL (clock high) and check `PIN_STATE` bit 1 inside `CLK_STRETCH` (255-tick `TIMER_L` loaded beforehand).
   - Hold SCL high for 24 ticks, then pull low again.
3. **`SHARED_0`** saves the current `PIN_DIR` state so SCL can be pulled low while preserving SDA direction.
4. **Clock-stretch / timeout behaviour:** Both `i2c_master.asm` and `i2c_master_rx.asm` sample `PIN_STATE` once at the top of `CLK_STRETCH`; if SCL is still low, they execute `LOAD TIMER_L`, which hardware-stalls until `timer_zero == 1` (the full 255 ticks) and returns `0` (so `JMPNZ CLK_STRETCH` is not taken) rather than continuously polling SCL during the 255-tick window, immediately falling into bus release (`PIN_DIR = 0`) and byte retry.

## Master RX (`i2c_master_rx.asm`)

Reverses the data direction: SDA is released (input), SCL is toggled by the master. On each SCL high phase, `PIN_STATE` bit 0 is sampled and shifted MSB-first into `R2`. Completed bytes go to `TX_FIFO`.

## Arbitration (`i2c_master_arb.asm`)

Extends master TX with SDA back-reading: when transmitting a '1' (SDA released), the core samples `PIN_STATE` bit 0. If another master is driving SDA low (dominant), arbitration is lost — the core releases the bus and writes `0xEE` to `TX_FIFO` as an error code.

## 10-Bit Addressing (`i2c_master_10bit.asm` / `i2c_slave_10bit.asm`)

Uses `SHARED_0` as a byte counter (3 → 0) to sequence through the 3-byte 10-bit addressing frame: header byte (5-bit prefix + 2 upper address bits + R/W), low address byte, and data byte.

## Slave RX/TX

- **Slave RX** (`i2c_slave.asm`): Waits for start condition (`SCL=1, SDA=0` → `PIN_STATE = 0b10`), then samples SDA on each SCL rising edge, MSB-first.
- **Slave TX** (`i2c_slave_tx.asm`): Waits for SCL low, drives SDA with the current bit, waits for SCL high (the master's clock), and loops for 8 bits.

---

## Timing

- **SCL low time:** 48 timer ticks (960 ns at 50 MHz)
- **SCL high time:** 24 timer ticks (480 ns)
- **Start setup/hold:** 60 timer ticks (1.2 µs at 50 MHz; note that none of the I2C `.asm` variants implement a STOP condition)
- **Effective SCL frequency:** ~690 kHz (within I2C Fast-mode 400 kHz / Fast-mode Plus 1 MHz range, depending on timer configuration)
