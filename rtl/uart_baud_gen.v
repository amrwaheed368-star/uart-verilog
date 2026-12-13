// uart_baud_gen.v - baud-rate and 16x oversampling tick generator
`timescale 1ns/1ps
`default_nettype none

module uart_baud_gen #(
    parameter integer CLK_FREQ = 50_000_000,   // input clock in Hz
    parameter integer BAUD     = 115_200       // target line rate in bits/s
) (
    input  wire clk,
    input  wire rst_n,
    output reg  tick16,   // one clk wide, CLK_FREQ/(BAUD*16) cycles apart
    output reg  tick      // one clk wide, CLK_FREQ/BAUD cycles apart
);
    localparam integer DIV16_RAW = CLK_FREQ / (BAUD * 16);
    localparam integer DIV16     = (DIV16_RAW < 1) ? 1 : DIV16_RAW;
    localparam integer CNT_W     = (DIV16 <= 2) ? 1 : $clog2(DIV16);

    reg [CNT_W-1:0] cnt16;
    reg [3:0]       div16;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt16  <= {CNT_W{1'b0}};
            div16  <= 4'd0;
            tick16 <= 1'b0;
            tick   <= 1'b0;
        end else begin
            tick16 <= 1'b0;
            tick   <= 1'b0;
            if (cnt16 == DIV16 - 1) begin
                cnt16  <= {CNT_W{1'b0}};
                tick16 <= 1'b1;
                if (div16 == 4'd15) begin
                    div16 <= 4'd0;
                    tick  <= 1'b1;
                end else begin
                    div16 <= div16 + 4'd1;
                end
            end else begin
                cnt16 <= cnt16 + 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
