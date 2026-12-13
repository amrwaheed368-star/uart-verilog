// uart_top.v - transmitter + receiver + baud generator
`timescale 1ns/1ps
`default_nettype none

module uart_top #(
    parameter integer CLK_FREQ  = 50_000_000,
    parameter integer BAUD      = 115_200,
    parameter integer DATA_BITS = 8,
    parameter integer STOP_BITS = 1
) (
    input  wire                 clk,
    input  wire                 rst_n,
    // transmit side
    input  wire [DATA_BITS-1:0] tx_data,
    input  wire                 tx_valid,
    output wire                 tx_ready,
    output wire                 tx,
    // receive side
    input  wire                 rx,
    output wire [DATA_BITS-1:0] rx_data,
    output wire                 rx_valid,
    output wire                 rx_frame_err
);
    wire tick;
    wire tick16;

    uart_baud_gen #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD     (BAUD)
    ) u_baud (
        .clk    (clk),
        .rst_n  (rst_n),
        .tick16 (tick16),
        .tick   (tick)
    );

    uart_tx #(
        .DATA_BITS (DATA_BITS),
        .STOP_BITS (STOP_BITS)
    ) u_tx (
        .clk   (clk),
        .rst_n (rst_n),
        .tick  (tick),
        .data  (tx_data),
        .valid (tx_valid),
        .tx    (tx),
        .ready (tx_ready)
    );

    uart_rx #(
        .DATA_BITS (DATA_BITS),
        .STOP_BITS (STOP_BITS)
    ) u_rx (
        .clk       (clk),
        .rst_n     (rst_n),
        .tick16    (tick16),
        .rx        (rx),
        .data      (rx_data),
        .valid     (rx_valid),
        .frame_err (rx_frame_err)
    );
endmodule

`default_nettype wire
