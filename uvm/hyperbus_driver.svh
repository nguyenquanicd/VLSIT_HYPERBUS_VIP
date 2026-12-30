// item_done releases the completed, reset-aborted or timed-out request.
class hyperbus_driver extends uvm_driver #(hyperbus_item);
  `uvm_component_utils(hyperbus_driver)
  hyperbus_cfg cfg;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function void pre_drive(hyperbus_item item);
  endfunction
  virtual function void post_drive(hyperbus_item item);
  endfunction
  task run_phase(uvm_phase phase);
    hyperbus_service_item service;
    realtime saved_delay;
    bit done,reset_seen,saved_mode;
    realtime saved_lanes[8];
    cfg.vif.idle();
    forever begin
      seq_item_port.get_next_item(req);
      done=0; reset_seen=0; req.started=$time; req.aborted=0;
      req.result='0;
      req.status=0;
      req.responses.delete();
      pre_drive(req);
      saved_delay=cfg.vif.sample_delay_ns;
      saved_mode=cfg.vif.use_lane_delays; saved_lanes=cfg.vif.lane_delay_ns;
      fork
        begin
          do cfg.vif.tick(); while(cfg.vif.rst_n!==1);
          fork
            begin
              if(req.inj!=hyperbus_item::NO_FAULT) begin
                cfg.vif.idle();
                req.exp_chk_id=hyperbus_chk_pkg::CHECK_ID;
                cfg.vif.cs_n=0; cfg.vif.dq_oe=1; cfg.vif.dq_out='x;
                cfg.vif.tick();
                cfg.vif.idle();
              end else if($cast(service,req)) service.execute(cfg.vif);
              else if(req.extended_mode)
                cfg.vif.transfer_block(req.opt_ca_hi, req.opt_ca_lo, req.opt_latency, req.opt_variable_latency,
                                       req.words,req.masks,req.responses,req.status);
              else cfg.vif.transfer(req.ca, req.data, req.mask, req.latency, req.result);
              done=1;
            end
            begin wait(cfg.vif.rst_n!==1); reset_seen=1; end
          join_any
          disable fork;
        end
        repeat(cfg.max_cycles) cfg.vif.sample_edge();
      join_any
      disable fork;
      req.finished=$time;
      req.aborted=!done;
      if(!done) req.completion=reset_seen?hyperbus_item::ABORTED_BY_RESET:hyperbus_item::TIMEOUT;
      else req.completion=req.status?hyperbus_item::ERROR:hyperbus_item::OK;
      if(!done) begin
        req.status=4;
        cfg.vif.sample_delay_ns=saved_delay;
        cfg.vif.use_lane_delays=saved_mode; cfg.vif.lane_delay_ns=saved_lanes;
        cfg.vif.idle();
        if(!reset_seen) `uvm_error("TIMEOUT","Transaction watchdog expired")
      end
      post_drive(req);
      seq_item_port.item_done();
    end
  endtask
endclass
