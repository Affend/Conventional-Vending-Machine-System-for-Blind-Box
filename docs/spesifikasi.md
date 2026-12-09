# Spesifikasi Sistem — Conventional Vending Machine untuk Blind Box

**Mata kuliah:** Aplikasi Sistem Digital — Telkom University
**Judul:** Prototyping Conventional Vending Machine untuk Blind Box berbasis FSM dengan PDK SkyWater SKY130
**Modul top (chip):** `vm_core`
**Status dokumen:** Progress awal (gambaran cara kerja + blackbox IC)

---

## 1. Deskripsi Singkat

`vm_core` adalah IC pengendali vending machine blind box berbasis *Finite State Machine* (FSM).
Mesin menjual **4 jenis blind box** (item 0–3) dengan **harga tetap 30k**. Pembeli memilih
item dengan tombol, memasukkan koin 5k / 10k / 20k, lalu mesin menggerakkan motor
dispenser item tersebut. Sensor item memastikan barang benar-benar keluar. Jika saldo lebih,
kembalian dikeluarkan **setelah** barang berhasil keluar; jika pembayaran *timeout* atau
dispense gagal, seluruh saldo di-*refund*.

Isi blind box sudah tersegel dari pabrik, sehingga mesin **tidak mengacak item** — mesin
hanya mengeluarkan box dari slot item yang dipilih.

Seluruh logika berjalan pada satu domain clock `clk` dengan reset sinkron aktif-low `rst_n`.

## 2. Kebutuhan Fungsional

| No | Kebutuhan |
|----|-----------|
| F1 | Pembeli memilih satu dari 4 item lewat tombol `btn_item[3:0]` (debounce + sinkronisasi di `input_handler`, hasil `item_id[1:0]` + `select_done`). |
| F2 | Setiap item punya register stok 4 bit, diisi `INIT_STOCK` saat reset (tanpa SRAM, tanpa restock). |
| F3 | Jika stok item terpilih = 0, transaksi dibatalkan (masuk `S_REFUND`). |
| F4 | Koin 5k / 10k / 20k masuk sebagai pulsa 1 siklus (`coin_5k`, `coin_10k`, `coin_20k`) dan hanya diakumulasi saat `pay_enable` aktif. |
| F5 | Saldo `balance_k[5:0]` dalam satuan ribu (maks. 63k). Harga tetap `PRICE_K = 30`. |
| F6 | `paid_ok[1:0]`: `00` = kurang, `01` = pas, `10` = lebih. Pembayaran sah jika `01` atau `10`. |
| F7 | Jika saldo belum cukup dalam `PAY_TIMEOUT_MS`, saldo di-refund (`refund_valid` + `refund_amount_k`). |
| F8 | Saat dispense, stok item dikurangi 1 dan motor item terpilih (`motor_en[item_id]`) dinyalakan. |
| F9 | `item_sensor` mendeteksi barang keluar → `dispense_done`. Jika tidak terdeteksi dalam `MOTOR_TIMEOUT_MS` → `dispense_fail`. |
| F10 | Setelah `dispense_done`, jika saldo > harga, kembalian `balance_k − PRICE_K` dikeluarkan lewat `change_valid` + `change_amount_k`. |
| F11 | Setelah `dispense_fail`, stok dikembalikan (+1) dan seluruh saldo di-refund. |
| F12 | Saldo hanya di-reset **setelah** `dispense_done` atau **setelah** refund selesai (bukan saat `fsm_dispense`), agar uang tetap dapat dikembalikan bila dispense gagal. |
| F13 | Indikator LED & buzzer (`output_feedback`) mencerminkan state FSM utama. |
| F14 | `PAY_TIMEOUT_MS` dan `MOTOR_TIMEOUT_MS` adalah parameter milidetik yang dikonversi ke siklus memakai `CLK_FREQ_HZ`, sehingga dapat dikecilkan saat simulasi. |

### Parameter

| Parameter | Default | Keterangan |
|-----------|---------|------------|
| `CLK_FREQ_HZ` | 10_000_000 | Frekuensi clock (Hz), untuk konversi ms → siklus |
| `PRICE_K` | 30 | Harga satu blind box (ribu) |
| `INIT_STOCK` | 5 | Isi awal stok tiap item saat reset (4 bit, maks. 15) |
| `PAY_TIMEOUT_MS` | 30_000 | Batas waktu pembayaran (ms) |
| `MOTOR_TIMEOUT_MS` | 3_000 | Batas waktu motor sebelum dianggap gagal (ms) |

> Nilai default `CLK_FREQ_HZ`, `INIT_STOCK`, dan kedua timeout masih usulan awal dan dapat diubah.

## 3. Arsitektur Modul

