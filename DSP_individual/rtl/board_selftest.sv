// Physical-board demonstration: checks every integer width and matrix size.
// Pin locations, clock frequency, I/O voltage and LED polarity are board-specific.
module board_selftest(
 input logic clk,reset_n,
 output logic passed,failed,running,heartbeat
);
 (* async_reg="true" *) logic [1:0] reset_pipe;
 always_ff @(posedge clk or negedge reset_n)
  if(!reset_n) reset_pipe<=2'b11; else reset_pipe<={reset_pipe[0],1'b0};
 wire rst=reset_pipe[1];
 logic [25:0] tick;
 always_ff @(posedge clk) if(rst) tick<=0;else tick<=tick+1'b1;
 assign heartbeat=tick[25];
 typedef enum logic [3:0] {MSTART,MWAIT,DSTART,DWAIT,LOADA,LOADB,XSTART,XWAIT,CHECK,PASS,FAIL} state_t;
 state_t state;
 logic [2:0] width_sel;
 logic [1:0] size_sel;
 logic [5:0] addr;
 logic [255:0] product;
 logic [127:0] quotient,remainder;
 logic md,dd,xd,me,de,xe,dz,ov,mb,db,xb;
 logic signed [34:0] cdata;
 logic [15:0] data;
 integer r,c,n,h;
 always_comb begin
  r=0;c=addr;
  for(h=0;h<6;h=h+1) if(c>=7) begin r=r+1;c=c-7;end
  case(size_sel) 0:n=3;1:n=5;default:n=7;endcase
  data=(state==LOADA)?(16'(addr)-16'd24):((r==c)?16'd1:16'd0);
 end
 int_multiplier mul(.clk(clk),.rst(rst),.start(state==MSTART),.signed_mode(1'b1),
  .width_sel(width_sel),.a(-128'd13),.b(128'd7),.busy(mb),.done(md),.error(me),.product(product));
 int_divider div(.clk(clk),.rst(rst),.start(state==DSTART),.signed_mode(1'b1),
  .width_sel(width_sel),.a(-128'd100),.b(128'd7),.busy(db),.done(dd),.error(de),
  .divide_by_zero(dz),.overflow(ov),.quotient(quotient),.remainder(remainder));
 matrix_multiplier #(.LANES(1)) mat(.clk(clk),.rst(rst),.start(state==XSTART),.size_sel(size_sel),
  .wr_en(state==LOADA||state==LOADB),.wr_bank(state==LOADB),.wr_addr(addr),.wr_data(data),
  .rd_addr(addr),.rd_data(cdata),.busy(xb),.done(xd),.error(xe));
 assign passed=state==PASS;assign failed=state==FAIL;
 assign running=!(passed||failed);
 always_ff @(posedge clk) begin
  if(rst) begin state<=MSTART;width_sel<=0;size_sel<=0;addr<=0;end
  else case(state)
   MSTART:state<=MWAIT;
   MWAIT:if(md) begin if(me||product!=(-256'd91)) state<=FAIL;else state<=DSTART;end
   DSTART:state<=DWAIT;
   DWAIT:if(dd) begin
    if(de||dz||ov||quotient!=(-128'd14)||remainder!=(-128'd2)) state<=FAIL;
    else if(width_sel==4) begin addr<=0;state<=LOADA;end
    else begin width_sel<=width_sel+1'b1;state<=MSTART;end
   end
   LOADA:if(addr==48) begin addr<=0;state<=LOADB;end else addr<=addr+1'b1;
   LOADB:if(addr==48) begin addr<=0;state<=XSTART;end else addr<=addr+1'b1;
   XSTART:state<=XWAIT;
   XWAIT:if(xd) begin if(xe) state<=FAIL;else begin addr<=0;state<=CHECK;end end
   CHECK:begin
    if(r<n&&c<n&&cdata!=($signed({1'b0,addr})-35'sd24)) state<=FAIL;
    else if(addr==48) begin
     if(size_sel==2) state<=PASS;
     else begin size_sel<=size_sel+1'b1;state<=XSTART;end
    end else addr<=addr+1'b1;
   end
   PASS:state<=PASS;
   default:state<=FAIL;
  endcase
 end
endmodule
