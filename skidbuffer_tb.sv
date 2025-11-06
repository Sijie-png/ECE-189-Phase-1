`timescale 1ns/1ns

module tb_skid_buffer_struct #(
        parameter type T = logic [7:0]
)();

  // Clock and reset
  logic clk;
  logic reset;

  // DUT I/O
  logic        valid_in, ready_in;
  logic        valid_out, ready_out;
  logic [7:0]  data_in, data_out;
//  logic testwritedata;
//  logic testreaddata;
//  T testmem[2];

  // Instantiate DUT
  skid_buffer_struct #(.T(logic [7:0])) dut (
    .clk(clk),
    .reset(reset),
    .valid_in(valid_in),
    .ready_in(ready_in),
    .data_in(data_in),
    .valid_out(valid_out),
    .ready_out(ready_out),
    .data_out(data_out)
//    .testwritedata(testwritedata),
//    .testreaddata(testreaddata),
//    .testmem(testmem)
  );

  // Clock generation (100 MHz)
  always #5 clk = ~clk;

  // Test sequence
  initial begin
    // Initialize
    clk = 0;
    reset = 1;
    valid_in = 0;
    ready_out = 0;
    data_in = 8'h00;
    #20;
    reset = 0;
    #10;

    // Case 1: Normal transfer (no backpressure)
    $display("[%0t] Case 1: Normal transfer", $time);
    data_in = 8'hA1;
    valid_in = 1;
    ready_out = 1;
    #10;
    valid_in = 0;
    #10;

    // Case 2: Backpressure (ready_out low)
    $display("[%0t] Case 2: Backpressure", $time);
    data_in = 8'hB2;
    valid_in = 1;
    ready_out = 0; // downstream not ready
    #10;
    valid_in = 0;
    #10;
    ready_out = 1; // downstream ready again
    #20;

    // Case 3: Multiple transfers
    $display("[%0t] Case 3: Multiple transfers", $time);
    ready_out = 1;
    for (int i = 0; i < 4; i++) begin
      data_in = 8'hC0 + i;
      valid_in = 1;
      #10;
    end
    valid_in = 0;
    #20;

    $display("[%0t] Test complete", $time);
    $stop;
  end

  // Simple monitor
  always @(posedge clk)
    $display("[%0t] v_in=%0b r_in=%0b d_in=%02h | v_out=%0b r_out=%0b d_out=%02h",
             $time, valid_in, ready_in, data_in, valid_out, ready_out, data_out);

endmodule
