// SPDX-License-Identifier: Apache-2.0
package hyperbus_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    bit [63:0] address;
    bit [31:0] id,meta,code;
    bit write;
    int unsigned delay_cycles,count;
    logic [31:0] data[$],mask[$],side[$];
    function logic [31:0] word(int unsigned i);
      return i<data.size()?data[i]:0;
    endfunction
    function logic [31:0] strobe(int unsigned i);
      return i<mask.size()?mask[i]:'1;
    endfunction
    function logic [31:0] aux(int unsigned i);
      return i<side.size()?side[i]:0;
    endfunction
  endclass
endpackage

interface hyperbus_responder_if  (
  input logic clk,rst_n,
  input logic cs_n,ck,input logic [7:0] dq_in,input logic rwds_in,
  output logic [7:0] dq_out,output logic dq_oe,rwds_out,rwds_oe
);
  timeunit 1ns; timeprecision 1ps;
  import hyperbus_responder_pkg::*;
  mailbox #(packet) requests=new();
  mailbox #(packet) replies=new();
  bit blocking_reply=0;
  bit running=0;
  int unsigned reset_epoch=0;
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  int unsigned latency=6,refresh_interval=0,accesses=0;
  bit fixed_latency;
  realtime skew_ns=0.1;
  function automatic bit [47:0] encode_ca(input bit rd,reg_space,linear,input bit [31:0] word_address);
    return {rd,reg_space,linear,word_address[31:3],13'b0,word_address[2:0]};
  endfunction

  task automatic idle();
    dq_oe=0; rwds_oe=0; dq_out=0; rwds_out=0;
  endtask

  task automatic respond();
    packet q,r;
    wait(cs_n===0); q=new(); next_reply(r);
    fork
      begin
        logic [47:0] ca;
        int cycles;
        bit extra;
        extra=fixed_latency || r.code[0] || (refresh_interval!=0 && ++accesses%refresh_interval==0);
        rwds_oe=1; rwds_out=extra;
        for(int i=5;i>=0;i--) begin @(ck); ca[8*i+:8]=dq_in; end
        q.write=!ca[47]; q.address={ca[44:16],ca[2:0]}; q.meta=ca[47:45];
        rwds_oe=0; rwds_out=0;
        cycles=(ca[46] && q.write)?0:latency*(extra?2:1)-3;
        repeat(2*cycles) @(ck);
        if(q.write) begin
          forever begin
            logic [15:0] v;
            logic [1:0] m;
            @(ck); v[15:8]=dq_in; m[1]=rwds_in;
            @(ck); v[7:0]=dq_in; m[0]=rwds_in;
            q.data.push_back(v); q.mask.push_back(m);
          end
        end else begin
          dq_oe=1; rwds_oe=1;
          foreach(r.data[i]) for(int j=1;j>=0;j--) begin
            @(ck); #(skew_ns); dq_out=r.data[i][8*j+:8]; rwds_out=!rwds_out;
          end
          @(posedge cs_n);
        end
      end
      @(posedge cs_n);
    join_any
    disable fork;
    idle(); requests.put(q);
  endtask

  task automatic serve();
    if(running) $fatal(1,"Responder already active");
    running=1;
    idle();
    forever begin
      wait(rst_n===1);
      fork
        begin forever respond(); end
        wait(rst_n!==1);
      join_any
      disable fork;
      idle();
      reset_epoch++;
    end
  endtask
endinterface
