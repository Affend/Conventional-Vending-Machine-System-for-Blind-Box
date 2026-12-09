# Outline Slide — Presentasi Progress Awal

**Prototyping Conventional Vending Machine untuk Blind Box berbasis FSM dengan PDK SkyWater SKY130**
Tugas Besar Aplikasi Sistem Digital — Telkom University

---

## Slide 1 — Judul & Anggota

- Judul: *Prototyping Conventional Vending Machine untuk Blind Box berbasis FSM dengan PDK SkyWater SKY130*
- Mata kuliah: Aplikasi Sistem Digital
- Anggota kelompok (5 orang):
  1. Nama — NIM
  2. Nama — NIM
  3. Nama — NIM
  4. Nama — NIM
  5. Nama — NIM
- Dosen pengampu: …

**Diagram:** —

---

## Slide 2 — Latar Belakang

- Blind box populer; isi tersegel dari pabrik, pembeli hanya memilih jenis box.
- Vending machine konvensional (koin) cocok untuk penjualan mandiri tanpa operator.
- Logika kendali vending machine adalah contoh klasik FSM → cocok diwujudkan sebagai IC digital.
- Target: rancang IC `vm_core` dengan PDK open-source SkyWater SKY130.
- Lingkup: 4 jenis box, harga tetap 30k, koin 5k / 10k / 20k, ada kembalian dan refund.

**Diagram:** —

---

## Slide 3 — Cara Kerja Sistem

- Pembeli pilih box (tombol 0–3) → mesin cek stok.
- Masukkan koin; saldo tampil (`balance_k`).
- Saldo ≥ 30k → motor box terpilih berputar; waktu bayar habis → refund.
- Sensor mendeteksi box jatuh → sukses + kembalian (jika saldo > 30k).
- Sensor tidak mendeteksi sampai batas waktu motor → gagal, stok dikembalikan, refund.
- Saldo baru di-reset setelah sukses atau setelah refund (uang aman bila dispense gagal).

**Diagram:** `docs/diagrams/cara_kerja.png`

---

## Slide 4 — Blackbox IC `vm_core`

- Input (7 port, 10 pin): `clk`, `rst_n`, `btn_item[3:0]`, `coin_5k`, `coin_10k`, `coin_20k`, `item_sensor`.
- Output (11 port, 29 pin): `motor_en[3:0]`, 4 LED, `buzzer`, `balance_k[5:0]`,
  `change_valid` + `change_amount_k[5:0]`, `refund_valid` + `refund_amount_k[5:0]`.
- Total 39 pin sinyal (belum termasuk VDD/VSS).
- Parameter: `CLK_FREQ_HZ`, `PRICE_K = 30`, `INIT_STOCK`, `PAY_TIMEOUT_MS`, `MOTOR_TIMEOUT_MS`.
- Satu domain clock, reset sinkron aktif-low.

**Diagram:** `docs/diagrams/blackbox_ic.png` (tabel pin lengkap: `docs/spesifikasi.md` §4)

---

## Slide 5 — Block Diagram (6 Modul)

- `input_handler`: debounce + sinkronisasi tombol & koin → `item_id`, `select_done`.
- `payment_processor`: akumulasi saldo saat `pay_enable`, `paid_ok`, kembalian & refund.
- `decision_logic` (kombinasional): hanya status `stock_ok`, `money_ok`.
- `fsm_controller`: satu-satunya pemberi perintah `pay_enable`, `fsm_dispense`, `fsm_refund`; menyimpan stok 4×4 bit.
- `dispense_controller`: motor + sensor → `dispense_done` / `dispense_fail` langsung ke FSM.
- `output_feedback` (kombinasional): LED & buzzer dari state FSM.
- Merah = control path, biru = datapath.

**Diagram:** `docs/diagrams/block_diagram.png`

---

## Slide 6 — FSM Utama & FSM Dispense

- FSM utama (6 state): `S_IDLE` → `S_CHECK_STOCK` → `S_CHECK_MONEY` → `S_DISPENSE` → `S_WAIT_DISPENSE` → `S_IDLE`.
- Jalur gagal ke `S_REFUND`: stok 0, timeout pembayaran, atau `dispense_fail` (stok +1).
- `S_DISPENSE`: pulsa `fsm_dispense`, stok −1; kembalian keluar setelah `dispense_done`.
- FSM dispense (4 state): `D_IDLE` → `D_RUNNING` → `D_SUCCESS` / `D_FAILURE` → `D_IDLE`.
- `D_RUNNING`: motor item menyala sampai `item_sensor = 1` atau `MOTOR_TIMEOUT_MS` habis.

**Diagram:** `docs/diagrams/fsm_main.png`, `docs/diagrams/fsm_dispense.png`

---

## Slide 7 — Rencana Selanjutnya

- Menulis RTL SystemVerilog keenam modul + instansiasi di `vm_core`.
- Testbench & simulasi (timeout dikecilkan lewat parameter): skenario pas, lebih, kurang/timeout, stok habis, dispense gagal.
- Lint Verilator bersih (`--lint-only -Wall`).
- Uji di FPGA (prototipe).
- Alur RTL-to-GDS dengan LibreLane + PDK SKY130.

**Diagram:** —
