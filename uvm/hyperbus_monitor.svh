class hyperbus_monitor extends uvm_monitor;
  `uvm_component_utils(hyperbus_monitor)
  hyperbus_cfg cfg;
  uvm_analysis_port #(hyperbus_sample) samples;
  function new(string name,uvm_component parent);
    super.new(name,parent); samples=new("samples",this);
  endfunction
  task run_phase(uvm_phase phase);
    hyperbus_sample pkt;
    forever begin
      @(cfg.vif.mon);
      if(cfg.vif.mon.rst_n!==1) continue;
      pkt=hyperbus_sample::type_id::create("pkt");
      pkt.stamp=$time;
      pkt.cs_n=cfg.vif.mon.cs_n;
      pkt.ck=cfg.vif.mon.ck;
      pkt.dq_out=cfg.vif.mon.dq_out;
      pkt.dq_oe=cfg.vif.mon.dq_oe;
      pkt.rwds_out=cfg.vif.mon.rwds_out;
      pkt.rwds_oe=cfg.vif.mon.rwds_oe;
      pkt.dq_in=cfg.vif.mon.dq_in;
      pkt.rwds_in=cfg.vif.mon.rwds_in;
      samples.write(pkt);
    end
  endtask
endclass