| Modul | Jenis | Fungsi | Sinyal keluaran utama |
|-------|-------|--------|-----------------------|
| `input_handler` | sekuensial | Debounce + sinkronisasi tombol & koin | `item_id[1:0]`, `select_done`, pulsa koin tersinkron |
| `payment_processor` | sekuensial | Akumulasi saldo saat `pay_enable`, hitung kembalian & refund | `balance_k[5:0]`, `paid_ok[1:0]`, `change_valid`, `change_amount_k[5:0]`, `refund_valid`, `refund_amount_k[5:0]` |
| `decision_logic` | kombinasional | **Hanya memberi status** | `stock_ok`, `money_ok` |
| `fsm_controller` | sekuensial (control path) | **Satu-satunya** sumber perintah | `pay_enable`, `fsm_dispense`, `fsm_refund`, state |
| `dispense_controller` | sekuensial (FSM 4 state) | Mengendalikan motor & membaca sensor | `motor_en[3:0]`, `dispense_done`, `dispense_fail` |
| `output_feedback` | kombinasional | LED & buzzer dari state FSM | `led_ready`, `led_process`, `led_dispense`, `led_error`, `buzzer` |

`dispense_done` / `dispense_fail` dikirim **langsung** ke `fsm_controller`.
Diagram: [`diagrams/block_diagram.png`](diagrams/block_diagram.png).

### Sinyal Internal Antar-Modul

| Sinyal | Lebar | Dari → Ke | Jalur | Arti |
|--------|-------|-----------|-------|------|
| `item_id` | 2 | input_handler → fsm_controller, dispense_controller | data | Nomor item yang dipilih (ditahan selama transaksi) |
| `select_done` | 1 | input_handler → fsm_controller | kontrol | Pulsa: pemilihan item selesai |
| `coin_5k_s`, `coin_10k_s`, `coin_20k_s` | 1 | input_handler → payment_processor | data | Pulsa koin yang sudah disinkronkan |
| `paid_ok` | 2 | payment_processor → decision_logic | data | `00` kurang, `01` pas, `10` lebih |
| `item_stock` | 4 | fsm_controller → decision_logic | data | Isi stok item terpilih (register stok 4×4 bit berada di fsm_controller) |
| `stock_ok` | 1 | decision_logic → fsm_controller | kontrol (status) | `item_stock != 0` |
| `money_ok` | 1 | decision_logic → fsm_controller | kontrol (status) | `paid_ok == 01` atau `10` |
| `pay_enable` | 1 | fsm_controller → payment_processor | kontrol (perintah) | Izinkan akumulasi koin |
| `fsm_dispense` | 1 | fsm_controller → dispense_controller | kontrol (perintah) | Pulsa: mulai dispense |
| `fsm_refund` | 1 | fsm_controller → payment_processor | kontrol (perintah) | Pulsa: refund seluruh saldo lalu reset saldo |
| `dispense_done` | 1 | dispense_controller → fsm_controller, payment_processor | kontrol (status) | Pulsa: barang keluar; payment_processor melepas kembalian lalu reset saldo |
| `dispense_fail` | 1 | dispense_controller → fsm_controller | kontrol (status) | Pulsa: barang tidak terdeteksi sampai `MOTOR_TIMEOUT_MS` |
| `fsm_state` | 3 | fsm_controller → output_feedback | kontrol | State FSM utama (6 state, 3 bit) |

> Perintah (`pay_enable`, `fsm_dispense`, `fsm_refund`) hanya berasal dari `fsm_controller`.
> `dispense_done` yang ikut dibaca `payment_processor` adalah sinyal **status**, bukan perintah.

## 4. Blackbox IC — Tabel Pin `vm_core`

Diagram: [`diagrams/blackbox_ic.png`](diagrams/blackbox_ic.png).

### Input

| Port | Arah | Lebar | Fungsi |
|------|------|-------|--------|
| `clk` | input | 1 | Clock sistem (satu domain) |
| `rst_n` | input | 1 | Reset sinkron aktif-low; mengisi stok dengan `INIT_STOCK`, saldo = 0 |
| `btn_item` | input | 4 | Tombol pemilihan item 0–3 (satu bit per item) |
| `coin_5k` | input | 1 | Pulsa 1 siklus: koin 5k masuk |
| `coin_10k` | input | 1 | Pulsa 1 siklus: koin 10k masuk |
| `coin_20k` | input | 1 | Pulsa 1 siklus: koin 20k masuk |
| `item_sensor` | input | 1 | Sensor barang keluar dari slot (1 = terdeteksi) |

### Output

