// SPDX-License-Identifier: Apache-2.0
class hyperbus_block_seq extends uvm_sequence #(hyperbus_item);
  `uvm_object_utils(hyperbus_block_seq)
  hyperbus_cfg cfg;
  hyperbus_item last_item;
  rand int unsigned count;
  rand bit [31:0] payload[];
  constraint shape { payload.size()==count; }
  bit prepared;

  rand bit [31:0] address;
  rand bit rd,reg_space,linear,variable_delay;
  rand int unsigned latency;
  constraint legal {
    count inside {[1:64]}; latency inside {[3:16]}; reg_space -> count==1;
  }

  function new(string name="hyperbus_block_seq");
    super.new(name);
  endfunction
  function void post_randomize();
    prepared=1;
  endfunction
  virtual function void configure_item(hyperbus_item q);
    logic [47:0] ca;
    ca={rd,reg_space,linear,address[31:3],13'b0,address[2:0]};
    q.opt_ca_hi=ca[47:32]; q.opt_ca_lo=ca[31:0];
    q.opt_latency=latency; q.opt_variable_latency=variable_delay;
    foreach(q.words[k]) q.words[k]&=16'hffff;
  endfunction
  virtual task body();
    hyperbus_item q;
    if(!uvm_config_db #(hyperbus_cfg)::get(get_sequencer(),"","cfg",cfg))
      `uvm_fatal("HYPERBUS_SEQ","Missing sequencer configuration")
    if(!prepared) begin
      if(!this.randomize()) `uvm_fatal("HYPERBUS_SEQ","Inconsistent constraints")
    end
    prepared=0;
    q=hyperbus_item::type_id::create("block");
    start_item(q);
    q.extended_mode=1;
    foreach(payload[k]) q.words.push_back(payload[k]);
    configure_item(q);
    finish_item(q);
    last_item=q;
  endtask
endclass

class hyperbus_read_seq extends hyperbus_block_seq;
  `uvm_object_utils(hyperbus_read_seq)
  constraint variant { rd==1; }
  function new(string name="hyperbus_read_seq");
    super.new(name);
  endfunction
endclass

class hyperbus_write_seq extends hyperbus_block_seq;
  `uvm_object_utils(hyperbus_write_seq)
  constraint variant { rd==0; }
  function new(string name="hyperbus_write_seq");
    super.new(name);
  endfunction
endclass

class hyperbus_register_seq extends hyperbus_block_seq;
  `uvm_object_utils(hyperbus_register_seq)
  constraint variant { reg_space==1; }
  function new(string name="hyperbus_register_seq");
    super.new(name);
  endfunction
endclass

class hyperbus_wrapped_seq extends hyperbus_block_seq;
  `uvm_object_utils(hyperbus_wrapped_seq)
  constraint variant { reg_space==0; linear==0; }
  function new(string name="hyperbus_wrapped_seq");
    super.new(name);
  endfunction
endclass

class hyperbus_linear_seq extends hyperbus_block_seq;
  `uvm_object_utils(hyperbus_linear_seq)
  constraint variant { reg_space==0; linear==1; }
  function new(string name="hyperbus_linear_seq");
    super.new(name);
  endfunction
endclass

class hyperbus_error_seq extends uvm_sequence #(hyperbus_item);
  `uvm_object_utils(hyperbus_error_seq)
  hyperbus_item last_item;
  function new(string name="hyperbus_error_seq");
    super.new(name);
  endfunction
  virtual task body();
    last_item=hyperbus_item::type_id::create("fault");
    start_item(last_item);
    last_item.inj=hyperbus_item::UNKNOWN_DATA;
    last_item.exp_chk_id=hyperbus_chk_pkg::CHECK_ID;
    finish_item(last_item);
  endtask
endclass
