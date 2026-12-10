// Runtime widths: 0=8,1=16,2=32,3=64,4=128. Signed inputs use low N bits.
// STEPS is a compile-time architecture choice: 1,2,4,8 bits per clock.
module int_multiplier #(parameter integer STEPS=1)(
 input logic clk, rst, start, signed_mode,
 input logic [2:0] width_sel,
 input logic [127:0] a,b,
 output logic busy,done,error,
 output logic [255:0] product
);
 function automatic integer bits_for(input logic [2:0] s);
  case(s) 0:bits_for=8;1:bits_for=16;2:bits_for=32;3:bits_for=64;4:bits_for=128;default:bits_for=8;endcase
 endfunction
 logic [127:0] mask,aa,bb,amag,bmag;
 logic na,nb,neg;
 integer n,left,j;
 logic [255:0] acc,mcand,acc_next,mcand_next;
 logic [127:0] mplier,mplier_next;
 always_comb begin
  n=bits_for(width_sel); mask={128{1'b1}} >> (128-n);
  aa=a & mask; bb=b & mask;
  na=signed_mode && aa[n-1]; nb=signed_mode && bb[n-1];
  amag=na ? ((~aa+128'd1)&mask):aa;
  bmag=nb ? ((~bb+128'd1)&mask):bb;
  acc_next=acc; mcand_next=mcand; mplier_next=mplier;
  for(j=0;j<STEPS;j=j+1) begin
   if(j<left) begin
    if(mplier_next[0]) acc_next=acc_next+mcand_next;
    mcand_next=mcand_next<<1; mplier_next=mplier_next>>1;
   end
  end
 end
 always_ff @(posedge clk) begin
  if(rst) begin busy<=0;done<=0;error<=0;product<=0;acc<=0;mcand<=0;mplier<=0;left<=0;neg<=0;end
  else begin
   done<=0;
   if(start && !busy) begin
    error<=width_sel>4;
    if(width_sel>4) begin product<=0;done<=1;end
    else begin busy<=1;acc<=0;mcand<={128'd0,amag};mplier<=bmag;left<=n;neg<=na^nb;end
   end else if(busy) begin
    acc<=acc_next;mcand<=mcand_next;mplier<=mplier_next;
    if(left<=STEPS) begin
     product<=neg ? (~acc_next+256'd1):acc_next;busy<=0;done<=1;left<=0;
    end else left<=left-STEPS;
   end
  end
 end
endmodule
