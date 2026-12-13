// uart_rx.v - 8N1-style receiver, 16x oversampling, mid-bit sampling
`timescale 1ns/1ps
`default_nettype none

module uart_rx #(
    parameter integer DATA_BITS = 8,
    parameter integer STOP_BITS = 1
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  tick16,    // 16x oversampling tick
    input  wire                  rx,
    output reg  [DATA_BITS-1:0]  data,
    output reg                   valid,     // one clk pulse when a byte completes
    output reg                   frame_err  // one clk pulse if stop bit was low
);
    localparam integer S_IDLE  = 2'd0;
    localparam integer S_START = 2'd1;
    localparam integer S_DATA  = 2'd2;
    localparam integer S_STOP  = 2'd3;

    reg [1:0]           state;
    reg [3:0]           os_cnt;
    reg [7:0]           bit_idx;
    reg [DATA_BITS-1:0] shift;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            os_cnt    <= 4'd0;
            bit_idx   <= 8'd0;
            shift     <= {DATA_BITS{1'b0}};
            data      <= {DATA_BITS{1'b0}};
            valid     <= 1'b0;
            frame_err <= 1'b0;
        end else begin
            valid     <= 1'b0;
            frame_err <= 1'b0;
            case (state)
                S_IDLE: begin
                    os_cnt <= 4'd0;
                    if (!rx) state <= S_START;   // falling edge = start bit
                end
                S_START: begin
                    if (tick16) begin
                        if (os_cnt == 4'd7) begin        // middle of start bit
                            os_cnt <= 4'd0;
                            if (rx) begin
                                state <= S_IDLE;         // glitch, abort
                            end else begin
                                bit_idx <= 8'd0;
                                state   <= S_DATA;
                            end
                        end else begin
                            os_cnt <= os_cnt + 4'd1;
                        end
                    end
                end
                S_DATA: begin
                    if (tick16) begin
                        if (os_cnt == 4'd15) begin       // middle of data bit
                            os_cnt <= 4'd0;
                            shift  <= {rx, shift[DATA_BITS-1:1]};
                            if (bit_idx == DATA_BITS - 1) begin
                                state <= S_STOP;
                            end else begin
                                bit_idx <= bit_idx + 8'd1;
                            end
                        end else begin
                            os_cnt <= os_cnt + 4'd1;
                        end
                    end
                end
                S_STOP: begin
                    if (tick16) begin
                        if (os_cnt == 4'd15) begin       // middle of stop bit
                            os_cnt    <= 4'd0;
                            data      <= shift;
                            valid     <= 1'b1;
                            frame_err <= ~rx;
                            state     <= S_IDLE;
                        end else begin
                            os_cnt <= os_cnt + 4'd1;
                        end
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule

`default_nettype wire
