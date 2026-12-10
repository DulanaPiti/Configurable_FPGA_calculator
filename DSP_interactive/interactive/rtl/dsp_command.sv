// Stop-and-wait mailbox. Host must stage payload with unchanged toggle,
// wait >=1ms, then toggle bit 63 and hold packet until acknowledgement.
module dsp_command(
 input logic clk, rst,
 input logic [63:0] source_async,
 output wire [63:0] probe,
 output wire completed, fault, running
);
 (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *)
 logic [63:0] source_meta, source_sync;
 always_ff @(posedge clk) begin
  if(rst) begin source_meta<=0; source_sync<=0; end
  else begin source_meta<=source_async; source_sync<=source_meta; end
 end
 typedef enum logic [3:0] {BOOT,IDLE,SETTLE,CAPTURE,EXECUTE,WAIT_M,WAIT_D,WAIT_X,READ_X,FINISH} state_t;
 state_t state;
 logic [3:0] boot_count;
 logic ack, pending, ready, command_error, dz_flag, ov_flag, valid;
 logic [1:0] result_kind;
 logic [63:0] packet;
 wire [3:0] opcode=packet[43:40];
 wire [7:0] address=packet[39:32];
 wire [31:0] data=packet[31:0];
 logic [34:0] response;
 logic [127:0] a,b;
 logic [2:0] width_sel;
 logic signed_mode;
 logic [1:0] size_sel;
 logic ms,ds,xs,we,bank;
 logic [5:0] wa,ra;
 logic [15:0] wd;
 logic [48:0] loaded_a,loaded_b;
 wire mb,md,me,db,dd,de,dz,ov,xb,xd,xe;
 wire [255:0] product;
 wire [127:0] quotient,remainder;
 wire signed [34:0] cdata;
 int_multiplier #(.STEPS(1)) mul(clk,rst,ms,signed_mode,width_sel,a,b,mb,md,me,product);
 int_divider #(.STEPS(1)) div(clk,rst,ds,signed_mode,width_sel,a,b,db,dd,de,dz,ov,quotient,remainder);
 matrix_multiplier #(.E(16),.LANES(1)) mat(clk,rst,xs,size_sel,we,bank,wa,ra,wd,cdata,xb,xd,xe);
 assign running=ready && state!=IDLE;
 assign completed=valid;
 assign fault=command_error|dz_flag|ov_flag;
 // 63 ack,62 busy,61 protocol/core error,60 div0,59 overflow,58 valid,
 // 57 ready,56 reserved,55:40 protocol ID D5D1,39:35 reserved,34:0 data.
 assign probe={ack,running,command_error,dz_flag,ov_flag,valid,ready,1'b0,16'hD5D1,5'b0,response};
 always_ff @(posedge clk) begin
  if(rst) begin
   state<=BOOT;boot_count<=0;ack<=0;pending<=0;ready<=0;
   command_error<=0;dz_flag<=0;ov_flag<=0;valid<=0;result_kind<=0;
   packet<=0;response<=0;a<=0;b<=0;width_sel<=0;signed_mode<=1;size_sel<=0;
   ms<=0;ds<=0;xs<=0;we<=0;bank<=0;wa<=0;ra<=0;wd<=0;loaded_a<=0;loaded_b<=0;
  end else begin
   ms<=0;ds<=0;xs<=0;we<=0;
   case(state)
    BOOT: begin
     // Absorb a stale JTAG toggle after KEY0; never replay a pre-reset command.
     ack<=source_sync[63];
     if(boot_count==8) begin ready<=1;state<=IDLE;end
     else boot_count<=boot_count+1'b1;
    end
    IDLE: if(source_sync[63]!=ack) begin pending<=source_sync[63];state<=SETTLE;end
    SETTLE: state<=CAPTURE;
    CAPTURE: begin packet<=source_sync;state<=EXECUTE;end
    EXECUTE: begin
     command_error<=0;response<=0;state<=FINISH;
     case(opcode)
      0: response<=35'h1; // protocol version
      1: begin
       if(address<4) a[address*32 +:32]<=data;
       else if(address<8) b[(address-4)*32 +:32]<=data;
       else if(address==8) begin width_sel<=data[2:0];signed_mode<=data[3];size_sel<=data[5:4];end
       else command_error<=1;
      end
      2: begin valid<=0;dz_flag<=0;ov_flag<=0;ms<=1;state<=WAIT_M;end
      3: begin valid<=0;dz_flag<=0;ov_flag<=0;ds<=1;state<=WAIT_D;end
      4,5: begin
       if(address<49) begin
        we<=1;bank<=opcode==5;wa<=address[5:0];wd<=data[15:0];
        if(opcode==4) loaded_a[address]<=1;else loaded_b[address]<=1;
        if(result_kind==3) valid<=0;
       end else command_error<=1;
      end
      6: begin
       valid<=0;dz_flag<=0;ov_flag<=0;
       // All 49 entries of each bank must be loaded; host pads unused entries.
       if(size_sel==3 || !(&loaded_a) || !(&loaded_b)) command_error<=1;
       else begin xs<=1;state<=WAIT_X;end
      end
      7: begin
       if(!valid) command_error<=1;
       else if(address<8 && result_kind==1) response<={3'b0,product[address*32 +:32]};
       else if(address>=8 && address<12 && result_kind==2) response<={3'b0,quotient[(address-8)*32 +:32]};
       else if(address>=12 && address<16 && result_kind==2) response<={3'b0,remainder[(address-12)*32 +:32]};
       else if(address>=32 && address<81 && result_kind==3) begin
        ra<=address-32;state<=READ_X;
       end else command_error<=1;
      end
      8: begin
       a<=0;b<=0;width_sel<=0;signed_mode<=1;size_sel<=0;
       valid<=0;result_kind<=0;dz_flag<=0;ov_flag<=0;loaded_a<=0;loaded_b<=0;
      end
      default: command_error<=1;
     endcase
    end
    WAIT_M: if(md) begin command_error<=me;valid<=!me;result_kind<=1;state<=FINISH;end
    WAIT_D: if(dd) begin command_error<=de;dz_flag<=dz;ov_flag<=ov;valid<=!de;result_kind<=2;state<=FINISH;end
    WAIT_X: if(xd) begin command_error<=xe;valid<=!xe;result_kind<=3;state<=FINISH;end
    READ_X: begin response<=cdata;state<=FINISH;end
    FINISH: begin ack<=pending;state<=IDLE;end
    default: begin ready<=0;state<=BOOT;boot_count<=0;end
   endcase
  end
 end
endmodule
