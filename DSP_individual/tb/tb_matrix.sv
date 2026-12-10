`timescale 1ns/1ps
module tb_matrix;
 logic clk=0;always #5 clk=~clk;
 logic rst=1,start=0,we=0,bank=0;logic [1:0] sel=0;
 logic [5:0] wa=0,ra=0;logic [15:0] wd=0;
 wire signed [34:0] rd[0:1];wire [1:0] busy,done,error;
 logic [15:0] a[0:48],b[0:48];logic [34:0] expected[0:48];
 matrix_multiplier #(.LANES(7)) fast(clk,rst,start,sel,we,bank,wa,ra,wd,rd[0],busy[0],done[0],error[0]);
 matrix_multiplier #(.LANES(1)) compact(clk,rst,start,sel,we,bank,wa,ra,wd,rd[1],busy[1],done[1],error[1]);
 integer f,rc,n,i,t,count=0,j;logic [1:0] seen;
 initial begin
  repeat(3)@(negedge clk);rst=0;
  f=$fopen("tb/matrix_vectors.txt","r");if(!f)$fatal(1,"missing matrix vectors");
  while(!$feof(f)) begin
   rc=$fscanf(f,"%d\n",n);
   if(rc==1) begin
    for(i=0;i<49;i=i+1)rc=$fscanf(f,"%h",a[i]);
    for(i=0;i<49;i=i+1)rc=$fscanf(f,"%h",b[i]);
    for(i=0;i<49;i=i+1)rc=$fscanf(f,"%h",expected[i]);
    sel=(n==3)?0:((n==5)?1:2);
    we=1;bank=0;
    for(i=0;i<49;i=i+1) begin wa=6'(i);wd=a[i];@(negedge clk);end
    bank=1;
    for(i=0;i<49;i=i+1) begin wa=6'(i);wd=b[i];@(negedge clk);end
    we=0;start=1;@(negedge clk);start=0;seen=0;
    for(t=1;t<=n*n*(n+2);t=t+1) begin
     @(posedge clk);#1;
     if(done[0]!==(t==n*(n+2)) || done[1]!==(t==n*n*(n+2)))$fatal(1,"matrix latency t=%0d n=%0d",t,n);
     seen=seen|done;
     @(negedge clk);
     if(t==2) begin we=1;start=1;wa=0;wd=16'hffff;end
     if(t==3) begin we=0;start=0;end
    end
    if(error||busy||seen!==2'b11)$fatal(1,"matrix status");
    for(i=0;i<49;i=i+1) if(i/7<n&&i%7<n) begin
     ra=6'(i);#1;
     for(j=0;j<2;j=j+1)if(rd[j]!==expected[i])$fatal(1,"matrix case=%0d variant=%0d addr=%0d got=%h expected=%h",count,j,i,rd[j],expected[i]);
    end
    @(negedge clk);count=count+1;
   end
  end
  sel=3;start=1;@(posedge clk);#1;if(done!==2'b11||error!==2'b11||busy)$fatal(1,"invalid size");
  @(negedge clk);start=0;
  $display("PASS matrix: %0d cases x 2 architectures, all valid elements, latency, invalid size",count);$finish;
 end
 initial begin #1000000;$fatal(1,"timeout");end
endmodule
