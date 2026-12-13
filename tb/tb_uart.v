// tb_uart.v - self-checking testbench for the UART core
// Loopback test: tx is wired to rx, every byte sent is checked against what
// the receiver returns. Also injects a framing error and checks the flag.
`timescale 1ns/1ps
`default_nettype none

module tb_uart;
    localparam integer CLK_FREQ     = 50_000_000;
    localparam integer BAUD         = 115_200;
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD;   // 434

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #10 clk = ~clk;                               // 50 MHz

    reg  [7:0] tx_data  = 8'h00;
    reg        tx_valid = 1'b0;
    reg        force_low = 1'b0;

    wire       tx_ready, tx_line;
    wire [7:0] rx_data;
    wire       rx_valid, rx_frame_err;

    wire rx_line = force_low ? 1'b0 : tx_line;           // loopback

    uart_top #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD      (BAUD),
        .DATA_BITS (8),
        .STOP_BITS (1)
    ) dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .tx_data      (tx_data),
        .tx_valid     (tx_valid),
        .tx_ready     (tx_ready),
        .tx           (tx_line),
        .rx           (rx_line),
        .rx_data      (rx_data),
        .rx_valid     (rx_valid),
        .rx_frame_err (rx_frame_err)
    );

    integer errors = 0;
    integer checks = 0;
    reg     fe_seen = 1'b0;

    always @(posedge clk) if (rx_frame_err) fe_seen <= 1'b1;

    task send_byte(input [7:0] b);
        begin
            @(posedge clk);
            while (!tx_ready) @(posedge clk);
            tx_data  <= b;
            tx_valid <= 1'b1;
            @(posedge clk);
            tx_valid <= 1'b0;
        end
    endtask

    task recv_byte(output [7:0] b);
        begin
            @(posedge clk);
            while (!rx_valid) @(posedge clk);
            b = rx_data;
        end
    endtask

    task check_byte(input [7:0] sent, input [7:0] got);
        begin
            checks = checks + 1;
            if (got !== sent) begin
                errors = errors + 1;
                $display("FAIL: sent 0x%02h, received 0x%02h at %0t", sent, got, $time);
            end else begin
                $display("ok  : sent 0x%02h, received 0x%02h", sent, got);
            end
        end
    endtask

    reg [7:0] sent_byte;
    reg [7:0] got_byte;
    reg [7:0] pair [0:1];
    integer   i;

    initial begin
        $dumpfile("tb_uart.vcd");
        $dumpvars(0, tb_uart);

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        // 1. single bytes, one at a time
        for (i = 0; i < 7; i = i + 1) begin
            case (i)
                0: sent_byte = 8'h55;
                1: sent_byte = 8'hA3;
                2: sent_byte = 8'h00;
                3: sent_byte = 8'hFF;
                4: sent_byte = 8'h01;
                5: sent_byte = 8'h80;
                default: sent_byte = 8'h7E;
            endcase
            send_byte(sent_byte);
            recv_byte(got_byte);
            check_byte(sent_byte, got_byte);
            checks = checks + 1;
            if (rx_frame_err) begin
                errors = errors + 1;
                $display("FAIL: unexpected frame error on 0x%02h", sent_byte);
            end
        end

        // 2. two bytes back to back
        pair[0] = 8'hDE;
        pair[1] = 8'hAD;
        send_byte(pair[0]);
        send_byte(pair[1]);
        for (i = 0; i < 2; i = i + 1) begin
            recv_byte(got_byte);
            check_byte(pair[i], got_byte);
        end

        // 3. framing error: hold the line low for a whole frame plus stop bit
        force_low = 1'b1;
        repeat (CLKS_PER_BIT * 11) @(posedge clk);
        force_low = 1'b0;
        checks = checks + 1;
        wait (fe_seen === 1'b1);
        $display("ok  : framing error flagged as expected at %0t", $time);

        repeat (CLKS_PER_BIT * 2) @(posedge clk);

        $display("---------------------------------------------");
        $display("checks run : %0d", checks);
        $display("errors     : %0d", errors);
        if (errors == 0) begin
            $display("RESULT: PASS - all checks passed");
        end else begin
            $display("RESULT: FAIL - %0d error(s)", errors);
        end
        $display("---------------------------------------------");
        $finish;
    end

    // watchdog so a hang is reported instead of running forever
    initial begin
        #5_000_000;
        $display("RESULT: FAIL - timeout, simulation did not finish");
        $finish;
    end
endmodule

`default_nettype wire
