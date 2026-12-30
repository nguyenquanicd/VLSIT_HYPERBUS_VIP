// SPDX-License-Identifier: Apache-2.0


task automatic transfer_block(
  input int unsigned ca_hi, ca_lo, latency, variable_latency,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  bit [47:0] cmd;
  bit extra;
  int cycles;
  logic old_rwds;
  cmd={ca_hi[15:0],ca_lo};
  if(ca_hi>65535 || !words.size() || latency<3 || (masks.size() && masks.size()!=words.size())) begin status=1; return; end
  cs_n=0; dq_oe=1; rwds_oe=0; tick();
  for(int i=5;i>=0;i--) begin
    dq_out=cmd[i*8+:8]; tick(); ck=!ck; tick();
    if(i==4) extra=rwds_in===1;
  end
  cycles=(cmd[46] && !cmd[47])?0:latency*((variable_latency && !extra)?1:2)-3;
  dq_oe=0;
  repeat(cycles*2) begin tick(); ck=!ck; tick(); end
  if(!cmd[47]) begin
    dq_oe=1; rwds_oe=!cmd[46];
    foreach(words[i]) for(int j=1;j>=0;j--) begin
      dq_out=words[i][8*j+:8]; rwds_out=masks.size()?masks[i][j]:0;
      tick(); ck=!ck; tick();
    end
  end else begin
    old_rwds=rwds_in;
    foreach(words[i]) begin
      words[i]=0;
      for(int j=1;j>=0;j--) begin
        do begin tick(); ck=!ck; tick(); end while($isunknown(rwds_in) || rwds_in===old_rwds);
        old_rwds=rwds_in; words[i][8*j+:8]=dq_in;
      end
    end
    if(ck) begin tick(); ck=0; tick(); end
  end
  cs_n=1; dq_oe=0; rwds_oe=0; tick();
  end
endtask


function automatic bit [47:0] make_ca(input bit rd,reg_space,linear,input bit [31:0] word_address);
  return {rd,reg_space,linear,word_address[31:3],13'b0,word_address[2:0]};
endfunction
// Select the center of the longest contiguous passing delay range.
function automatic int center_tap(input bit passing[]);
  int longest,run,selected;
  longest=0; run=0; selected=-1;
  foreach(passing[i]) begin
    run=passing[i]?run+1:0;
    if(run>longest) begin longest=run; selected=i-run/2; end
  end
  return selected;
endfunction
