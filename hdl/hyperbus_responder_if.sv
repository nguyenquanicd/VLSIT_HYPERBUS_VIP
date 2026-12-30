// SPDX-License-Identifier: Apache-2.0
package hyperbus_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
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
  typedef bit [63:0] policy_key_t;
  packet by_key[policy_key_t][$];
  function automatic void post_key(input policy_key_t k,input packet response);
    packet snapshot;
    if(response==null) $fatal(1,"Null response policy");
    snapshot=new response;
    by_key[k].push_back(snapshot);
  endfunction
  function automatic bit take_key(input policy_key_t k,output packet response);
    if(!by_key.exists(k)) return 0;
    response=by_key[k].pop_front();
    if(!by_key[k].size()) by_key.delete(k);
    return 1;
  endfunction
  bit flush_on_reset=0;
  int unsigned reset_epoch=0;
  task automatic next_reply(output packet p);
    if(blocking_reply) replies.get(p);
    else if(!replies.try_get(p)) p=new();
  endtask

  int unsigned latency=6,refresh_interval=0,accesses=0;
  bit fixed_latency;
  realtime skew_ns=0.1;
  bit mapped=0,hybrid=0;
  int unsigned wrap_words=16;
  int unsigned max_ck=0;
  int unsigned boundary_words;
  function automatic bit crosses_region(input longint unsigned base,addr);
    if(!boundary_words) return 0;
    return base/boundary_words!=addr/boundary_words;
  endfunction
  time max_cs=0;
  logic [15:0] mem_words[bit[31:0]],reg_words[bit[31:0]];
  logic [15:0] fill_value='1;
  import hyperram64_pkg::*;
  bit hyperram64,deep_sleep,array_invalid;
  realtime nominal_refresh_ns=4000.0,next_refresh_ns,entry_ns,ready_ns;
  logic [15:0] id_word0=16'h0c81,id_word1=0;

  function automatic void update_cr0(logic [15:0] value);
    reg_words[CR0]=value;
    fixed_latency=value[3]; latency=latency_of(value);
    hybrid=!value[2]; wrap_words=wrap_of(value);
    if(!value[15]) begin
      deep_sleep=1; entry_ns=$realtime;
      mem_words.delete(); array_invalid=1;
    end
  endfunction
  function automatic void reset_registers();
    deep_sleep=0; ready_ns=0;
    reg_words[ID0]=id_word0; reg_words[ID1]=id_word1;
    update_cr0(RESET_CR0); reg_words[CR1]=RESET_CR1;
    next_refresh_ns=$realtime+nominal_refresh_ns;
  endfunction
  function automatic bit configure_hyperram64(input realtime refresh_period_ns=4000.0);
    if(running || refresh_period_ns<=0) return 0;
    hyperram64=1; mapped=1; nominal_refresh_ns=refresh_period_ns;
    reset_registers(); return 1;
  endfunction
  function automatic bit[31:0] address_at(input packet q,input int unsigned index);
    bit [31:0] base;
    base=q.address;
    if(hyperram64 && q.meta[1]) return base;
    if(q.meta[0] || q.meta[1]) return base+index;
    if(!wrap_words) $fatal(1,"HyperBus wrap length");
    if(hybrid && index>=wrap_words) return base-base%wrap_words+index;
    return base-base%wrap_words+(base%wrap_words+index)%wrap_words;
  endfunction
  function automatic logic[15:0] mapped_value(input bit reg_space,input bit[31:0] addr);
    if(reg_space) return reg_words.exists(addr)?reg_words[addr]:fill_value;
    return mem_words.exists(addr)?mem_words[addr]:(array_invalid?16'hxxxx:fill_value);
  endfunction
  function automatic bit [47:0] encode_ca(input bit rd,reg_space,linear,input bit [31:0] word_address);
    return {rd,reg_space,linear,word_address[31:3],13'b0,word_address[2:0]};
  endfunction

  task automatic idle();
    dq_oe=0; rwds_oe=0; dq_out=0; rwds_out=0;
  endtask

  task automatic respond();
    packet q,r;
    int unsigned edge_count;
    time selected_at;
    bit ca_done,half_word;
    wait(cs_n===0); selected_at=$time; q=new(); edge_count=0;
    if(hyperram64 && (deep_sleep || $realtime<ready_ns)) begin
      realtime low_start;
      low_start=$realtime;
      @(posedge cs_n);
      if(deep_sleep && low_start-entry_ns>=10000.0 && $realtime-low_start>=200.0) begin
        reset_registers(); ready_ns=$realtime+150000.0;
        next_refresh_ns=ready_ns+nominal_refresh_ns; q.code[6]=1;
      end else q.code[7]=1;
      notify_request(q); return;
    end
    if(!(wrap_words inside {8,16,32,64}) || latency<3 || skew_ns<0)
      $fatal(1,"HyperBus timing or wrap length");
    if(mapped) begin

      r=new();
    end else next_reply(r);
    fork
      begin
        logic [47:0] ca;
        int cycles;
        bit extra;
        extra=fixed_latency || r.code[0] || (refresh_interval!=0 && ++accesses%refresh_interval==0);
        if(hyperram64 && $realtime>=next_refresh_ns) begin
          extra=1;
          next_refresh_ns=$realtime+refresh_ns(reg_words[CR1],nominal_refresh_ns);
        end
        rwds_oe=1; rwds_out=extra;
        for(int i=5;i>=0;i--) begin @(ck); ca[8*i+:8]=dq_in; end
        ca_done=1;
        q.write=!ca[47]; q.address={ca[44:16],ca[2:0]}; q.meta=ca[47:45];
        if($isunknown(ca)) begin q.code[1]=1; wait(1'b0); end
        if(hyperram64 && (ca[15:3]!=0 ||
            (ca[46] && (!(q.address inside {ID0,ID1,CR0,CR1}) || (q.write && !ca[45]))) ||
            (!ca[46] && q.address>=64'h400000))) begin
          q.code[5]=1; wait(1'b0);
        end
        if(!mapped && !q.write) begin
          packet match;
          if(take_key({ca[46],q.address[31:0]},match)) r=match;
        end
        rwds_oe=0; rwds_out=0;
        cycles=(ca[46] && q.write)?0:latency*(extra?2:1)-3;
        q.delay_cycles=cycles+3;
        repeat(2*cycles) @(ck);
        if(q.write) begin
          forever begin
            logic [15:0] v;
            logic [1:0] m;
            @(ck);
            if(!ca[46] && crosses_region(q.address,address_at(q,q.data.size()))) begin
              q.code[8]=1; wait(1'b0);
            end
            half_word=1; v[15:8]=dq_in; m[1]=rwds_in;
            @(ck); half_word=0; v[7:0]=dq_in; m[0]=rwds_in;
            if(ca[46]) m=0;
            else if($isunknown(m)) q.code[3]=1;
            q.side.push_back(address_at(q,q.data.size()));
            if(mapped && !(hyperram64 && ca[46])) begin
              bit [31:0] addr;
              logic [15:0] merged;
              addr=address_at(q,q.data.size());
              if(hyperram64 && addr>='h400000) begin q.code[5]=1; wait(1'b0); end
              merged=mapped_value(ca[46],addr);
              for(int k=0;k<2;k++) if(m[k]===0) merged[8*k+:8]=v[8*k+:8];
              if(ca[46]) reg_words[addr]=merged; else mem_words[addr]=merged;
            end
            q.data.push_back(v); q.mask.push_back(m);
          end
        end else begin
          dq_oe=1; rwds_oe=1;
          while(mapped || q.data.size()<r.data.size()) begin
            logic [15:0] word_value;
            bit [31:0] addr;
            addr=address_at(q,q.data.size());
            // Wait for a real data edge before flagging a speculative
            // next word. CS may rise immediately after the last legal word.
            if(!ca[46] && crosses_region(q.address,addr)) begin
              @(ck); q.code[8]=1; wait(1'b0);
            end
            if(hyperram64 && !ca[46] && addr>='h400000) begin
              @(ck); q.code[5]=1; wait(1'b0);
            end
            if(mapped) word_value=mapped_value(ca[46],addr);
            else word_value=r.data[q.data.size()][15:0];
            for(int j=1;j>=0;j--) begin
              @(ck); #(skew_ns); half_word=j[0];
              dq_out=word_value[8*j+:8]; rwds_out=!rwds_out;
            end
            q.data.push_back(word_value); q.side.push_back(addr);
          end
          // Script exhausted. No more strobes may be fabricated.
          forever begin @(ck); q.code[4]=1; end
        end
      end
      forever begin
        @(ck); edge_count++;
        if(max_ck && 64'(edge_count)>2*64'(max_ck)) q.code[2]=1;
      end
      @(posedge cs_n);
    join_any
    disable fork;
    q.count=q.data.size();
    if(max_cs && $time-selected_at>max_cs) q.code[2]=1;
    if(!ca_done || half_word || !q.count || (q.meta[1] && q.write && q.count!=1))
      q.code[1]=1;
    // A malformed multiword write must never partially reconfigure the link.
    if(hyperram64 && q.meta[1] && q.write && !q.code) begin
      if(!valid_write(q.address,q.data[0][15:0])) q.code[5]=1;
      else if(q.address==CR0) update_cr0(q.data[0][15:0]);
      else begin
        reg_words[CR1]=q.data[0][15:0];
        next_refresh_ns=$realtime+refresh_ns(reg_words[CR1],nominal_refresh_ns);
      end
    end
    idle(); notify_request(q);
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
      if(hyperram64) begin
        bit recovering;
        recovering=deep_sleep || $realtime<ready_ns;
        reset_registers();
        if(recovering) ready_ns=$realtime+150000.0;
      end
      reset_epoch++;
      if(flush_on_reset) discard_queued();
    end
  endtask

  longint unsigned last_ticket=0;
  task automatic notify_request(input packet q,input bit reactive=0);
    packet snapshot;
    last_ticket++;
    q.ticket=last_ticket; q.epoch=reset_epoch;
    q.needs_reply=reactive;
    snapshot=new q;

    requests.put(snapshot);
  endtask
  function automatic void discard_queued();
    packet old;
    by_key.delete();
    while(requests.try_get(old)) begin end
    while(replies.try_get(old)) begin end

  endfunction
endinterface
