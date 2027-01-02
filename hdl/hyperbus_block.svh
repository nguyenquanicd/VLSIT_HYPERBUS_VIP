// SPDX-License-Identifier: Apache-2.0


realtime sample_delay_ns=0.0;
realtime lane_delay_ns[8];
bit use_lane_delays;
int unsigned read_stall_budget_ck=0;
int unsigned clock_stop_after_words=0,clock_stop_ticks=0;

function automatic bit configure_hyperflash_dcars(input bit enable,input realtime phase_ns=0.0);
  if(rst_n!==1 || cs_n!==1 || ck!==0 || phase_ns<0.0) return 0;
  hyperflash_dcars_enabled=enable;
  hyperflash_psc_phase_ns=phase_ns;
  return 1;
endfunction

function automatic bit configure_active_clock_stop(input int unsigned after_words,hold_ticks);
  if(cs_n!==1 || $isunknown({after_words,hold_ticks}) || ((after_words==0)!=(hold_ticks==0))) return 0;
  clock_stop_after_words=after_words;
  clock_stop_ticks=hold_ticks;
  return 1;
endfunction

function automatic longint unsigned worst_initial_and_stall_ck(input bit rd,input int unsigned latency);
  return 2*64'(latency)+(rd?read_stall_budget_ck:0);
