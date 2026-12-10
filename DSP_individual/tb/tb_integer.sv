`timescale 1ns/1ps
module tb_integer;
 logic clk=0;always #5 clk=~clk;
 logic rst=1,start=0,sm=0;
 logic [2:0] sel=0;
 logic [127:0] a=0,b=0,eq,er;
 logic [255:0] ep;
 logic edz,eov;
 wire [3:0] mb,md,me,db,dd,de,dz,ov;
 wire [255:0] p[0:3];wire [127:0] q[0:3],r[0:3];
 genvar g;
 generate for(g=0;g<4;g=g+1) begin: variants
  int_multiplier #(.STEPS(1<<g)) m(clk,rst,start,sm,sel,a,b,mb[g],md[g],me[g],p[g]);
  int_divider #(.STEPS(1<<g)) d(clk,rst,start,sm,sel,a,b,db[g],dd[g],de[g],dz[g],ov[g],q[g],r[g]);
 end endgenerate
 integer f,rc,count=0,t,i,n;logic [3:0] ms,ds;
 initial begin
  repeat(3) @(negedge clk);rst=0;
  f=$fopen("tb/integer_vectors.txt","r");if(!f)$fatal(1,"Missing vectors");
  while(!$feof(f)) begin
   rc=$fscanf(f,"%h %h %h %h %h %h %h %h %h\n",sel,sm,a,b,ep,eq,er,edz,eov);
   if(rc==9) begin
    n=8<<sel;ms=0;ds=0;start=1;
    @(posedge clk);#1;
    for(i=0;i<4;i=i+1) if(dd[i]) begin
     if(!edz||q[i]!==eq||r[i]!==er||!dz[i]||de[i])$fatal(1,"zero-divide response");ds[i]=1;
    end
    @(negedge clk);start=0;
    for(t=1;t<=n+1;t=t+1) begin
     @(posedge clk);#1;
     for(i=0;i<4;i=i+1) begin
      if(md[i]) begin
       if(ms[i]||t!=((n+(1<<i)-1)>>i)||p[i]!==ep||me[i])$fatal(1,"mul case=%0d variant=%0d t=%0d",count,i,t);
       ms[i]=1;
      end
      if(dd[i]) begin
       if(ds[i]||t!=(((n+(1<<i)-1)>>i)+1)||q[i]!==eq||r[i]!==er||dz[i]!==edz||ov[i]!==eov||de[i])
        $fatal(1,"div case=%0d variant=%0d t=%0d got q=%h r=%h expected q=%h r=%h",count,i,t,q[i],r[i],eq,er);
       ds[i]=1;
      end
     end
     @(negedge clk);
    end
    if(ms!==4'hf||ds!==4'hf)$fatal(1,"timeout");count=count+1;
   end
  end
  $fclose(f);
  for(i=5;i<8;i=i+1) begin
   sel=3'(i);start=1;@(posedge clk);#1;
   if(md!==4'hf||dd!==4'hf||me!==4'hf||de!==4'hf||mb||db)$fatal(1,"invalid config");
   @(negedge clk);start=0;@(negedge clk);
  end
  // Operand/config capture and ignored requests while busy.
  sel=4;sm=0;a=123;b=7;start=1;@(negedge clk);start=0;ms=0;ds=0;
  for(t=1;t<=129;t=t+1) begin
   @(posedge clk);#1;
   for(i=0;i<4;i=i+1) begin
    if(md[i])begin if(p[i]!==256'd861)$fatal(1,"mul capture");ms[i]=1;end
    if(dd[i])begin if(q[i]!==128'd17||r[i]!==128'd4)$fatal(1,"div capture");ds[i]=1;end
   end
   @(negedge clk);
   if(t==2)begin a='1;b=0;sel=0;sm=1;start=1;end
   if(t==3)start=0;
  end
  if(ms!==4'hf||ds!==4'hf)$fatal(1,"capture timeout");
  // Reset cancels a long operation and clears status.
  sel=4;sm=0;a=123;b=7;start=1;@(negedge clk);start=0;repeat(3)@(negedge clk);rst=1;
  @(negedge clk);if(mb||db||md||dd)$fatal(1,"reset abort");rst=0;
  $display("PASS integer: %0d cases x 4 architectures + invalid/reset",count);$finish;
 end
 initial begin #10000000;$fatal(1,"global timeout");end
endmodule
