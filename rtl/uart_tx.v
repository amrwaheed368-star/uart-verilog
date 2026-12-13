// uart_tx.v - 8N1-style transmitter with parameterised data width
`timescale 1ns/1ps
`default_nettype none

module uart_tx #(
    parameter integer DATA_BITS = 8,
    parameter integer STOP_BITS = 1
) (
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 tick,      // bit-rate tick from uart_baud_gen
    input  wire [DATA_BITS-1:0] data,
    input  wire                 valid,
    output reg                  tx,
    output wire                 ready
);
    localparam integer S_IDLE  = 3'd0;
    localparam integer S_WAIT  = 3'd1;   // wait for a tick so the start bit
    localparam integer S_START = 3'd2;   // begins on a bit boundary
    localparam integer S_DATA  = 3'd3;
    localparam integer S_STOP  = 3'd4;

    reg [2:0]              state;
    reg [DATA_BITS-1:0]    shift;
    reg [7:0]              bit_idx;
    reg [7:0]              stop_cnt;

    assign ready = (state == S_IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            tx       <= 1'b1;
            shift    <= {DATA_BITS{1'b0}};
            bit_idx  <= 8'd0;
            stop_cnt <= 8'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    tx <= 1'b1;
                    if (valid) begin
                        shift   <= data;
                        bit_idx <= 8'd0;
                        state   <= S_WAIT;
                    end
                end
                S_WAIT: begin
                    if (tick) begin
                        tx    <= 1'b0;            // start bit, tick aligned
                        state <= S_START;
                    end
                end
                S_START: begin
                    if (tick) begin
                        tx      <= shift[0];      // LSB first
                        shift   <= {1'b0, shift[DATA_BITS-1:1]};
                        bit_idx <= 8'd1;
                        state   <= S_DATA;
                    end
                end
                S_DATA: begin
                    if (tick) begin
                        tx      <= shift[0];      // bit 1 ... bit DATA_BITS-1
                        shift   <= {1'b0, shift[DATA_BITS-1:1]};
                        if (bit_idx == DATA_BITS - 1) begin
                            stop_cnt <= 8'd1;
                            state    <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 8'd1;
                        end
                    end
                end
                S_STOP: begin
                    if (tick) begin
                        tx <= 1'b1;               // stop bit
                        if (stop_cnt >= STOP_BITS) begin
                            state <= S_IDLE;
                        end else begin
                            stop_cnt <= stop_cnt + 8'd1;
                        end
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule

`default_nettype wire
