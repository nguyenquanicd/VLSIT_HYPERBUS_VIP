// SPDX-License-Identifier: Apache-2.0


realtime sample_delay_ns=0.0;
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
        old_rwds=rwds_in; if(sample_delay_ns>0) #(sample_delay_ns); words[i][8*j+:8]=dq_in;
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


task automatic train_read(input bit[31:0] address,input logic[15:0] known[$],
    input int unsigned latency,taps,attempts,timeout_cycles,input realtime step_ns,
    output int selected);
  logic [31:0] data[$],masks[$],responses[$];
  bit passing[],finished;
  bit [47:0] ca;
  int unsigned status;
  realtime saved;
  saved=sample_delay_ns; selected=-1;
  if(!taps || !attempts || !known.size() || step_ns<=0 || !timeout_cycles) return;
  passing=new[taps]; ca=make_ca(1,0,1,address);
  for(int j=0;j<taps;j++) begin
    sample_delay_ns=j*step_ns; passing[j]=1;
    repeat(attempts) begin
      data.delete(); repeat(known.size()) data.push_back(0);
      finished=0;
      fork
        begin
          transfer_block(ca[47:32],ca[31:0],latency,1,data,masks,responses,status);
          finished=1;
        end
        repeat(timeout_cycles) tick();
      join_any
      disable fork;
      if(!finished || status) begin passing[j]=0; idle(); end
      else foreach(known[i]) if(data[i][15:0]!==known[i]) passing[j]=0;
      repeat(2) tick();
    end
  end
  selected=center_tap(passing);
  sample_delay_ns=selected<0?saved:selected*step_ns;
endtask


// Use only on an exclusively reserved writable memory interval.
task automatic scratch_access(input bit rd,input bit [31:0] addr,
    input int unsigned latency,budget,inout logic [31:0] values[$],output bit ok);
  logic [31:0] masks[$],responses[$];
  bit [47:0] ca;
  int unsigned status;
  ca=make_ca(rd,0,1,addr); ok=0;
  fork begin
    fork
      begin
        transfer_block(ca[47:32],ca[31:0],latency,1,values,masks,responses,status);
        ok=status==0;
      end
      repeat(budget) tick();
    join_any
    disable fork;
  end join
  idle(); repeat(2) tick();
endtask
task automatic auto_train(input bit[31:0] scratch,input int unsigned latency,taps,budget,
    output int selected,output bit restored);
  logic [31:0] backup[$],words[$];
  logic [15:0] pattern[$];
  bit ok;
  realtime t,step_ns;
  selected=-1; restored=0;
  if(taps<2 || !budget || latency<3) return;
  tick(); t=$realtime; tick(); step_ns=2*($realtime-t)/taps;
  pattern='{16'haa55,16'h55aa,16'h00ff,16'hff00};
  foreach(pattern[i]) begin backup.push_back(0); words.push_back(pattern[i]); end
  scratch_access(1,scratch,latency,budget,backup,ok);
  if(!ok) return;
  foreach(backup[i]) if($isunknown(backup[i][15:0])) return;
  scratch_access(0,scratch,latency,budget,words,ok);
  if(ok) begin
    fork begin train_read(scratch,pattern,latency,taps,2,budget,step_ns,selected); end join
  end
  scratch_access(0,scratch,latency,budget,backup,restored);
endtask


// Intersect passing windows at independent read-only addresses.
task automatic train_rom(input bit[31:0] addresses[$],input logic[15:0] expected[$],
    input int unsigned latency,taps,budget,output int selected);
  bit passing[],ok;
  realtime original,step_ns,t;
  logic [31:0] values[$];
  selected=-1;
  if(taps<2 || !addresses.size() || addresses.size()!=expected.size() ||
     latency<3 || !budget) return;
  foreach(expected[i]) if($isunknown(expected[i])) return;
  original=sample_delay_ns;
  tick(); t=$realtime; tick(); step_ns=2*($realtime-t)/taps;
  passing=new[taps];
  for(int j=0;j<taps;j++) begin
    sample_delay_ns=j*step_ns; passing[j]=1;
    foreach(addresses[i]) begin
      values.delete(); values.push_back(0);
      scratch_access(1,addresses[i],latency,budget,values,ok);
      if(!ok || values[0][15:0]!==expected[i]) begin passing[j]=0; break; end
    end
  end
  selected=center_tap(passing);
  sample_delay_ns=selected<0?original:selected*step_ns;
endtask