| Port | Arah | Lebar | Fungsi |
|------|------|-------|--------|
| `motor_en` | output | 4 | Enable motor dispenser item 0–3 |
| `led_ready` | output | 1 | Mesin siap menerima pilihan (`S_IDLE`) |
| `led_process` | output | 1 | Sedang cek stok / menunggu pembayaran |
| `led_dispense` | output | 1 | Sedang mengeluarkan barang |
| `led_error` | output | 1 | Stok habis / timeout / dispense gagal (refund) |
| `buzzer` | output | 1 | Bunyi indikator (mis. saat error/refund) |
| `balance_k` | output | 6 | Saldo saat ini dalam ribu (0–63) |
| `change_valid` | output | 1 | Kembalian valid (dikeluarkan setelah `dispense_done`) |
| `change_amount_k` | output | 6 | Nominal kembalian dalam ribu |
| `refund_valid` | output | 1 | Refund valid (timeout / stok habis / dispense gagal) |
| `refund_amount_k` | output | 6 | Nominal refund dalam ribu |

### Ringkasan Jumlah Pin

| Kelompok | Jumlah port | Jumlah bit (pin) |
|----------|-------------|------------------|
| Input | 7 | 1+1+4+1+1+1+1 = **10** |
| Output | 11 | 4+1+1+1+1+1+6+1+6+1+6 = **29** |
| **Total** | **18** | **39 pin sinyal** (belum termasuk pin catu daya VDD/VSS) |

## 5. FSM Utama (`fsm_controller`)

Diagram: [`diagrams/fsm_main.png`](diagrams/fsm_main.png).

State (enum, 6 state): `S_IDLE`, `S_CHECK_STOCK`, `S_CHECK_MONEY`, `S_DISPENSE`,
`S_WAIT_DISPENSE`, `S_REFUND`.

### Tabel Transisi

| State sekarang | Kondisi | State berikut | Aksi / output |
|----------------|---------|---------------|---------------|
| `S_IDLE` | `select_done = 1` | `S_CHECK_STOCK` | simpan `item_id` |
| `S_IDLE` | lainnya | `S_IDLE` | `led_ready` |
| `S_CHECK_STOCK` | `stock_ok = 0` (stok 0) | `S_REFUND` | — |
| `S_CHECK_STOCK` | `stock_ok = 1` | `S_CHECK_MONEY` | mulai timer pembayaran |
| `S_CHECK_MONEY` | `paid_ok = 01` atau `10` (`money_ok = 1`) | `S_DISPENSE` | — |
| `S_CHECK_MONEY` | timeout `PAY_TIMEOUT_MS` | `S_REFUND` | — |
| `S_CHECK_MONEY` | lainnya (`paid_ok = 00`) | `S_CHECK_MONEY` | `pay_enable = 1` (akumulasi koin) |
| `S_DISPENSE` | — (tanpa syarat) | `S_WAIT_DISPENSE` | pulsa `fsm_dispense`, stok[item] − 1 |
| `S_WAIT_DISPENSE` | `dispense_done = 1` | `S_IDLE` | keluarkan kembalian bila `paid_ok = 10`, lalu reset saldo |
| `S_WAIT_DISPENSE` | `dispense_fail = 1` | `S_REFUND` | stok[item] + 1 |
| `S_WAIT_DISPENSE` | lainnya | `S_WAIT_DISPENSE` | — |
| `S_REFUND` | — (tanpa syarat) | `S_IDLE` | pulsa `fsm_refund`, refund seluruh saldo lalu reset saldo |

## 6. FSM `dispense_controller`

Diagram: [`diagrams/fsm_dispense.png`](diagrams/fsm_dispense.png).

| State sekarang | Kondisi | State berikut | Output |
|----------------|---------|---------------|--------|
| `D_IDLE` | `fsm_dispense = 1` | `D_RUNNING` | mulai timer motor |
| `D_IDLE` | lainnya | `D_IDLE` | `motor_en = 0000` |
| `D_RUNNING` | `item_sensor = 1` | `D_SUCCESS` | `motor_en[item_id] = 1` |
| `D_RUNNING` | timeout `MOTOR_TIMEOUT_MS` | `D_FAILURE` | `motor_en[item_id] = 1` |
| `D_RUNNING` | lainnya | `D_RUNNING` | `motor_en[item_id] = 1` |
| `D_SUCCESS` | — | `D_IDLE` | pulsa `dispense_done`, motor mati |
| `D_FAILURE` | — | `D_IDLE` | pulsa `dispense_fail`, motor mati |

## 7. Cara Kerja (Sudut Pandang Pembeli)

Diagram: [`diagrams/cara_kerja.png`](diagrams/cara_kerja.png).

1. Pembeli menekan tombol item (0–3).
2. Mesin mengecek stok. Stok habis → LED error, transaksi batal.
3. Pembeli memasukkan koin 5k / 10k / 20k; saldo tampil di `balance_k`.
4. Jika saldo ≥ 30k → lanjut dispense. Jika waktu habis sebelum cukup → refund seluruh saldo.
5. Motor item terpilih berputar; sensor menunggu barang jatuh.
6. Sensor mendeteksi → sukses, kembalian dikeluarkan bila saldo > 30k.
   Sensor tidak mendeteksi sampai batas waktu → gagal, stok dikembalikan, saldo di-refund.
