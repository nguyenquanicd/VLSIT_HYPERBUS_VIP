class hyperbus_coverage extends uvm_subscriber #(hyperbus_sample);
  `uvm_component_utils(hyperbus_coverage)
  covergroup pin_cg with function sample(logic drive_bit, logic sense_bit);
    option.per_instance=1;
    drive_cp: coverpoint drive_bit;
    sense_cp: coverpoint sense_bit;
    pair: cross drive_cp,sense_cp;
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent); pin_cg=new;
  endfunction
  function void write(hyperbus_sample t);
    pin_cg.sample(t.cs_n,t.dq_in[0]);
  endfunction
endclass

class hyperbus_transfer_coverage extends uvm_subscriber #(hyperbus_transfer);
  `uvm_component_utils(hyperbus_transfer_coverage)
  typedef hyperbus_transfer item_t;
  // COV-HYPERBUS-OUTCOME
  covergroup outcomes with function sample(bit aborted,bit malformed);
    option.per_instance=1;
    reset_abort: coverpoint aborted;
    invalid_frame: coverpoint malformed;
  endgroup
  // COV-HYPERBUS-MODES
  covergroup modes with function sample(item_t x,int unsigned n);
    option.per_instance=1;
    span: coverpoint n {
      bins zero={0}; bins single={1}; bins short_block={[2:4]};
      bins medium_block={[5:16]}; bins long_block={[17:$]};
    }
    cp_write_en: coverpoint x.write_en { option.auto_bin_max=16; }
    cp_register_space: coverpoint x.register_space { option.auto_bin_max=16; }
    cp_linear: coverpoint x.linear { option.auto_bin_max=16; }
    cp_extra_latency: coverpoint x.extra_latency { option.auto_bin_max=16; }
    by_length: cross cp_write_en,span;
    by_register_space: cross cp_write_en,cp_register_space;
    by_linear: cross cp_write_en,cp_linear;
    by_extra_latency: cross cp_write_en,cp_extra_latency;
  endgroup
  covergroup beats with function sample(logic [1:0] value);
    option.per_instance=1;
    byte_mask: coverpoint value { option.auto_bin_max=4; }
  endgroup
  function new(string name,uvm_component parent);
    super.new(name,parent);
    outcomes=new();
    modes=new();
    beats=new();
  endfunction
  virtual function void write(item_t t);
    outcomes.sample(t.aborted_by_reset,t.malformed);
    if(t.aborted_by_reset || t.malformed) return;
    modes.sample(t,t.words.size());
    foreach(t.masks[i]) beats.sample(t.masks[i]);
  endfunction
endclass
