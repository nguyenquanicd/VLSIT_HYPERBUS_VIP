// SPDX-License-Identifier: Apache-2.0
package hyperram64_pkg;
  timeunit 1ns; timeprecision 1ps;
  // Register word addresses in the existing HyperBus CA encoding.
  localparam bit [31:0] ID0=0,ID1=1,CR0='h800,CR1='h801;
  localparam int unsigned DIE_WORDS=32'h00400000;
  localparam bit [31:0] UPPER_DIE=32'h00400000;

  function automatic int unsigned device_words(input bit stacked);
    return stacked?2*DIE_WORDS:DIE_WORDS;
  endfunction

  function automatic bit [31:0] register_offset(input bit [31:0] addr,input bit stacked);
    return stacked?(addr & ~UPPER_DIE):addr;
  endfunction

  function automatic bit valid_register(input bit [31:0] addr,input bit stacked);
    return register_offset(addr,stacked) inside {ID0,ID1,CR0,CR1};
  endfunction

  localparam bit [15:0] RESET_CR0=16'h8f1f,RESET_CR1=16'h0002;
  localparam time HS_ENTRY=3us,HS_MIN_PULSE=60ns,HS_MAX_PULSE=3us,HS_RECOVERY=100us;

  function automatic bit valid_hs_wake(input realtime since_entry,pulse);
    return since_entry>=HS_ENTRY && pulse>=HS_MIN_PULSE && pulse<=HS_MAX_PULSE;
  endfunction
  function automatic int unsigned latency_of(input logic [15:0] value);
    case(value[7:4])
      0:return 5;
      1:return 6;
      14:return 3;
      15:return 4;
      default:return 0;
    endcase
  endfunction
  function automatic int unsigned wrap_of(input logic [15:0] value);
    case(value[1:0])
      0:return 64;
      1:return 32;
      2:return 8;
      default:return 16;
    endcase
  endfunction
  function automatic bit valid_write(input bit [31:0] addr,input logic [15:0] value,
                                     input bit stacked=0);
    if($isunknown(value)) return 0;
    case(register_offset(addr,stacked))
      CR0:return value[11:8]==4'hf && latency_of(value)!=0 && (!stacked || (value[15] && value[3]));
      CR1:return !(value & (stacked ? 16'hfffc : 16'hffc0));
      default:return 0;
    endcase
  endfunction
  function automatic int unsigned pasr_size(input bit [2:0] selection,input int unsigned total);
    if(selection==3'b100) return 0;
    return total >> selection[1:0];
  endfunction

  function automatic int unsigned pasr_first(input bit [2:0] selection,input int unsigned total);
    if(!selection[2] || selection==3'b100) return 0;
    return total-pasr_size(selection,total);
  endfunction

  function automatic realtime refresh_ns(input logic [15:0] value,input realtime nominal);
    case(value[1:0])
      0:return 2.0*nominal;
      1:return 4.0*nominal;
      2:return nominal;
      default:return 1.5*nominal;
    endcase
  endfunction
endpackage

package hyperbus_memory_pkg;
  timeunit 1ns; timeprecision 1ps;
  typedef struct packed {
    bit [31:0] low,high;
    bit readable,writable,defer_writes;
  } memory_window_t;
  typedef memory_window_t memory_windows_t[$];

  function automatic bit valid_window(const ref memory_windows_t windows,input logic [31:0] low,high);
    if($isunknown({low,high}) || low>high) return 0;
    foreach(windows[i])
      if(low<=windows[i].high && high>=windows[i].low) return 0;
    return 1;
  endfunction

  function automatic int find_window(const ref memory_windows_t windows,input longint unsigned word_address);
    foreach(windows[i])
      if(word_address>=windows[i].low && word_address<=windows[i].high) return i;
    return -1;
  endfunction

  function automatic int unsigned window_error(const ref memory_windows_t windows,
      input longint unsigned first,word_address,input bit wr);
    int index;
    if(!windows.size()) return 0;
    index=find_window(windows,first);
    if(index<0) return 11;
    if(wr?!windows[index].writable:!windows[index].readable) return 11;
    if(word_address<windows[index].low || word_address>windows[index].high) return 8;
    return 0;
  endfunction
endpackage

package hyperflash_id_pkg;
  typedef struct packed {
    bit active;
    bit [1:0] unlock_step;
    bit [31:0] sector_base;
  } id_cfi_state_t;

  localparam bit [31:0] UNLOCK_FIRST=32'h555, UNLOCK_SECOND=32'h2aa;

  function automatic bit apply_id_cfi_command(ref id_cfi_state_t state,
      input bit [31:0] address,input logic [7:0] command,input int unsigned sector_words);
    bit first_address,second_address,id_select;
    first_address=address[10:0]==UNLOCK_FIRST[10:0];
    second_address=address[10:0]==UNLOCK_SECOND[10:0];
    if(command inside {8'hf0,8'hff}) begin
      state='0;
      return 1;
    end
    id_select=!state.active && state.unlock_step==2 && command===8'h90;
    if(first_address && (command===8'h98 || id_select)) begin
      state.active=1;
      state.unlock_step=0;
      state.sector_base=address-address%sector_words;
      return 1;
    end
    if(!state.active && first_address && command===8'haa) begin
      state.unlock_step=1;
      return 1;
    end
    if(!state.active && second_address && command===8'h55 && state.unlock_step==1) begin
      state.unlock_step=2;
      return 1;
    end
    state.unlock_step=0;
    return 0;
  endfunction
endpackage

interface hyperbus_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic cs_n;
  logic ck;
  logic [7:0] dq_out;
  logic dq_oe;
  logic rwds_out;
  logic rwds_oe;
  wire [7:0] dq_in;
  wire rwds_in;
  modport peer(input cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, output dq_in, rwds_in);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask

  task automatic idle();
    cs_n=1; ck='0; dq_out='0; dq_oe='0; rwds_out='0; rwds_oe='0;
  endtask
  task automatic transfer(
    input bit [47:0] ca,
    input bit [15:0] data,
    input bit [1:0] mask,
    input bit [5:0] latency,
    output logic [31:0] result);
    result='0;
    if(ca[47:46]!=0 || latency<3) $fatal(1,"Expected memory write and latency >=3");
    cs_n=0; dq_oe=1; tick();
    for(int i=5;i>=0;i--) begin dq_out=ca[i*8+:8]; tick(); ck=!ck; tick(); end
    dq_oe=0;
    repeat(2*(int'(latency)-3)) begin tick(); ck=!ck; tick(); end
    dq_oe=1; rwds_oe=1;
    for(int i=1;i>=0;i--) begin
      dq_out=data[i*8+:8]; rwds_out=mask[i]; tick(); ck=!ck; tick();
    end
    cs_n=1; dq_oe=0; rwds_oe=0; tick();
  endtask
  clocking mon @(posedge clk);
    default input #1step;
    input rst_n, cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, dq_in, rwds_in;
  endclocking
  hyperbus_checker u_checker (.*);
  `include "hyperbus_block.svh"
endinterface
