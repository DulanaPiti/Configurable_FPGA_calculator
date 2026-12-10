// Hand-written unsigned partial products and balanced binary adder tree.
// W must be a positive power of two. No multiplication operator / vendor IP.
module mul_tree #(parameter integer W=16)(
 input wire [W-1:0] a,b, output wire [2*W-1:0] p
);
 wire [2*W-1:0] tree [1:2*W-1];
 genvar i;
 generate
  for(i=0;i<W;i=i+1) begin: leaves
   assign tree[W+i]=({{W{1'b0}},(a & {W{b[i]}})})<<i;
  end
  for(i=1;i<W;i=i+1) begin: nodes
   assign tree[i]=tree[2*i]+tree[2*i+1];
  end
 endgenerate
 assign p=tree[1];
endmodule
