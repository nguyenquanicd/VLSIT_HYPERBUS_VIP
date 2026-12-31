// SPDX-License-Identifier: Apache-2.0
class hyperbus_responder extends uvm_component;
  `uvm_component_utils(hyperbus_responder)
  virtual hyperbus_responder_if vif;
  uvm_analysis_port #(hyperbus_responder_pkg::packet) observed;
  function new(string name,uvm_component parent);
    super.new(name,parent);
    observed=new("observed",this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db #(virtual hyperbus_responder_if)::get(this,"","vif",vif))
      `uvm_fatal("VIF","Missing hyperbus_responder_if")
  endfunction
  task post(hyperbus_responder_pkg::packet response);
    hyperbus_responder_pkg::packet snapshot;
    if(response==null) `uvm_fatal("REPLY","Null policy packet")
    snapshot=new response;
    vif.replies.put(snapshot);
  endtask
  function void post_key(input bit [63:0] k,input hyperbus_responder_pkg::packet response);
    vif.post_key(k,response);
  endfunction
  function bit queue_rwds(input logic extra[$]);
    return vif.queue_rwds(extra);
  endfunction
  function int unsigned pending_rwds();
    return vif.pending_rwds();
  endfunction
  task run_phase(uvm_phase phase);
    hyperbus_responder_pkg::packet p;
    fork
      vif.serve();
      forever begin
        vif.requests.get(p);
        observed.write(p);
      end
    join
  endtask
endclass
