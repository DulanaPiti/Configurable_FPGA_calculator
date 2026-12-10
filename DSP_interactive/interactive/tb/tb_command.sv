`timescale 1ns/1ps
module tb_command;
 reg clk=0;always #10 clk=~clk;
 reg rst=1;
 reg [63:0] source=0;
 wire [63:0] probe;
 wire completed,fault,running;
 dsp_command dut(clk,rst,source,probe,completed,fault,running);
 reg [63:0] payload,expected,mask,previous;
 integer f,rc,count=0,t;
 reg seq=0;
 task automatic transact(input [63:0] pay,input [63:0] exp,input [63:0] m);
  begin
   // Change payload before request, off clock edges, with varying phase.
   #7;source={seq,pay[62:0]};repeat(4)@(negedge clk);
   seq=~seq;#3;source[63]=seq;
   t=0;
   while((probe[63]!==seq || probe[62]!==0) && t<2000) begin
    @(negedge clk);t=t+1;
   end
   if(t>=2000)$fatal(1,"command timeout line %0d payload=%h",count,pay);
   if((probe&m)!==(exp&m))$fatal(1,"line %0d payload=%h got=%h expected=%h mask=%h",count,pay,probe,exp,m);
   // Leaving request asserted must not replay it. Response remains stable.
   previous=probe;
   repeat(12)@(negedge clk);
   if(probe!==previous)$fatal(1,"response changed without a new command");
   count=count+1;
  end
 endtask
 initial begin
  repeat(4)@(negedge clk);rst=0;
  repeat(15)@(negedge clk);
  f=$fopen("interactive/tb/command_vectors.txt","r");
  if(!f)$fatal(1,"Missing command vectors");
  while(!$feof(f)) begin
   rc=$fscanf(f,"%h %h %h\n",payload,expected,mask);
   if(rc==3) transact(payload,expected,mask);
  end
  $fclose(f);
  // Configure a long multiply, then reset during execution with toggle held.
  transact(64'h000001080000000c,0,64'h2000000000000000); // signed128
  #7;source={seq,63'h0000020000000000};repeat(4)@(negedge clk);
  seq=~seq;#3;source[63]=seq;
  repeat(15)@(negedge clk);rst=1;
  repeat(4)@(negedge clk);rst=0;
  repeat(200)@(negedge clk);
  if(probe[63]!==seq || running || completed || fault || !probe[57])
   $fatal(1,"reset recovery/stale command replay");
  transact(0,1,64'h20000007ffffffff);
  $display("PASS interactive: %0d transactions, stable responses, reset abort/no replay",count);
  $finish;
 end
 initial begin #100000000;$fatal(1,"global timeout");end
endmodule