endfunction
task automatic transfer_block(
  input int unsigned ca_hi, ca_lo, latency, variable_latency,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  realtime delays[8];
  foreach(delays[k]) delays[k]=use_lane_delays?lane_delay_ns[k]:sample_delay_ns;
  transfer_at(ca_hi,ca_lo,latency,variable_latency,words,masks,responses,status,delays);
endtask

task automatic transfer_at(
  input int unsigned ca_hi, ca_lo, latency, variable_latency,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status,input realtime delays[8]
);
  int unsigned used,initial_ck;
  transfer_segment(ca_hi,ca_lo,latency,variable_latency,words,masks,responses,
                   status,delays,0,0,used,initial_ck);
endtask

task automatic transfer_segment(
  input int unsigned ca_hi, ca_lo, latency, variable_latency,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status,input realtime delays[8],
  input bit adapt,input int unsigned max_ck,output int unsigned used,initial_ck,
  input bit flash_command=0,input int unsigned min_stall_ck=0
);
  status=0; responses.delete(); used=0; initial_ck=0;
  begin : execute_block
  bit [47:0] cmd;
  bit extra;
  logic latency_sample;
  int cycles;
  int received;
  int unsigned stall_ck,stop_after,stop_ticks;
  realtime reference_edge,reference_period;
  cmd={ca_hi[15:0],ca_lo};
  stall_ck=(cmd[47] && !cmd[46])?read_stall_budget_ck:0;
  if(cmd[47] && !cmd[46] && min_stall_ck>stall_ck) stall_ck=min_stall_ck;
  stop_after=(cmd[46] || flash_command)?0:clock_stop_after_words;
  stop_ticks=clock_stop_ticks;
  foreach(delays[k]) if(delays[k]<0) begin status=1; return; end
  if(ca_hi>65535 || !words.size() || latency<3 || (masks.size() && masks.size()!=words.size())) begin status=1; return; end
  if(hyperflash_dcars_enabled && cmd[47] && !cmd[46]) begin
    tick(); reference_edge=$realtime;
    tick(); reference_period=$realtime-reference_edge;
    hyperflash_psc_active_phase_ns=hyperflash_psc_phase_ns>0.0 ?
                                  hyperflash_psc_phase_ns : reference_period;
    if(rst_n!==1 || hyperflash_psc_active_phase_ns<=0.0 ||
       hyperflash_psc_active_phase_ns>=2.0*reference_period) begin status=1; return; end
    hyperflash_psc_selected=1;
  end
  cs_n=0; dq_oe=1; rwds_oe=0; tick();
  for(int i=5;i>=0;i--) begin
    dq_out=cmd[i*8+:8]; tick(); ck=!ck; tick();
    if(i==4) latency_sample=rwds_in;
  end
  if(adapt && variable_latency && $isunknown(latency_sample)) begin
    cs_n=1; dq_oe=0; rwds_oe=0; hyperflash_psc_selected=0; tick(); status=4; return;
  end
  extra=latency_sample===1;
  cycles=(!cmd[47] && (cmd[46] || flash_command))?0:latency*((variable_latency && !extra)?1:2)-3;
  initial_ck=cycles+3;
  used=words.size();
  if(max_ck && (adapt || stall_ck)) begin
    if(max_ck<=64'(initial_ck)+stall_ck) begin
      cs_n=1; dq_oe=0; rwds_oe=0; hyperflash_psc_selected=0; tick(); used=0; status=1; return;
    end
    if(used>max_ck-initial_ck-stall_ck) used=max_ck-initial_ck-stall_ck;
  end
  dq_oe=0;
  repeat(cycles*2) begin tick(); ck=!ck; tick(); end
  if(!cmd[47]) begin
    dq_oe=1; rwds_oe=!(cmd[46] || flash_command);
    for(int i=0;i<used;i++) begin
      if(stop_after && i==stop_after) repeat(stop_ticks) tick();
      for(int j=1;j>=0;j--) begin
        dq_out=words[i][8*j+:8]; rwds_out=masks.size()?masks[i][j]:0;
        tick(); ck=!ck; tick();
      end
    end
  end else begin
    // Keep CK running during RWDS pauses, bounded by the segment budget.
    // Stop on a full CK cycle once the last falling data strobe is seen.
    received=0;
    fork begin
      bit finished,last_strobe,stop_done;
      int unsigned strobed_words=0;
      fork
        begin
          repeat(64'(used)+stall_ck) begin
            if(stall_ck && last_strobe) break;
            tick();
            if(stall_ck && last_strobe) break;
            if(!stop_done && stop_after && stop_after<used && strobed_words==stop_after) begin
              stop_done=1;
              repeat(stop_ticks) tick();
            end
            ck=!ck; tick();
            tick(); ck=!ck; tick();
          end
          // Keep CS active until the final sample, with bounded strobe loss.
          repeat(4) begin
            if(finished) break;
            tick();
          end
        end
        begin
          for(int i=0;i<used;i++) begin
            words[i]=0;
            for(int j=1;j>=0;j--) begin
              logic [7:0] octet;
              do @(rwds_in); while(rwds_in!==j[0]);
              if(j==0) begin
                strobed_words++;
                if(i==used-1) last_strobe=1;
              end
              fork
                begin #(delays[0]); octet[0]=dq_in[0]; end
                begin #(delays[1]); octet[1]=dq_in[1]; end
                begin #(delays[2]); octet[2]=dq_in[2]; end
                begin #(delays[3]); octet[3]=dq_in[3]; end
                begin #(delays[4]); octet[4]=dq_in[4]; end
                begin #(delays[5]); octet[5]=dq_in[5]; end
                begin #(delays[6]); octet[6]=dq_in[6]; end
                begin #(delays[7]); octet[7]=dq_in[7]; end
              join
              words[i][8*j+:8]=octet;
            end
            received++;
          end
          finished=1;
          wait(1'b0);
        end
      join_any
      disable fork;
    end join
    if(received!=used) status=3;
  end
  cs_n=1; dq_oe=0; rwds_oe=0; hyperflash_psc_selected=0; tick();
  end
endtask


function automatic bit [47:0] make_ca(input bit rd,reg_space,linear,input bit [31:0] word_address);
  return {rd,reg_space,linear,word_address[31:3],13'b0,word_address[2:0]};
endfunction

task automatic hyperflash_read_burst(input logic [31:0] word_address,
    input int unsigned word_count,read_latency,input bit linear,
    input int unsigned wrap_words,output logic [15:0] data[$],output int unsigned status);
  import hyperflash_pkg::*;
  bit [47:0] ca;
  logic [31:0] words[$],mask[$],responses[$];
  realtime delays[8];
  int unsigned pause_ck,used,initial_ck;
  status=1; data.delete();
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({word_address,word_count,read_latency,wrap_words}) ||
     !word_count || !(read_latency inside {[5:16]}) ||
     (!linear && !(wrap_words inside {8,16,32}))) return;
  pause_ck=0;
  if((linear || wrap_words==32) && word_count>flash_first_page_words(word_address))
    pause_ck=flash_first_page_pause(word_address,read_latency);
  ca=make_ca(1,0,linear,word_address);
  repeat(word_count) words.push_back(0);
  foreach(delays[k]) delays[k]=use_lane_delays?lane_delay_ns[k]:sample_delay_ns;
  transfer_segment(32'(ca[47:32]),ca[31:0],read_latency,1,words,mask,responses,
                   status,delays,0,0,used,initial_ck,0,pause_ck);
  if(rst_n!==1) status=1;
  if(!status) foreach(words[i]) data.push_back(words[i][15:0]);
endtask

task automatic hyperflash_write_words(input logic [31:0] word_address,
    input logic [31:0] payload[$],output int unsigned status);
  bit [47:0] ca;
  logic [31:0] words[$],mask[$],responses[$];
  int unsigned used,initial_ck;
  realtime delays[8]='{default:0.0};
  status=1;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown(word_address) ||
     !payload.size() || payload.size()>hyperflash_pkg::WRITE_BUFFER_WORDS) return;
  foreach(payload[i]) if($isunknown(payload[i][15:0])) return;
  ca=make_ca(0,0,1,word_address);
  words=payload;
  transfer_segment(32'(ca[47:32]),ca[31:0],3,1,words,mask,responses,status,delays,0,0,used,initial_ck,1);
  if(rst_n!==1) status=1;
endtask

task automatic hyperflash_command(input logic [31:0] word_address,input logic [15:0] command,
    output int unsigned status);
  hyperflash_write_words(word_address,'{32'(command)},status);
endtask

task automatic hyperflash_read_word(input logic [31:0] address,input int unsigned read_latency,
    output logic [15:0] value,output int unsigned status);
  bit [47:0] ca;
  logic [31:0] words[$],mask[$],responses[$];
  value='x;
  ca=make_ca(1,0,1,address);
  words='{0};
  transfer_block(32'(ca[47:32]),ca[31:0],read_latency,1,words,mask,responses,status);
  if(rst_n!==1) status=1;
  if(!status) value=words[0][15:0];
endtask

task automatic hyperflash_read_status(input int unsigned read_latency,
    output logic [15:0] flash_status,output int unsigned status);
  flash_status='x; status=1;
  if($isunknown(read_latency) || read_latency<3) return;
  hyperflash_command(hyperflash_pkg::UNLOCK_FIRST,16'h0070,status); if(status) return;
  hyperflash_read_word(0,read_latency,flash_status,status);
endtask

task automatic hyperflash_interrupt_access(input hyperflash_pkg::interrupt_access_t access_kind,
    input logic [15:0] value,input int unsigned read_latency,polls,
    output logic [15:0] result,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] command,defined_bits,ready_status;
  bit reading;
  status=1; result='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) ||
     read_latency<3 || !polls) return;
  reading=access_kind inside {IRQ_READ_ICR,IRQ_READ_ISR};
  case(access_kind)
    IRQ_READ_ICR: begin command=16'h00c4; defined_bits=ICR_WRITABLE; end
    IRQ_READ_ISR: begin command=16'h00c5; defined_bits=ISR_WRITABLE; end
    IRQ_LOAD_ICR: begin command=16'h0036; defined_bits=ICR_WRITABLE; end
    IRQ_CLEAR_ISR: begin command=16'h0037; defined_bits=ISR_WRITABLE; end
    default: return;
  endcase
  if(!reading && $isunknown(value & defined_bits)) return;
  hyperflash_wait_ready(read_latency,polls,ready_status,status); if(status) return;
  if($isunknown(ready_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND))) begin status=4; return; end
  if(ready_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,command,status); if(status) return;
  if(reading) begin
    hyperflash_read_word(0,read_latency,result,status);
    if(!status && $isunknown(result & defined_bits)) status=4;
  end else hyperflash_command(0,value | ~defined_bits,status);
endtask

task automatic hyperflash_configuration(input hyperflash_pkg::config_request_t request,
    input logic [15:0] value,input int unsigned read_latency,polls,
    output logic [15:0] result,flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] selector,fail_mask;
  status=1; result='x; flash_status='x; fail_mask=0;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) ||
     read_latency<3 || !polls) return;
  case(request)
    READ_VCR: selector=16'h00c7;
    READ_NVCR: selector=16'h00c6;
    LOAD_VCR: selector=16'h0038;
    PROGRAM_NVCR: begin selector=16'h0039; fail_mask=SR_PROGRAM_FAIL | SR_PROTECTION_FAIL; end
    ERASE_NVCR: begin selector=16'h00c8; fail_mask=SR_ERASE_FAIL | SR_PROTECTION_FAIL; end
    default: return;
  endcase
  if((request inside {LOAD_VCR,PROGRAM_NVCR}) && !valid_flash_config(value)) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND))) begin status=4; return; end
  if(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  if(fail_mask) begin
    hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,selector,status); if(status) return;
  case(request)
    READ_VCR,READ_NVCR: begin
      hyperflash_read_word(0,read_latency,result,status);
      if(!status && $isunknown(result)) status=4;
    end
    LOAD_VCR,PROGRAM_NVCR: hyperflash_command(0,value,status);
    default: ;
  endcase
  if(status || !fail_mask) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & fail_mask)) begin status=4; return; end
  if(flash_status & fail_mask) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h00c6,status); if(status) return;
  hyperflash_read_word(0,read_latency,result,status);
  if(!status && result!==(request==ERASE_NVCR ? 16'hffff : value)) status=4;
endtask

task automatic hyperflash_asp_access(input hyperflash_pkg::asp_request_t request,
    input logic [15:0] asp_value,input logic [63:0] password,
    input int unsigned read_latency,polls,output logic [15:0] asp_result,flash_status,
    output logic [63:0] password_result,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] selector;
  int unsigned exit_status;
  status=1; asp_result='x; password_result='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) || read_latency<3 || !polls)
    return;
  case(request)
    READ_ASPR,PROGRAM_ASPR: selector=16'h0040;
    READ_PASSWORD,PROGRAM_PASSWORD,UNLOCK_PASSWORD: selector=16'h0060;
    default: return;
  endcase
  if(request==PROGRAM_ASPR && $isunknown(asp_value & ASPR_WRITABLE)) return;
  if((request inside {PROGRAM_PASSWORD,UNLOCK_PASSWORD}) && $isunknown(password)) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND))) begin status=4; return; end
  if(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  if(request inside {PROGRAM_ASPR,PROGRAM_PASSWORD,UNLOCK_PASSWORD}) begin
    hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,selector,status); if(status) return;
  case(request)
    READ_ASPR: begin
      hyperflash_read_word(0,read_latency,asp_result,status);
      if(!status && $isunknown(asp_result & ASPR_WRITABLE)) status=4;
    end
    PROGRAM_ASPR: begin
      hyperflash_command(0,16'h00a0,status);
      if(!status) hyperflash_command(0,asp_value | ~ASPR_WRITABLE,status);
      if(!status) hyperflash_wait_asp_update(read_latency,polls,flash_status,status);
    end
    READ_PASSWORD: begin
      for(int i=0;i<4 && !status;i++) begin
        logic [15:0] value;
        hyperflash_read_word(32'(i),read_latency,value,status);
        if(!status && $isunknown(value)) status=4;
        if(!status) password_result[16*i+:16]=value;
      end
    end
    PROGRAM_PASSWORD: begin
      for(int i=0;i<4 && !status;i++) begin
        hyperflash_command(0,16'h00a0,status);
        if(!status) hyperflash_command(32'(i),password[16*i+:16],status);
        if(!status) hyperflash_wait_asp_update(read_latency,polls,flash_status,status);
      end
    end
    UNLOCK_PASSWORD: begin
      hyperflash_command(0,16'h0025,status);
      if(!status) hyperflash_command(0,16'h0003,status);
      for(int i=0;i<4 && !status;i++) hyperflash_command(32'(i),password[16*i+:16],status);
      if(!status) hyperflash_command(0,16'h0029,status);
      if(!status) hyperflash_wait_asp_update(read_latency,polls,flash_status,status);
    end
    default: ;
  endcase
  hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
  if(status) password_result='x;
endtask

task automatic hyperflash_wait_asp_update(input int unsigned read_latency,polls,
    output logic [15:0] flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  hyperflash_wait_ready(read_latency,polls,flash_status,status);
  if(!status && $isunknown(flash_status & (SR_PROGRAM_FAIL | SR_PROTECTION_FAIL))) status=4;
  else if(!status && (flash_status & (SR_PROGRAM_FAIL | SR_PROTECTION_FAIL))) status=6;
endtask

task automatic hyperflash_portime_access(input bit write_enable,input logic [15:0] value,
    input int unsigned read_latency,polls,output logic [15:0] result,flash_status,
    output int unsigned status);
  import hyperflash_pkg::*;
  localparam bit [15:0] SUSPEND_MASK=SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND | SR_CRC_SUSPEND;
  localparam bit [15:0] FAIL_MASK=SR_PROGRAM_FAIL | SR_PROTECTION_FAIL;
  status=1; result='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) ||
     read_latency<3 || !polls || (write_enable && $isunknown(value))) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & SUSPEND_MASK)) begin status=4; return; end
  if(flash_status & SUSPEND_MASK) begin status=6; return; end
  if(write_enable) begin
    hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
    hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
    hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
    hyperflash_command(UNLOCK_FIRST,16'h0034,status); if(status) return;
    hyperflash_command(0,value,status); if(status) return;
    hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
    if($isunknown(flash_status & FAIL_MASK)) begin status=4; return; end
    if(flash_status & FAIL_MASK) begin status=6; return; end
  end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h003c,status); if(status) return;
  hyperflash_read_word(0,read_latency,result,status);
  if(!status && ($isunknown(result) || (write_enable && result!==value))) status=4;
endtask

task automatic hyperflash_deep_power_down(input bit enter,input int unsigned read_latency,polls,
    output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] flash_status;
  localparam bit [15:0] SUSPEND_MASK=SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND | SR_CRC_SUSPEND;
  status=1;
  if(rst_n!==1 || cs_n!==1 || ck!==0) return;
  if(enter) begin
    if($isunknown({read_latency,polls}) || read_latency<3 || !polls) return;
    hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
    if($isunknown(flash_status & SUSPEND_MASK)) begin status=4; return; end
    if(flash_status & SUSPEND_MASK) begin status=6; return; end
    hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
    hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
    hyperflash_command(0,16'h00b9,status); if(status) return;
  end
  status=3;
  fork begin
    fork
      begin
        if(enter) #(FLASH_DPD_ENTRY_TIME);
        else begin
          idle();
          tick();
          cs_n=0;
          #(FLASH_DPD_CS_MIN);
          tick();
          cs_n=1;
          #(FLASH_DPD_EXIT_TIME);
        end
        status=0;
      end
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  if(rst_n!==1) begin idle(); status=3; end
endtask

task automatic hyperflash_crc_access(input hyperflash_pkg::crc_request_t request,
    input logic [31:0] first_word,last_word,input int unsigned read_latency,polls,
    output logic [31:0] result,output logic [15:0] flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] low_word,high_word;
  int unsigned exit_status;
  status=1; result='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) ||
     read_latency<3 || !polls) return;
  if(request inside {CRC_RUN,CRC_BEGIN}) begin
    if($isunknown({first_word,last_word}) || 64'(last_word)<64'(first_word)+2) return;
    hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
    if($isunknown(flash_status & (SR_PROGRAM_SUSPEND | SR_ERASE_SUSPEND | SR_CRC_SUSPEND)))
      begin status=4; return; end
    if(flash_status & (SR_PROGRAM_SUSPEND | SR_ERASE_SUSPEND | SR_CRC_SUSPEND))
      begin status=6; return; end
    hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
    hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
    hyperflash_command(UNLOCK_FIRST,16'h0078,status); if(status) return;
    hyperflash_command(first_word,16'h00c3,status);
    if(!status) hyperflash_command(last_word,16'h003c,status);
    if(request==CRC_BEGIN && !status) return;
  end
  case(request)
    CRC_RUN,CRC_GET_RESULT: begin
      if(request==CRC_GET_RESULT || !status) begin
        hyperflash_wait_ready(read_latency,polls,flash_status,status);
        if(!status && $isunknown(flash_status & (SR_BUFFER_ABORT | SR_CRC_SUSPEND))) status=4;
        else if(!status && (flash_status & (SR_BUFFER_ABORT | SR_CRC_SUSPEND))) status=6;
        if(!status) hyperflash_command(0,16'h0060,status);
        if(!status) hyperflash_read_word(0,read_latency,low_word,status);
        if(!status) hyperflash_command(0,16'h0060,status);
        if(!status) hyperflash_read_word(1,read_latency,high_word,status);
        if(!status && $isunknown({high_word,low_word})) status=4;
        if(!status) result={high_word,low_word};
      end
      if(request==CRC_GET_RESULT) return;
    end
    CRC_PAUSE: begin
      hyperflash_command(0,16'h00c0,status); if(status) return;
      hyperflash_wait_ready(read_latency,polls,flash_status,status);
      if(!status && $isunknown(flash_status[8])) status=4;
      else if(!status && !flash_status[8]) status=6;
      return;
    end
    CRC_CONTINUE: begin
      hyperflash_read_status(read_latency,flash_status,status); if(status) return;
      if($isunknown(flash_status & (SR_READY | SR_CRC_SUSPEND))) begin status=4; return; end
      if(!flash_status[7] || !flash_status[8]) begin status=6; return; end
      hyperflash_command(0,16'h00c1,status); if(status) return;
      hyperflash_read_status(read_latency,flash_status,status);
      if(!status && $isunknown(flash_status & (SR_READY | SR_CRC_SUSPEND))) status=4;
      else if(!status && flash_status[7] && flash_status[8]) status=6;
      return;
    end
    CRC_LEAVE: begin hyperflash_command(0,16'h00f0,status); return; end
    CRC_BEGIN: ;
    default: return;
  endcase
  hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
endtask

task automatic hyperflash_read_ecc(input logic [31:0] address,input int unsigned read_latency,polls,
    input bit read_counter,clear_counter,output logic [15:0] ecc_status,error_count,
    output logic [31:0] trap_address,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] ready_status,trap_low,trap_high;
  int unsigned exit_status;
  status=1; ecc_status='x; error_count='x; trap_address='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({address,read_latency,polls}) ||
     read_latency<3 || !polls) return;
  hyperflash_wait_ready(read_latency,polls,ready_status,status); if(status) return;
  if(ready_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h0075,status); if(status) return;
  hyperflash_read_word(address,read_latency,ecc_status,status);
  if(!status && $isunknown(ecc_status & 16'h0011)) status=4;
  if(!status) hyperflash_command(0,16'h0060,status);
  if(!status) hyperflash_read_word(1,read_latency,trap_low,status);
  if(!status) hyperflash_command(0,16'h0060,status);
  if(!status) hyperflash_read_word(2,read_latency,trap_high,status);
  if(!status) begin
    trap_address={trap_high,trap_low};
    if($isunknown(trap_address)) status=4;
  end
  if(!status && read_counter) begin
    hyperflash_command(0,16'h0060,status);
    if(!status) hyperflash_read_word(3,read_latency,error_count,status);
    if(!status && $isunknown(error_count)) status=4;
  end
  if(!status && clear_counter) hyperflash_command(0,16'h0050,status);
  hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
endtask

task automatic hyperflash_set_ecc_rwds_stall(input bit enable,input int unsigned read_latency,polls,
    output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] current_vcr,ready_status;
  status=1;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({read_latency,polls}) || read_latency<3 || !polls)
    return;
  hyperflash_wait_ready(read_latency,polls,ready_status,status); if(status) return;
  if(ready_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h00c7,status); if(status) return;
  hyperflash_read_word(0,read_latency,current_vcr,status); if(status) return;
  if($isunknown(current_vcr)) begin status=4; return; end
  current_vcr[2]=!enable;
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h0038,status); if(status) return;
  hyperflash_command(0,current_vcr,status);
endtask

task automatic hyperflash_wait_ready(input int unsigned read_latency,polls,
    output logic [15:0] flash_status,output int unsigned status);
  flash_status='x;
  repeat(polls) begin
    hyperflash_read_status(read_latency,flash_status,status); if(status) return;
    if($isunknown(flash_status[7])) begin status=4; return; end
    if(flash_status[7]) return;
  end
  status=5;
endtask

task automatic hyperflash_program(input logic [31:0] address,input logic [31:0] payload[$],
    input bit buffered,input int unsigned sector_words,read_latency,polls,
    output logic [15:0] flash_status,output int unsigned status,input bit wait_for_completion=1);
  import hyperflash_pkg::*;
  status=1; flash_status='x;
  if($isunknown({address,sector_words,read_latency,polls}) || read_latency<3 || !polls ||
     !payload.size() || payload.size()>WRITE_BUFFER_WORDS-int'(address[7:0]) ||
     (buffered && (sector_words<2048 || (sector_words & (sector_words-1))))) return;
  foreach(payload[i]) if($isunknown(payload[i][15:0])) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  if(buffered) begin
    // The selected sector can have a different size from the main sectors.
    hyperflash_command(address,16'h0025,status); if(status) return;
    hyperflash_command(address,16'(payload.size()-1),status); if(status) return;
    foreach(payload[i]) begin
      hyperflash_command(address+32'(i),payload[i][15:0],status); if(status) return;
    end
    hyperflash_command(address,16'h0029,status);
  end else begin
    hyperflash_command(UNLOCK_FIRST,16'h00a0,status); if(status) return;
    hyperflash_write_words(address,payload,status);
  end
  if(status || !wait_for_completion) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status);
  if(!status && $isunknown(flash_status[4:3])) status=4;
  else if(!status && (flash_status & (SR_PROGRAM_FAIL | SR_BUFFER_ABORT))) status=6;
endtask

task automatic hyperflash_enter_ssr(input logic [31:0] sector_base,
    input int unsigned read_latency,polls,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] flash_status;
  status=1;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({sector_base,read_latency,polls}) ||
     sector_base[10:0]!=0 || !(read_latency inside {[5:16]}) || !polls) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status[2])) begin status=4; return; end
  if(flash_status[2]) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(sector_base|UNLOCK_FIRST,16'h0088,status);
endtask

task automatic hyperflash_read_ssr(input logic [31:0] sector_base,
    input int unsigned offset,word_count,read_latency,polls,
    output logic [15:0] data[$],output int unsigned status);
  import hyperflash_pkg::*;
  int unsigned exit_status;
  status=1; data.delete();
  if($isunknown({offset,word_count}) || offset>=SSR_WORDS || !word_count ||
     word_count>SSR_WORDS-offset) return;
  hyperflash_enter_ssr(sector_base,read_latency,polls,status); if(status) return;
  hyperflash_read_burst(sector_base+offset,word_count,read_latency,1,0,data,status);
  hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
endtask

task automatic hyperflash_program_ssr(input logic [31:0] sector_base,
    input int unsigned offset,sector_words,read_latency,polls,
    input logic [15:0] data[$],input bit buffered,
    output logic [15:0] flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] original[$],actual[$];
  logic [31:0] payload[$];
  int unsigned exit_status;
  status=1; flash_status='x;
  if($isunknown({sector_base,offset,sector_words}) || sector_words<2048 ||
     (sector_words & (sector_words-1)) || sector_base[10:0]!=0 ||
     offset>=SSR_WORDS || !data.size() || data.size()>SSR_WORDS-offset ||
     data.size()>WRITE_BUFFER_WORDS-int'(offset[7:0])) return;
  foreach(data[i]) begin
    if($isunknown(data[i])) return;
    payload.push_back(32'(data[i]));
  end
  hyperflash_enter_ssr(sector_base,read_latency,polls,status); if(status) return;
  hyperflash_read_burst(sector_base+offset,data.size(),read_latency,1,0,original,status);
  if(!status) begin
    foreach(original[i]) if($isunknown(original[i])) status=4;
  end
  if(!status) hyperflash_program(sector_base+offset,payload,buffered,sector_words,read_latency,polls,
                                 flash_status,status);
  if(!status) begin
    hyperflash_read_burst(sector_base+offset,data.size(),read_latency,1,0,actual,status);
    if(!status) begin
      foreach(actual[i]) if(actual[i]!==(original[i] & data[i])) status=$isunknown(actual[i])?4:6;
    end
  end
  if(flash_status[3]===1) begin
    hyperflash_command(UNLOCK_FIRST,16'h00aa,exit_status);
    if(!exit_status) hyperflash_command(UNLOCK_SECOND,16'h0055,exit_status);
    if(!exit_status) hyperflash_command(UNLOCK_FIRST,16'h00f0,exit_status);
  end else hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
endtask

task automatic hyperflash_lock_ssr_region(input logic [31:0] sector_base,
    input int unsigned region,sector_words,read_latency,polls,
    output logic [15:0] flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] mask[$];
  status=1; flash_status='x;
  if($isunknown(region) || region>=SSR_WORDS/SSR_REGION_WORDS) return;
  mask='{~(16'h0001 << (region%16))};
  hyperflash_program_ssr(sector_base,SSR_LOCK_LOW+region/16,sector_words,read_latency,polls,
                         mask,0,flash_status,status);
endtask

task automatic hyperflash_erase(input logic [31:0] sector_address,input bit chip_erase,
    input int unsigned read_latency,polls,output logic [15:0] flash_status,
    output int unsigned status,input bit wait_for_completion=1);
  import hyperflash_pkg::*;
  status=1; flash_status='x;
  if($isunknown({sector_address,read_latency,polls}) || read_latency<3 || !polls) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h0080,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(chip_erase?UNLOCK_FIRST:sector_address,chip_erase?16'h0010:16'h0030,status);
  if(status || !wait_for_completion) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status);
  if(!status && $isunknown(flash_status[5])) status=4;
  else if(!status && flash_status[5]) status=6;
endtask

task automatic hyperflash_blank_check(input logic [31:0] sector_base,
    input int unsigned read_latency,polls,output logic blank,output logic [15:0] flash_status,
    output int unsigned status);
  import hyperflash_pkg::*;
  status=1; blank='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({sector_base,read_latency,polls}) ||
     sector_base[10:0]!=0 || read_latency<3 || !polls) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND))) begin status=4; return; end
  if(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  hyperflash_command(sector_base|UNLOCK_FIRST,16'h0033,status); if(status) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status[5])) begin status=4; return; end
  blank=!flash_status[5];
  if(!blank) hyperflash_command(UNLOCK_FIRST,16'h0071,status);
endtask

task automatic hyperflash_evaluate_erase_status(input logic [31:0] sector_base,
    input int unsigned read_latency,polls,output logic completed,output logic [15:0] flash_status,
    output int unsigned status);
  import hyperflash_pkg::*;
  status=1; completed='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({sector_base,read_latency,polls}) ||
     sector_base[10:0]!=0 || read_latency<3 || !polls) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND))) begin status=4; return; end
  if(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  hyperflash_command(sector_base|UNLOCK_FIRST,16'h00d0,status); if(status) return;
  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if($isunknown(flash_status[0])) status=4;
  else completed=flash_status[0];
endtask

task automatic hyperflash_suspend_resume(input bit erase_operation,suspend_request,
    input int unsigned read_latency,polls,output logic [15:0] flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] command,suspend_mask;
  flash_status='x; status=1;
  if($isunknown({read_latency,polls}) || read_latency<3 || !polls) return;
  command=erase_operation?(suspend_request?16'h00b0:16'h0030):(suspend_request?16'h0051:16'h0050);
  suspend_mask=erase_operation?SR_ERASE_SUSPEND:SR_PROGRAM_SUSPEND;
  hyperflash_command(0,command,status); if(status) return;
  if(suspend_request) hyperflash_wait_ready(read_latency,polls,flash_status,status);
  else hyperflash_read_status(read_latency,flash_status,status);
  if(status) return;
  if($isunknown(flash_status[7])) status=4;
  else if(flash_status[7] && $isunknown(flash_status & suspend_mask)) status=4;
  else if(flash_status[7] && (|(flash_status & suspend_mask))!=suspend_request) status=6;
endtask

task automatic hyperflash_read_id_cfi(input logic [31:0] sector_base,
    input int unsigned word_count,read_latency,input bit autoselect,
    output logic [31:0] words[$],output int unsigned status);
  import hyperflash_pkg::*;
  bit [47:0] ca;
  logic [31:0] mask[$],responses[$];
  int unsigned exit_status;
  status=1; words.delete();
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({sector_base,word_count,read_latency}) || sector_base[10:0]!=0 ||
     !(word_count inside {[19:256]}) || read_latency<3) return;
  if(autoselect) begin
    hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
    hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  end
  hyperflash_command(sector_base|UNLOCK_FIRST,autoselect?16'h0090:16'h0098,status);
  if(status) return;
  ca=make_ca(1,0,1,sector_base);
  repeat(word_count) words.push_back(0);
  transfer_block(32'(ca[47:32]),ca[31:0],read_latency,1,words,mask,responses,status);
  if(!status && {words[16][7:0],words[17][7:0],words[18][7:0]}!==24'h515259) status=4;
  hyperflash_command(sector_base,16'h00f0,exit_status);
  if(!status) status=exit_status;
  if(status) words.delete();
endtask
task automatic hyperflash_sector_protection(input hyperflash_pkg::protection_request_t request,
    input logic [31:0] address,input int unsigned read_latency,polls,
    output logic [15:0] value,flash_status,output int unsigned status);
  import hyperflash_pkg::*;
  logic [15:0] entry_command,setup_command,data_word,fail_mask;
  logic [31:0] access_address,words[$],mask[$],responses[$];
  bit [47:0] ca;
  int unsigned exit_status;
  bit modifying;
  status=1; value='x; flash_status='x;
  if(rst_n!==1 || cs_n!==1 || ck!==0 || $isunknown({address,read_latency,polls}) ||
     read_latency<3 || !polls) return;
  access_address=address;
  fail_mask=0;
  setup_command=16'h00a0;
  data_word=0;
  modifying=1;
  case(request)
    READ_DYB,READ_SECTOR_PROTECTION: begin entry_command=16'h00e0; modifying=0; end
    SET_DYB: entry_command=16'h00e0;
    CLEAR_DYB: begin entry_command=16'h00e0; data_word=1; end
    READ_PPB: begin entry_command=16'h00c0; modifying=0; end
    PROGRAM_PPB: begin entry_command=16'h00c0; fail_mask=SR_PROGRAM_FAIL | SR_PROTECTION_FAIL; end
    ERASE_ALL_PPB: begin
      entry_command=16'h00c0;
      setup_command=16'h0080;
      access_address=0;
      data_word=16'h0030;
      fail_mask=SR_ERASE_FAIL | SR_PROTECTION_FAIL;
    end
    READ_PPB_LOCK: begin entry_command=16'h0050; modifying=0; end
    LOCK_PPB: entry_command=16'h0050;
    default: return;
  endcase

  hyperflash_wait_ready(read_latency,polls,flash_status,status); if(status) return;
  if(flash_status & (SR_ERASE_SUSPEND | SR_PROGRAM_SUSPEND)) begin status=6; return; end
  if(fail_mask) begin
    hyperflash_command(UNLOCK_FIRST,16'h0071,status); if(status) return;
  end
  hyperflash_command(UNLOCK_FIRST,16'h00aa,status); if(status) return;
  hyperflash_command(UNLOCK_SECOND,16'h0055,status); if(status) return;
  hyperflash_command(UNLOCK_FIRST,entry_command,status);
  if(status) return;

  if(modifying) begin
    hyperflash_command(0,setup_command,status);
    if(!status) hyperflash_command(access_address,data_word,status);
    if(!status && fail_mask) begin
      hyperflash_wait_ready(read_latency,polls,flash_status,status);
      if(!status && $isunknown(flash_status & fail_mask)) status=4;
      else if(!status && (flash_status & fail_mask)) status=6;
    end
  end else begin
    if(request==READ_SECTOR_PROTECTION) hyperflash_command(0,16'h0060,status);
    if(!status) begin
      ca=make_ca(1,0,1,access_address);
      words='{0};
      transfer_block(32'(ca[47:32]),ca[31:0],read_latency,1,words,mask,responses,status);
      if(!status) begin
        value=words[0][15:0];
        if($isunknown(value)) status=4;
      end
    end
  end
  hyperflash_command(0,16'h00f0,exit_status);
  if(!status) status=exit_status;
endtask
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
  bit prior_mode;
  saved=sample_delay_ns; selected=-1;
  if(!taps || !attempts || !known.size() || step_ns<=0 || !timeout_cycles ||
     latency<3 || 64'(address)+known.size()>64'h100000000) return;
  foreach(known[i]) if($isunknown(known[i])) return;
  prior_mode=use_lane_delays; use_lane_delays=0;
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
  if(selected<0) use_lane_delays=prior_mode;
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
  if(taps<2 || !budget || latency<3 || scratch>32'hfffffffc) return;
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
  bit prior_mode;
  selected=-1;
  if(taps<2 || !addresses.size() || addresses.size()!=expected.size() ||
     latency<3 || !budget) return;
  foreach(expected[i]) if($isunknown(expected[i])) return;
  prior_mode=use_lane_delays; use_lane_delays=0;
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
  if(selected<0) use_lane_delays=prior_mode;
endtask


// Blind read training. Require a unique majority of repeatable samples and transitions.
task automatic train_consensus(input bit[31:0] base,input int unsigned length,latency,taps,
    attempts,budget,output int selected,output logic[31:0] learned[$]);
  typedef logic [31:0] sample_t[$];
  sample_t samples[],words;
  int best,votes,good;
  bit stable[],passing[],ok;
  realtime original,t,spacing;
  bit prior_mode;
  selected=-1; learned.delete(); good=0; votes=0; best=-1;
  if(!length || latency<3 || attempts<2 || taps<3 ||
      64'(base)+length>64'h100000000) return;
  if(!budget) budget=(latency*2+length+8)*12;
  tick(); t=$realtime; tick(); spacing=2*($realtime-t)/taps;
  prior_mode=use_lane_delays; use_lane_delays=0;
  original=sample_delay_ns;
  samples=new[taps]; stable=new[taps]; passing=new[taps];
  for(int i=0;i<taps;i++) begin
    sample_delay_ns=spacing*i; stable[i]=1;
    for(int j=0;j<attempts;j++) begin
      bit activity;
      activity=0; words.delete(); repeat(length) words.push_back(0);
      scratch_access(1,base,latency,budget,words,ok);
      if(!ok) begin stable[i]=0; break; end
      foreach(words[k]) begin
        if($isunknown(words[k][15:0])) stable[i]=0;
        if(words[k][15:8]!=words[k][7:0] || words[k]!=words[0]) activity=1;
      end
      if(!activity || (j && words!==samples[i])) stable[i]=0;
      if(!stable[i]) break;
      samples[i]=words;
    end
    if(stable[i]) good++;
  end
  foreach(samples[i]) if(stable[i]) begin
    int count;
    count=0;
    foreach(stable[j]) if(stable[j] && samples[j]===samples[i]) count++;
    if(count>votes) begin best=i; votes=count; end
  end
  if(votes>=2 && 2*votes>good) begin
    learned=samples[best];
    foreach(stable[i]) passing[i]=stable[i] && samples[i]===learned;
    selected=center_tap(passing);
  end
  sample_delay_ns=selected<0?original:spacing*selected;
  if(selected<0) use_lane_delays=prior_mode;
endtask


// Read-only scan of known, independently addressed reference bursts.
// The delay settings are local to this operation until the final commit.
task automatic train_lanes(input bit [31:0] addresses[$],input int unsigned lengths[$],
    input logic [15:0] expected[$],input int unsigned latency,taps,attempts,budget,min_span,
    input bit variable_latency,output bit [7:0] pass_masks[$],
    output int selected[$],output int unsigned spans[$],output int unsigned status);
  logic [15:0] ignored[$];
  int unsigned eligible[$],votes[$];
  lane_sweep(addresses,lengths,expected,latency,taps,attempts,budget,min_span,
             variable_latency,pass_masks,selected,spans,status,0,ignored,eligible,votes);
endtask

task automatic train_lane_consensus(input bit [31:0] addresses[$],input int unsigned lengths[$],
    input int unsigned latency,taps,attempts,budget,min_span,input bit variable_latency,
    output bit [7:0] pass_masks[$],output int selected[$],output int unsigned spans[$],
    output logic [15:0] learned[$],output int unsigned eligible[$],votes[$],status);
  logic [15:0] empty_image[$];
  lane_sweep(addresses,lengths,empty_image,latency,taps,attempts,budget,min_span,
             variable_latency,pass_masks,selected,spans,status,1,learned,eligible,votes);
endtask

function automatic bit same_dq(const ref logic [15:0] a[$],b[$],input int lane);
  if(a.size()!=b.size()) return 0;
  foreach(a[j]) if(a[j][lane]!==b[j][lane] || a[j][8+lane]!==b[j][8+lane]) return 0;
  return 1;
endfunction

task automatic lane_sweep(input bit [31:0] addresses[$],input int unsigned lengths[$],
    input logic [15:0] expected[$],input int unsigned latency,taps,attempts,budget,min_span,
    input bit variable_latency,output bit [7:0] pass_masks[$],
    output int selected[$],output int unsigned spans[$],output int unsigned status,
    input bit blind,output logic [15:0] learned[$],output int unsigned eligible[$],votes[$]);
  realtime delays[8],start_time,spacing;
  typedef logic [15:0] image_t[$];
  image_t samples[],reference_image;
  bit [7:0] stable[];
  int winner[8],balance[8];
  longint unsigned total;
  logic [15:0] highs,lows;
  bit [7:0] passing;
  learned.delete(); eligible.delete(); votes.delete();
  status=1; pass_masks.delete(); selected.delete(); spans.delete();
  if(!addresses.size() || lengths.size()!=addresses.size() || latency<3 ||
     !attempts || !budget || !min_span || min_span>taps || taps<2 ||
     taps>=32'h7fffffff) return;
  total=0; highs=0; lows=0;
  foreach(lengths[i]) begin
    if(!lengths[i] || 64'(addresses[i])+lengths[i]>64'h100000000) return;
    total+=lengths[i];
  end
  if(blind) begin
    if(total<2 || total>32'h7fffffff || attempts<2 || taps<3 || min_span<2) return;
    samples=new[taps]; stable=new[taps];
  end else if(total!=expected.size()) return;
  foreach(expected[i]) begin
    if($isunknown(expected[i])) return;
    highs|=expected[i]; lows|=~expected[i];
  end
  // Both voltage levels must be represented for each lane on both edges.
  if(!blind && !(&highs && &lows)) return;
  reference_image=expected;
  tick(); start_time=$realtime; tick(); spacing=2*($realtime-start_time)/taps;
  if(spacing<0.001) return;
  for(int tap=0;tap<=taps;tap++) begin
    if(tap<taps) foreach(delays[k]) delays[k]=tap*spacing;
    else begin
      bit viable;
      viable=1;
      if(blind) begin
        repeat(taps) pass_masks.push_back(0);
        repeat(int'(total)) reference_image.push_back(0);
        for(int k=0;k<8;k++) begin
          int good,count;
          good=0; count=0; balance[k]=0; winner[k]=0;
          // Candidate cancellation followed by an exact vote count.
          foreach(stable[j]) if(stable[j][k]) begin
            good++;
            if(!balance[k]) begin winner[k]=j; balance[k]=1; end
            else if(same_dq(samples[j],samples[winner[k]],k)) balance[k]++;
            else balance[k]--;
          end
          foreach(stable[j]) if(stable[j][k]) begin
            if(same_dq(samples[j],samples[winner[k]],k)) begin
              count++; pass_masks[j][k]=1;
            end
          end
          eligible.push_back(good);
          votes.push_back(count);
          if(count<2 || count<=good/2) begin
            foreach(pass_masks[j]) pass_masks[j][k]=0;
            viable=0;
          end else foreach(reference_image[j]) begin
            reference_image[j][k]=samples[winner[k]][j][k];
            reference_image[j][8+k]=samples[winner[k]][j][8+k];
          end
        end
      end
      for(int k=0;k<8;k++) begin
        int unsigned run,best;
        int midpoint;
        run=0; best=0; midpoint=-1;
        foreach(pass_masks[j]) begin
          run=pass_masks[j][k]?run+1:0;
          if(run>best) begin best=run; midpoint=j-run/2; end
        end
        spans.push_back(best);
        if(best<min_span) begin viable=0; selected.push_back(-1); end
        else begin selected.push_back(midpoint); delays[k]=spacing*midpoint; end
      end
      if(!viable) begin status=2; return; end
    end
    passing='1;
    for(int trial=0;trial<attempts;trial++) begin
      int offset;
      offset=0;
      foreach(addresses[i]) begin
        logic [31:0] values[$],masks[$],responses[$];
        bit [47:0] ca;
        bit done;
        int unsigned rc;
        ca=make_ca(1,0,1,addresses[i]);
        repeat(lengths[i]) values.push_back(0);
        done=0;
        fork begin
          fork
            begin
              transfer_at(ca[47:32],ca[31:0],latency,variable_latency,
                          values,masks,responses,rc,delays);
              done=1;
            end
            repeat(budget) tick();
          join_any
          disable fork;
        end join
        if(!done || rc || rst_n!==1) begin
          idle(); status=3; return;
        end
        foreach(values[j]) begin
          logic [15:0] target;
          if(blind && tap<taps) begin
            if(!trial) samples[tap].push_back(values[j][15:0]);
            target=samples[tap][offset+j];
          end else target=reference_image[offset+j];
          for(int k=0;k<8;k++) begin
            if($isunknown({values[j][k],values[j][8+k]}) ||
               values[j][k]!==target[k] || values[j][8+k]!==target[8+k]) passing[k]=0;
          end
        end
        offset+=lengths[i];
        repeat(2) tick();
      end
    end
    if(blind && tap<taps) begin
      highs=0; lows=0;
      for(int j=0;j<samples[tap].size();j++) begin
        highs|=samples[tap][j]; lows|=~samples[tap][j];
      end
      stable[tap]=passing & highs[15:8] & highs[7:0] & lows[15:8] & lows[7:0];
    end else if(tap<taps) pass_masks.push_back(passing);
    else if(!(&passing)) begin status=4; return; end
  end
  if(rst_n!==1) begin status=3; return; end
  if(blind) learned=reference_image;
  lane_delay_ns=delays; use_lane_delays=1; status=0;
endtask


// Compute logical word positions before splitting a burst. The extra bit
// signals overflow so writes can be rejected before the first CS assertion.
function automatic longint unsigned span_word(input longint unsigned base,index,
    input int unsigned burst_mode,wrap_words);
  if(!burst_mode) return base+index;
  if(burst_mode==2 && index>=wrap_words) return base-base%wrap_words+index;
  return base-base%wrap_words+(base%wrap_words+index)%wrap_words;
endfunction

// Defaults used by byte_burst and the CR0-derived configured_burst.
bit adaptive_latency;
int unsigned boundary_words;
int unsigned last_initial_ck[$];
task automatic byte_burst(input bit rd,input bit [32:0] start_byte,
    input int unsigned burst_mode,wrap_words,latency,input bit variable_latency,
    input int unsigned max_ck,recovery_ticks,input bit high_byte_first,
    inout logic [7:0] bytes[$],input bit enables[$],
    output bit [31:0] effective[$],output int unsigned chunks[$],
    output int unsigned completed,status);
  planned_burst(rd,start_byte,burst_mode,wrap_words,latency,variable_latency,
                max_ck,recovery_ticks,high_byte_first,adaptive_latency,boundary_words,
                bytes,enables,effective,chunks,last_initial_ck,completed,status);
endtask

hyperbus_memory_pkg::memory_windows_t memory_windows;

function automatic bit add_memory_window(input logic [31:0] low,high,
                                         input bit readable=1,writable=1);
  if(!hyperbus_memory_pkg::valid_window(memory_windows,low,high)) return 0;
  memory_windows.push_back('{low,high,readable,writable,1'b0});
  return 1;
endfunction

// Shadow only the device reached by this interface. A register read can
// resynchronize the shadow after an external configuration change.
logic [15:0] active_cr0=hyperram64_pkg::RESET_CR0;
logic [15:0] active_cr1=hyperram64_pkg::RESET_CR1;
bit hyperram128_mode;
logic [15:0] active_cr0_upper=hyperram64_pkg::RESET_CR0;
logic [15:0] active_cr1_upper=hyperram64_pkg::RESET_CR1;
always @(negedge rst_n) begin
  active_cr0=hyperram64_pkg::RESET_CR0;
  active_cr1=hyperram64_pkg::RESET_CR1;
  active_cr0_upper=hyperram64_pkg::RESET_CR0;
  active_cr1_upper=hyperram64_pkg::RESET_CR1;
end
function automatic logic [15:0] active_config0(input bit [31:0] addr);
  return (hyperram128_mode && addr[22])?active_cr0_upper:active_cr0;
endfunction
function automatic int unsigned configured_latency_ceiling();
  int unsigned lower,upper;
  lower=hyperram64_pkg::latency_of(active_cr0);
  upper=hyperram64_pkg::latency_of(active_cr0_upper);
  return (hyperram128_mode && upper>lower)?upper:lower;
endfunction


task automatic planned_burst(input bit rd,input bit [32:0] start_byte,
    input int unsigned burst_mode,wrap_words,latency,input bit variable_latency,
    input int unsigned max_ck,recovery_ticks,input bit high_byte_first,
    input bit adapt,input int unsigned region_words,
    inout logic [7:0] bytes[$],input bit enables[$],
    output bit [31:0] effective[$],output int unsigned chunks[$],initial_cycles[$],
    output int unsigned completed,status,
    input bit derive_stack_latency=0);
  longint unsigned base,total;
  realtime delays[8];
  int unsigned used,initial_ck,budget_latency;

  int unsigned limit,index,offset,n,rc;
  logic [31:0] data_q[$],masks_q[$],responses[$];
  bit [47:0] ca;
  status=1; completed=0; chunks.delete(); effective.delete(); initial_cycles.delete();
  foreach(delays[k]) delays[k]=use_lane_delays?lane_delay_ns[k]:sample_delay_ns;
  if(!bytes.size() || burst_mode>2 || latency<3 || latency>32'h1fffffff ||
     (burst_mode && !(wrap_words inside {8,16,32,64})) ||
     (enables.size() && (rd || enables.size()!=bytes.size()))) return;
  budget_latency=(hyperram128_mode && derive_stack_latency)?configured_latency_ceiling():latency;
  if(hyperram128_mode) variable_latency=0;
  if(max_ck && max_ck<=worst_initial_and_stall_ck(rd,budget_latency)) return;
  if(!rd) foreach(bytes[k]) begin
    if((!enables.size() || enables[k]) && $isunknown(bytes[k])) return;
  end
  offset=start_byte[0]; base=start_byte>>1;
  total=(64'(bytes.size())+offset+1)/2;
  if(span_word(base,total-1,burst_mode,wrap_words)>64'hffffffff) return;
  if(hyperram128_mode && span_word(base,total-1,burst_mode,wrap_words)>=
     hyperram64_pkg::device_words(1)) return;
  if(memory_windows.size()) begin
    for(int j=0;j<total;j++) begin
      longint unsigned addr;
      addr=span_word(base,j,burst_mode,wrap_words);
      if(hyperbus_memory_pkg::window_error(memory_windows,addr,addr,!rd)) return;
    end
  end
  // Validate the worst case above, then prepare the largest possible
  // segment. RWDS can shorten it before the first data edge.
  limit=max_ck?max_ck-((adapt && variable_latency)?budget_latency:2*budget_latency)-
         (rd?read_stall_budget_ck:0):total;
  index=0;
  while(index<total) begin
    bit [31:0] first;
    bit linear;
    int unsigned segment_latency;
    first=span_word(base,index,burst_mode,wrap_words);
    segment_latency=(hyperram128_mode && derive_stack_latency)?
                    hyperram64_pkg::latency_of(active_config0(first)):latency;
    // Use the native CA for the first segment. A subsequent CA would
    // restart the hybrid wrap counter, so continue in linear runs.
    linear=!burst_mode || index!=0;
    n=total-index;
    if(n>limit) n=limit;
    if(hyperram128_mode) begin
      for(int j=1;j<n;j++) begin
        if(span_word(base,index+j,burst_mode,wrap_words)/hyperram64_pkg::DIE_WORDS!=
           first/hyperram64_pkg::DIE_WORDS) begin
          n=j; break;
        end
      end
    end
    if(region_words) begin
      if(!burst_mode || index) begin
        int unsigned room;
        room=region_words-first%region_words;
        if(n>room) n=room;
      end else begin
        for(int j=1;j<n;j++) begin
          if(span_word(base,index+j,burst_mode,wrap_words)/region_words!=first/region_words) begin
            n=j; break;
          end
        end
      end
    end
    if(memory_windows.size()) begin
      for(int j=1;j<n;j++) begin
        if(hyperbus_memory_pkg::window_error(memory_windows,first,
             span_word(base,index+j,burst_mode,wrap_words),!rd)) begin
          n=j; break;
        end
      end
    end
    if(index && burst_mode) begin
      for(int j=1;j<n;j++) begin
        if(span_word(base,index+j,burst_mode,wrap_words)!=64'(first)+j) begin
          n=j; break;
        end
      end
    end
    ca=make_ca(rd,0,linear,first);
    data_q.delete(); masks_q.delete();
    for(int j=0;j<n;j++) begin
      logic [31:0] value,mask;
      value=0; mask=3;
      for(int l=0;l<2;l++) begin
        longint signed k;
        int lane;
        k=2*(64'(index)+j)+l-offset; lane=l^int'(high_byte_first);
        if(k<0 || k>=bytes.size()) continue;
        if(!rd && (!enables.size() || enables[k])) begin
          value[8*lane+:8]=bytes[k]; mask[lane]=0;
        end
      end
      data_q.push_back(value); masks_q.push_back(mask);
    end
    transfer_segment(ca[47:32],ca[31:0],segment_latency,variable_latency,
                     data_q,masks_q,responses,rc,delays,adapt,max_ck,used,initial_ck);
    if(rc) begin status=rc; return; end
    n=used; initial_cycles.push_back(initial_ck);
    chunks.push_back(n);
    for(int j=0;j<n;j++) begin
      effective.push_back(span_word(base,index+j,burst_mode,wrap_words));
      for(int l=0;l<2;l++) begin
        int lane;
        lane=l^int'(high_byte_first);
        if(!index && !j && l<offset) continue;
        if(completed>=bytes.size()) break;
        if(rd) bytes[completed]=data_q[j][8*lane+:8];
        completed++;
      end
    end
    index+=n;
    if(index<total) repeat(recovery_ticks) tick();
  end
  status=0;
endtask

task automatic hyperram_register(input bit rd,input bit [31:0] word_addr,
    input logic [15:0] value,input int unsigned recovery_ticks,
    output logic [15:0] result,output int unsigned status,
    input int unsigned known_latency=0,input bit known_variable_latency=0);
  import hyperram64_pkg::*;
  logic [31:0] words[$],masks[$],responses[$];
  bit [47:0] ca;
  int unsigned latency;
  bit variable_latency;
  bit [31:0] offset;
  logic [15:0] cr0;
  result='x; status=1;
  offset=register_offset(word_addr,hyperram128_mode);
  cr0=active_config0(word_addr);
  if(active_cr1[5] || $isunknown(known_latency) || !valid_register(word_addr,hyperram128_mode) ||
     (!rd && !valid_write(word_addr,value,hyperram128_mode))) return;
  if(known_latency) begin
    if(!rd || offset!=CR0 || !(known_latency inside {[3:6]}) ||
       (hyperram128_mode && known_variable_latency)) return;
    latency=known_latency;
    variable_latency=known_variable_latency;
  end else begin
    if(!cr0[15]) return;
    latency=latency_of(cr0);
    variable_latency=!cr0[3];
  end
  words.push_back(rd?0:value);
  ca=make_ca(rd,1,1,word_addr);
  transfer_block(ca[47:32],ca[31:0],latency,variable_latency,
                 words,masks,responses,status);
  if(status) return;
  result=words[0][15:0];
  if($isunknown(result) || (offset inside {CR0,CR1} && !valid_write(word_addr,result,hyperram128_mode)) ||
     (known_latency && (!result[15] || latency_of(result)!=latency || !result[3]!=variable_latency))) begin
    repeat(recovery_ticks) tick();
    status=2; return;
  end
  if(hyperram128_mode && word_addr[22]) begin
    if(offset==CR0) active_cr0_upper=result;
    if(offset==CR1) active_cr1_upper=result;
  end else begin
    if(offset==CR0) active_cr0=result;
    if(offset==CR1) active_cr1=result;
  end
  repeat(recovery_ticks) tick();
endtask

task automatic hyperram_wake(output int unsigned status);
  import hyperram64_pkg::*;
  localparam time WAKE_PULSE=200ns;
  bit hybrid_sleep;
  hybrid_sleep=active_cr1[5];
  status=1;
  if(hyperram128_mode || (active_cr0[15] && !hybrid_sleep) || rst_n!==1) return;
  idle();
  fork begin
    fork
      begin
        if(hybrid_sleep) begin
          #(HS_ENTRY); tick(); cs_n=0;
          #(WAKE_PULSE); cs_n=1;
          #(HS_RECOVERY-WAKE_PULSE); tick();
          active_cr1[5]=0;
        end else begin
          #10us; tick(); cs_n=0;
          #200ns; tick(); cs_n=1;
          #150us; tick();
          active_cr0=RESET_CR0;
          active_cr1=RESET_CR1;
        end
        status=0;
      end
      wait(rst_n!==1);
    join_any
    disable fork;
  end join
  if(rst_n!==1) begin idle(); status=3; end
endtask

task automatic cs_budget(input bit rd,input time max_cs,inout int unsigned max_ck,
    output int unsigned status);
  status=1;
  if(max_cs) begin
    realtime start_edge,period_ns,cycles;
    // The CA and payload each use four reference ticks per CK.
    // Reserve one setup tick and all four final read sampling ticks.
    tick(); start_edge=$realtime; tick(); period_ns=$realtime-start_edge;
    if(period_ns<=0 || rst_n!==1) return;
    cycles=$floor((real'(max_cs)/period_ns-(rd?5.0:1.0)-clock_stop_ticks)/4.0);
    if(cycles<=worst_initial_and_stall_ck(rd,configured_latency_ceiling())) return;
    if(cycles<2147483647.0 && (!max_ck || cycles<max_ck)) max_ck=int'(cycles);
  end
  status=0;
endtask

task automatic configured_burst(input bit rd,input bit [32:0] start_byte,
    input bit linear,input int unsigned max_ck,recovery_ticks,input time max_cs,input bit high_byte_first,
    inout logic [7:0] bytes[$],input bit enables[$],
    output bit [31:0] effective[$],output int unsigned chunks[$],
    output int unsigned completed,status);
  int unsigned burst_mode,wrap;
  longint unsigned count;
  logic [15:0] cr0;
  status=1; completed=0; effective.delete(); chunks.delete();
  cr0=active_config0(start_byte[32:1]);
  if(active_cr1[5] || !cr0[15] || start_byte[32:1]>=hyperram64_pkg::device_words(hyperram128_mode) ||
     !bytes.size()) return;
  burst_mode=linear?0:(cr0[2]?1:2);
  wrap=hyperram64_pkg::wrap_of(cr0);
  count=(64'(bytes.size())+start_byte[0]+1)/2;
  if(span_word(start_byte>>1,count-1,burst_mode,wrap)>=hyperram64_pkg::device_words(hyperram128_mode)) return;
  cs_budget(rd,max_cs,max_ck,status);
  if(status) return;
  planned_burst(rd,start_byte,burst_mode,wrap,hyperram64_pkg::latency_of(cr0),
                !cr0[3],max_ck,recovery_ticks,high_byte_first,adaptive_latency,
                boundary_words,bytes,enables,effective,chunks,last_initial_ck,
                completed,status,hyperram128_mode);
endtask

// Each row starts a fresh CA and uses the selected die configuration.
task automatic strided_burst(input bit rd,input bit [32:0] start_byte,
    input int signed pitch,input int unsigned row_bytes,input bit linear,
    input int unsigned max_ck,recovery_ticks,input time max_cs,
    input bit high_byte_first,adapt,input int unsigned region_words,
    inout logic [7:0] bytes[$],input bit enables[$],
    output bit [31:0] effective[$],output int unsigned chunks[$],initial_cycles[$],
    output int unsigned row_offsets[$],output int unsigned completed,status);
  int unsigned rows,burst_mode,wrap,latency,rc;
  longint signed addr;
  bit variable_latency;
  logic [15:0] cr0;
  effective.delete(); chunks.delete(); initial_cycles.delete(); row_offsets.delete();
  status=1; completed=0;
  if(active_cr1[5] || !active_cr0[15] || !bytes.size() || !row_bytes) return;
  if(bytes.size()%row_bytes || (enables.size() && (rd || enables.size()!=bytes.size()))) return;
  rows=bytes.size()/row_bytes;
  if(rows>=32'h7fffffff) return;
  if(!rd) foreach(bytes[i])
    if((!enables.size() || enables[i]) && $isunknown(bytes[i])) return;
  latency=configured_latency_ceiling();
  variable_latency=!active_cr0[3];
  if(max_ck && max_ck<=worst_initial_and_stall_ck(rd,latency)) return;
  // Check both ends of every row before any write. Wrap windows divide capacity.
  addr=start_byte;
  for(int r=0;r<rows;r++) begin
    longint unsigned count;
    if(addr<0 || addr>=2*64'(hyperram64_pkg::device_words(hyperram128_mode))) return;
    cr0=active_config0(addr[32:1]);
    burst_mode=linear?0:(cr0[2]?1:2);
    wrap=hyperram64_pkg::wrap_of(cr0);
    count=(64'(row_bytes)+addr[0]+1)/2;
    if(span_word(addr>>1,count-1,burst_mode,wrap)>=hyperram64_pkg::device_words(hyperram128_mode)) return;
    addr+=longint'(pitch);
  end
  cs_budget(rd,max_cs,max_ck,rc);
  if(rc || rst_n!==1) return;
  addr=start_byte;
  row_offsets.push_back(0);
  for(int r=0;r<rows;r++) begin
    logic [7:0] buf_q[$];
    bit mask_q[$];
    bit [31:0] addresses[$];
    int unsigned sizes[$],cycles[$],done;
    cr0=active_config0(addr[32:1]);
    burst_mode=linear?0:(cr0[2]?1:2);
    wrap=hyperram64_pkg::wrap_of(cr0);
    for(int j=0;j<row_bytes;j++) begin
      buf_q.push_back(bytes[completed+j]);
      if(enables.size()) mask_q.push_back(enables[completed+j]);
    end
    planned_burst(rd,addr[32:0],burst_mode,wrap,latency,variable_latency,
                  max_ck,recovery_ticks,high_byte_first,adapt,region_words,
                  buf_q,mask_q,addresses,sizes,cycles,done,rc,hyperram128_mode);
    if(rd) for(int j=0;j<done;j++) bytes[completed+j]=buf_q[j];
    completed+=done;
    foreach(addresses[j]) effective.push_back(addresses[j]);
    foreach(sizes[j]) begin
      chunks.push_back(sizes[j]); initial_cycles.push_back(cycles[j]);
    end
    row_offsets.push_back(chunks.size());
    if(rc) begin status=rc; return; end
    addr+=longint'(pitch);
    if(r+1<rows) repeat(recovery_ticks) tick();
  end
  status=0;
endtask


// Execute an ordered list of independent HyperRAM64 spans on one grant.
int unsigned span_status[$];
task automatic span_list(input bit [32:0] starts[$],input int unsigned lengths[$],
    input bit reads[$],linear[$],input int unsigned max_ck,recovery_ticks,input time max_cs,
    input bit high_byte_first,adapt,input int unsigned region_words,
    inout logic [7:0] bytes[$],input bit enables[$],
    output bit [31:0] effective[$],output int unsigned chunks[$],initial_cycles[$],
    output int unsigned span_offsets[$],span_completed[$],output int unsigned completed,status,
    input int unsigned span_max_ck[$]={},span_region_words[$]={},
    input bit continue_on_latency_fault=0,continue_on_read_strobe_loss=0);
  int unsigned latency,wrap,read_cap,write_cap,rc,first_failure;
  longint unsigned offset;
  bit variable_latency,has_read,has_write;
  logic [15:0] cr0;
  effective.delete(); chunks.delete(); initial_cycles.delete();
  span_offsets.delete(); span_completed.delete(); span_status.delete();
  status=1; completed=0;
  if(active_cr1[5] || !active_cr0[15] || !starts.size() || !bytes.size() ||
     lengths.size()!=starts.size() || reads.size()!=starts.size() ||
     linear.size()!=starts.size() || (enables.size() && enables.size()!=bytes.size())) return;
  if((span_max_ck.size() && span_max_ck.size()!=starts.size()) ||
     (span_region_words.size() && span_region_words.size()!=starts.size())) return;
  foreach(span_region_words[i]) if($isunknown(span_region_words[i])) return;
  latency=configured_latency_ceiling();
  variable_latency=!active_cr0[3];
  foreach(reads[i]) begin
    longint unsigned minimum;
    minimum=worst_initial_and_stall_ck(reads[i],latency);
    if(max_ck && max_ck<=minimum) return;
    if(span_max_ck.size() &&
       ($isunknown(span_max_ck[i]) || (span_max_ck[i] && span_max_ck[i]<=minimum))) return;
  end
  offset=0; has_read=0; has_write=0;
  foreach(starts[i]) begin
    int unsigned mode;
    longint unsigned word_count;
    if(!lengths[i] || starts[i][32:1]>=hyperram64_pkg::device_words(hyperram128_mode) || offset+lengths[i]>bytes.size()) return;
    cr0=active_config0(starts[i][32:1]);
    mode=linear[i]?0:(cr0[2]?1:2);
    wrap=hyperram64_pkg::wrap_of(cr0);
    word_count=(64'(lengths[i])+starts[i][0]+1)/2;
    if(span_word(starts[i]>>1,word_count-1,mode,wrap)>=hyperram64_pkg::device_words(hyperram128_mode)) return;
    if(reads[i]) has_read=1;
    else begin
      has_write=1;
      for(int j=0;j<lengths[i];j++)
        if((!enables.size() || enables[offset+j]) && $isunknown(bytes[offset+j])) return;
    end
    offset+=lengths[i];
  end
  if(offset!=bytes.size() || rst_n!==1) return;
  read_cap=max_ck; write_cap=max_ck;
  if(has_read) begin
    cs_budget(1,max_cs,read_cap,rc);
    if(rc || rst_n!==1) return;
  end
  if(has_write) begin
    cs_budget(0,max_cs,write_cap,rc);
    if(rc || rst_n!==1) return;
  end
  offset=0;
  span_offsets.push_back(0); first_failure=0;
  foreach(starts[i]) begin
    logic [7:0] buf_q[$];
    bit mask_q[$];
    bit [31:0] addresses[$];
    int unsigned sizes[$],cycles[$],done,mode,cap,boundary;
    cr0=active_config0(starts[i][32:1]);
    mode=linear[i]?0:(cr0[2]?1:2);
    wrap=hyperram64_pkg::wrap_of(cr0);
    buf_q=bytes[offset:offset+lengths[i]-1];
    if(!reads[i] && enables.size()) mask_q=enables[offset:offset+lengths[i]-1];
    cap=reads[i]?read_cap:write_cap;
    if(span_max_ck.size() && span_max_ck[i] && (!cap || span_max_ck[i]<cap))
      cap=span_max_ck[i];
    boundary=span_region_words.size()?span_region_words[i]:region_words;
    planned_burst(reads[i],starts[i],mode,wrap,latency,variable_latency,
                  cap,recovery_ticks,high_byte_first,adapt,boundary,
                  buf_q,mask_q,addresses,sizes,cycles,done,rc,hyperram128_mode);
    if(reads[i]) for(int j=0;j<done;j++) bytes[offset+j]=buf_q[j];
    completed+=done;
    span_completed.push_back(done);
    foreach(addresses[j]) effective.push_back(addresses[j]);
    foreach(sizes[j]) begin
      chunks.push_back(sizes[j]); initial_cycles.push_back(cycles[j]);
    end
    span_offsets.push_back(chunks.size());
    span_status.push_back(rc);
    if(rc) begin
      if(rst_n!==1 || !((rc==4 && continue_on_latency_fault) ||
                      (rc==3 && reads[i] && continue_on_read_strobe_loss))) begin
        status=rc; return;
      end
      if(!first_failure) first_failure=rc;
    end
    offset+=lengths[i];
    if(i+1<starts.size()) repeat(recovery_ticks) tick();
  end
  status=first_failure;
endtask
