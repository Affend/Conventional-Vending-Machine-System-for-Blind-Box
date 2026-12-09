// =============================================================================
// vm_core.sv
// Top-level: Conventional Vending Machine untuk Blind Box (FSM, SKY130)
// Tugas Besar Aplikasi Sistem Digital - Telkom University
//
// STATUS: KERANGKA (progress awal). Hanya port list + parameter.
//         Instansiasi 6 submodul menyusul:
//           input_handler, payment_processor, decision_logic,
//           fsm_controller, dispense_controller, output_feedback
//
// Clock satu domain (clk), reset sinkron aktif-low (rst_n).
// Total pin sinyal: 10 input + 29 output = 39 (belum termasuk VDD/VSS).
// =============================================================================

// Parameter baru dipakai setelah submodul diinstansiasi; hapus lint_off ini nanti.
/* verilator lint_off UNUSEDPARAM */
module vm_core #(
    parameter int CLK_FREQ_HZ      = 10_000_000, // frekuensi clk (Hz), konversi ms -> siklus
    parameter int PRICE_K          = 30,         // harga satu blind box (ribu)
    parameter int INIT_STOCK       = 5,          // isi awal stok tiap item saat reset (4 bit, maks 15)
    parameter int PAY_TIMEOUT_MS   = 30_000,     // batas waktu pembayaran (ms)
    parameter int MOTOR_TIMEOUT_MS = 3_000       // batas waktu motor sebelum dispense_fail (ms)
) (
    // ---------------------------------------------------------------- input
    input  logic       clk,             // clock sistem
    input  logic       rst_n,           // reset sinkron aktif-low: stok = INIT_STOCK, saldo = 0
    input  logic [3:0] btn_item,        // tombol pilih item 0..3 (satu bit per item)
    input  logic       coin_5k,         // pulsa 1 siklus: koin 5k masuk
    input  logic       coin_10k,        // pulsa 1 siklus: koin 10k masuk
    input  logic       coin_20k,        // pulsa 1 siklus: koin 20k masuk
    input  logic       item_sensor,     // sensor barang keluar (1 = terdeteksi)

    // --------------------------------------------------------------- output
    output logic [3:0] motor_en,        // enable motor dispenser item 0..3
    output logic       led_ready,       // mesin siap (S_IDLE)
    output logic       led_process,     // cek stok / menunggu pembayaran
    output logic       led_dispense,    // sedang mengeluarkan barang
    output logic       led_error,       // stok habis / timeout / dispense gagal
    output logic       buzzer,          // indikator bunyi
    output logic [5:0] balance_k,       // saldo saat ini (ribu, 0..63)
    output logic       change_valid,    // kembalian valid (setelah dispense_done)
    output logic [5:0] change_amount_k, // nominal kembalian (ribu)
    output logic       refund_valid,    // refund valid (timeout / stok habis / dispense gagal)
    output logic [5:0] refund_amount_k  // nominal refund (ribu)
);

    // TODO: instansiasi submodul. Sementara output diberi nilai default
    //       agar kerangka dapat di-lint dan disintesis.
    assign motor_en        = 4'b0000;
    assign led_ready       = 1'b0;
    assign led_process     = 1'b0;
    assign led_dispense    = 1'b0;
    assign led_error       = 1'b0;
    assign buzzer          = 1'b0;
    assign balance_k       = 6'd0;
    assign change_valid    = 1'b0;
    assign change_amount_k = 6'd0;
    assign refund_valid    = 1'b0;
    assign refund_amount_k = 6'd0;

    // Input belum dipakai pada kerangka ini.
    logic unused_ok;
    assign unused_ok = &{1'b0, clk, rst_n, btn_item, coin_5k, coin_10k,
                         coin_20k, item_sensor};

endmodule
/* verilator lint_on UNUSEDPARAM */
