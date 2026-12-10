module board_interactive(
 input wire clk,reset_n,
 output wire passed,failed,running,heartbeat
);
 (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *)
 reg [1:0] reset_pipe=2'b11;
 always @(posedge clk or negedge reset_n)
  if(!reset_n) reset_pipe<=2'b11;else reset_pipe<={reset_pipe[0],1'b0};
 wire rst=reset_pipe[1];
 reg [25:0] tick;
 always @(posedge clk) if(rst) tick<=0;else tick<=tick+1'b1;
 assign heartbeat=tick[25];
 wire [63:0] command,response;
 altsource_probe #(
  .sld_auto_instance_index("YES"),.sld_instance_index(0),
  .instance_id("DSD1"),.source_width(64),.probe_width(64),
  .source_initial_value("0"),.enable_metastability("NO")
 ) jtag_mailbox(.source(command),.probe(response),.source_clk(clk),.source_ena(1'b1));
 dsp_command controller(clk,rst,command,response,passed,failed,running);
endmodule
