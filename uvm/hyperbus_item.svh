class hyperbus_item extends uvm_sequence_item;
  `uvm_object_utils(hyperbus_item)
  rand bit [47:0] ca;
  rand bit [15:0] data;
  rand bit [1:0] mask;
  rand bit [5:0] latency;
  logic [31:0] result;
  typedef enum {NO_FAULT,UNKNOWN_DATA} injection_e;
   injection_e inj=NO_FAULT;
   string exp_chk_id;
   bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int unsigned opt_ca_hi = 0;
  int unsigned opt_ca_lo = 0;
  int unsigned opt_latency = 6;
  int unsigned opt_variable_latency = 0;
  typedef enum {OK,ERROR,ABORTED_BY_RESET,TIMEOUT} completion_e;
  completion_e completion;
  time started,finished;
  constraint legal_request { latency inside {[3:63]}; ca[47:46]==0; ca[15:3]==0; }
  virtual function void do_copy(uvm_object rhs);
    hyperbus_item source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    inj=source.inj; exp_chk_id=source.exp_chk_id;
    ca=source.ca;
    data=source.data;
    mask=source.mask;
    latency=source.latency;
    result=source.result;
    aborted=source.aborted;
    extended_mode=source.extended_mode;
    words=source.words;
    masks=source.masks;
    responses=source.responses;
    status=source.status;
    opt_ca_hi=source.opt_ca_hi;
    opt_ca_lo=source.opt_ca_lo;
    opt_latency=source.opt_latency;
    opt_variable_latency=source.opt_variable_latency;
    completion=source.completion;
    started=source.started;
    finished=source.finished;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_item other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(extended_mode!=other.extended_mode) return 0;
    if(extended_mode) begin
      if(words!==other.words) return 0;
      if(masks!==other.masks) return 0;
      if(responses!==other.responses) return 0;
      if(opt_ca_hi!==other.opt_ca_hi) return 0;
      if(opt_ca_lo!==other.opt_ca_lo) return 0;
      if(opt_latency!==other.opt_latency) return 0;
      if(opt_variable_latency!==other.opt_variable_latency) return 0;
    end else begin
      if(ca!==other.ca) return 0;
      if(data!==other.data) return 0;
      if(mask!==other.mask) return 0;
      if(latency!==other.latency) return 0;
      if(result!==other.result) return 0;
    end
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="hyperbus_item";
    text={text,$sformatf(" ca=%0h",ca)};
    text={text,$sformatf(" data=%0h",data)};
    text={text,$sformatf(" mask=%0h",mask)};
    text={text,$sformatf(" latency=%0h",latency)};
    text={text,$sformatf(" result=%0h",result)};
    text={text,$sformatf(" aborted=%0h",aborted)};
    text={text,$sformatf(" extended_mode=%0h",extended_mode)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    foreach(masks[i]) text={text,$sformatf(" masks[%0d]=%0h",i,masks[i])};
    foreach(responses[i]) text={text,$sformatf(" responses[%0d]=%0h",i,responses[i])};
    text={text,$sformatf(" status=%0h",status)};
    text={text,$sformatf(" opt_ca_hi=%0h",opt_ca_hi)};
    text={text,$sformatf(" opt_ca_lo=%0h",opt_ca_lo)};
    text={text,$sformatf(" opt_latency=%0h",opt_latency)};
    text={text,$sformatf(" opt_variable_latency=%0h",opt_variable_latency)};
    text={text,$sformatf(" completion=%0h",completion)};
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("ca",ca,$bits(ca),UVM_HEX);
    recorder.record_field("data",data,$bits(data),UVM_HEX);
    recorder.record_field("mask",mask,$bits(mask),UVM_HEX);
    recorder.record_field("latency",latency,$bits(latency),UVM_HEX);
    recorder.record_field("result",result,$bits(result),UVM_HEX);
    recorder.record_field("aborted",aborted,$bits(aborted),UVM_HEX);
    recorder.record_field("extended_mode",extended_mode,$bits(extended_mode),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    foreach(masks[i]) recorder.record_field($sformatf("masks[%0d]",i),masks[i],$bits(masks[i]),UVM_HEX);
    foreach(responses[i]) recorder.record_field($sformatf("responses[%0d]",i),responses[i],$bits(responses[i]),UVM_HEX);
    recorder.record_field("status",status,$bits(status),UVM_HEX);
    recorder.record_field("opt_ca_hi",opt_ca_hi,$bits(opt_ca_hi),UVM_HEX);
    recorder.record_field("opt_ca_lo",opt_ca_lo,$bits(opt_ca_lo),UVM_HEX);
    recorder.record_field("opt_latency",opt_latency,$bits(opt_latency),UVM_HEX);
    recorder.record_field("opt_variable_latency",opt_variable_latency,$bits(opt_variable_latency),UVM_HEX);
    recorder.record_field("completion",completion,$bits(completion),UVM_HEX);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
  endfunction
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
