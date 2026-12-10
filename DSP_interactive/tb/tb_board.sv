`timescale 1ns/1ps
module tb_board;
 logic clk=0;always #5 clk=~clk;
 logic reset_n=0;wire passed,failed,running,heartbeat;
 board_selftest dut(clk,reset_n,passed,failed,running,heartbeat);
 integer cycles;
 initial begin
  repeat(4)@(negedge clk);reset_n=1;cycles=0;
  while(cycles<2000 && !passed && !failed) begin @(negedge clk);cycles=cycles+1;end
  if(failed)$fatal(1,"BIST failed");
  else if(!passed)$fatal(1,"BIST timeout");
  else $display("PASS board BIST after %0d clocks",cycles);
  $finish;
 end
endmodule
