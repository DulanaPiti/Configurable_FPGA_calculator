// LANES parallel multipliers; output rows processed in column groups.
// E must be a positive power of two. Signed two's-complement elements.
// Storage uses fixed stride 7: address = row*7 + col, even for N=3/5.
module matrix_multiplier #(parameter integer E=16, parameter integer LANES=7)(
 input logic clk,rst,start,
 input logic [1:0] size_sel, // 0=3,1=5,2=7;3 invalid
 input logic wr_en,wr_bank, // 0=A,1=B; accepted only while idle
 input logic [5:0] wr_addr,rd_addr,
 input logic [E-1:0] wr_data,
 output logic signed [2*E+2:0] rd_data,
 output logic busy,done,error
);
 localparam integer CW=2*E+3;
 logic [E-1:0] mem_a[0:48],mem_b[0:48];
 logic signed [CW-1:0] mem_c[0:48],acc[0:LANES-1];
 logic signed [2*E-1:0] preg[0:LANES-1];
 wire [2*E-1:0] pmag[0:LANES-1],psigned[0:LANES-1];
 wire [E-1:0] av,bv[0:LANES-1],am,bm[0:LANES-1];
 logic [E-1:0] am_reg,bm_reg[0:LANES-1];
 logic sign_reg[0:LANES-1];
 integer pipe_lane;
 integer n,row,k,c,col_base;
 // k==n and k==n+1 drain the pipeline. Guard memory addresses.
 assign av=(busy && k<n)?mem_a[row*7+k]:{E{1'b0}};
 assign am=av[E-1]?(~av+1'b1):av;
 genvar g;
 generate for(g=0;g<LANES;g=g+1) begin: lanes
  assign bv[g]=(busy && k<n && (col_base+g)<n)?mem_b[k*7+col_base+g]:{E{1'b0}};
  assign bm[g]=bv[g][E-1]?(~bv[g]+1'b1):bv[g];
  mul_tree #(.W(E)) mult(.a(am_reg),.b(bm_reg[g]),.p(pmag[g]));
  assign psigned[g]=sign_reg[g]?(~pmag[g]+1'b1):pmag[g];
 end endgenerate
 // Register selected magnitudes and their corresponding signs.
 always_ff @(posedge clk) begin
  if(rst) begin
   am_reg <= '0;
   for(pipe_lane=0;pipe_lane<LANES;pipe_lane=pipe_lane+1) begin
    bm_reg[pipe_lane] <= '0;
    sign_reg[pipe_lane] <= 1'b0;
   end
  end else if(busy) begin
   am_reg <= am;
   for(pipe_lane=0;pipe_lane<LANES;pipe_lane=pipe_lane+1) begin
    bm_reg[pipe_lane] <= bm[pipe_lane];
    sign_reg[pipe_lane] <= av[E-1] ^ bv[pipe_lane][E-1];
   end
  end
 end

 always_comb begin
  rd_data='0;
  if(rd_addr<49) rd_data=mem_c[rd_addr];
 end
 always_ff @(posedge clk) begin
  if(rst) begin
   busy<=0;done<=0;error<=0;n<=3;row<=0;k<=0;col_base<=0;
   for(c=0;c<LANES;c=c+1) begin acc[c]<=0;preg[c]<=0;end
  end else begin
   done<=0;
   if(wr_en&&!busy&&wr_addr<49) begin
    if(wr_bank) mem_b[wr_addr]<=wr_data;else mem_a[wr_addr]<=wr_data;
   end
   if(start&&!busy) begin
    error<=size_sel==3;
    if(size_sel==3) done<=1;
    else begin
     case(size_sel) 0:n<=3;1:n<=5;default:n<=7;endcase
     row<=0;k<=0;col_base<=0;busy<=1;
     for(c=0;c<LANES;c=c+1) acc[c]<=0;
    end
   end else if(busy) begin
    if(k<n+1) begin
     for(c=0;c<LANES;c=c+1) begin
      preg[c]<=psigned[c];
      if(k>1) acc[c]<=acc[c]+{{3{preg[c][2*E-1]}},preg[c]};
     end
     k<=k+1;
    end else begin
     for(c=0;c<LANES;c=c+1) begin
      if(col_base+c<n) mem_c[row*7+col_base+c]<=acc[c]+{{3{preg[c][2*E-1]}},preg[c]};
      acc[c]<=0;
     end
     k<=0;
     if(col_base+LANES<n) col_base<=col_base+LANES;
     else begin
      col_base<=0;
      if(row==n-1) begin busy<=0;done<=1;end else row<=row+1;
     end
    end
   end
  end
 end
endmodule
