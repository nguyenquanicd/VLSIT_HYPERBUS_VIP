class hyperbus_item extends uvm_sequence_item;
  `uvm_object_utils(hyperbus_item)
  rand bit [47:0] ca;
  rand bit [15:0] data;
  rand bit [1:0] mask;
  rand bit [5:0] latency;
  logic [31:0] result;
  bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_ca_hi = 0;
  int unsigned opt_ca_lo = 0;
  int unsigned opt_latency = 6;
  int unsigned opt_variable_latency = 0;
  function new(string name="hyperbus_item");
    super.new(name);
    latency=6; data=123;
  endfunction
endclass

class hyperbus_sample extends uvm_sequence_item;
  `uvm_object_utils(hyperbus_sample)
  logic cs_n;
  logic ck;
  logic [7:0] dq_out;
  logic dq_oe;
  logic rwds_out;
  logic rwds_oe;
  logic [7:0] dq_in;
  logic rwds_in;
  time stamp;
  function new(string name="hyperbus_sample"); super.new(name); endfunction
endclass
