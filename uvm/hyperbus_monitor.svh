// SPDX-License-Identifier: Apache-2.0
// New object per observation. No dependency on the driver or sequence item.
class hyperbus_transfer extends uvm_sequence_item;
  time started,finished;
  bit aborted_by_reset,malformed;
  longint unsigned start_cycle;
  logic [31:0] words[$];
  logic [47:0] ca;
  logic [31:0] address;
  logic write_en;
  logic register_space;
  logic linear;
  logic extra_latency;
  logic [1:0] masks[$];
  logic [31:0] effective[$];
  int unsigned ck_edges=0,active_clock_stops=0;
  bit timed_read;
  bit hyperflash_id_cfi,hyperflash_status_read;
  bit hyperflash_ssr_active;
  bit [31:0] hyperflash_ssr_sector_base;
  hyperflash_pkg::asp_space_t hyperflash_asp_space;
  bit hyperflash_password_payload,hyperflash_read_password_restricted;
  bit hyperflash_blank_check;
  bit hyperflash_evaluate_erase_status,hyperflash_ees_status_read;
  hyperflash_pkg::crc_action_t hyperflash_crc_command=hyperflash_pkg::CRC_NONE;
  bit hyperflash_crc_active,hyperflash_crc_result_read;
  hyperflash_pkg::flash_dpd_event_t hyperflash_dpd_event=hyperflash_pkg::FLASH_DPD_NO_EVENT;
  bit hyperflash_cold_por;
  bit hyperflash_dcars_read,hyperflash_dcars_phase_error;
  longint unsigned hyperflash_psc_to_rwds_min_ps=0,hyperflash_psc_to_rwds_max_ps=0;
  time hyperflash_rsto_low_time=0;
  hyperflash_pkg::ecc_space_t hyperflash_ecc_space;
  bit hyperflash_ecc_register_read;
  bit hyperflash_nvcr_erase;
  hyperflash_pkg::interrupt_access_t hyperflash_interrupt_access;
  hyperflash_pkg::protection_space_t hyperflash_protection_space;
  bit hyperflash_combined_protection_read;
  bit [31:0] hyperflash_sector_base;
  hyperflash_pkg::flash_sector_t hyperflash_addressed_sector='0;
  int unsigned payload_edges=0,strobe_count=0;
  int unsigned read_idle_ck=0,hyperflash_expected_page_pause_ck=0;
  bit [7:0] late_lanes,unknown_lanes;
  string reason;
  `uvm_object_utils(hyperbus_transfer)
  virtual function void do_copy(uvm_object rhs);
    hyperbus_transfer source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    started=source.started;
    finished=source.finished;
    aborted_by_reset=source.aborted_by_reset;
    malformed=source.malformed;
    start_cycle=source.start_cycle;
    timed_read=source.timed_read; payload_edges=source.payload_edges;
    hyperflash_id_cfi=source.hyperflash_id_cfi; hyperflash_sector_base=source.hyperflash_sector_base;
    hyperflash_addressed_sector=source.hyperflash_addressed_sector;
    hyperflash_ssr_active=source.hyperflash_ssr_active;
    hyperflash_ssr_sector_base=source.hyperflash_ssr_sector_base;
    hyperflash_asp_space=source.hyperflash_asp_space;
    hyperflash_password_payload=source.hyperflash_password_payload;
    hyperflash_read_password_restricted=source.hyperflash_read_password_restricted;
    hyperflash_status_read=source.hyperflash_status_read;
    hyperflash_blank_check=source.hyperflash_blank_check;
    hyperflash_evaluate_erase_status=source.hyperflash_evaluate_erase_status;
    hyperflash_ees_status_read=source.hyperflash_ees_status_read;
    hyperflash_crc_command=source.hyperflash_crc_command;
    hyperflash_crc_active=source.hyperflash_crc_active;
    hyperflash_crc_result_read=source.hyperflash_crc_result_read;
    hyperflash_dpd_event=source.hyperflash_dpd_event;
    hyperflash_cold_por=source.hyperflash_cold_por;
    hyperflash_dcars_read=source.hyperflash_dcars_read;
    hyperflash_dcars_phase_error=source.hyperflash_dcars_phase_error;
    hyperflash_psc_to_rwds_min_ps=source.hyperflash_psc_to_rwds_min_ps;
    hyperflash_psc_to_rwds_max_ps=source.hyperflash_psc_to_rwds_max_ps;
    hyperflash_rsto_low_time=source.hyperflash_rsto_low_time;
    hyperflash_ecc_space=source.hyperflash_ecc_space;
    hyperflash_ecc_register_read=source.hyperflash_ecc_register_read;
    hyperflash_nvcr_erase=source.hyperflash_nvcr_erase;
    hyperflash_interrupt_access=source.hyperflash_interrupt_access;
    hyperflash_protection_space=source.hyperflash_protection_space;
    hyperflash_combined_protection_read=source.hyperflash_combined_protection_read;
    strobe_count=source.strobe_count;
    read_idle_ck=source.read_idle_ck;
    hyperflash_expected_page_pause_ck=source.hyperflash_expected_page_pause_ck;
    late_lanes=source.late_lanes; unknown_lanes=source.unknown_lanes;
    words=source.words;
    ca=source.ca;
    address=source.address;
    write_en=source.write_en;
    register_space=source.register_space;
    linear=source.linear;
    extra_latency=source.extra_latency;
    masks=source.masks;
    effective=source.effective; ck_edges=source.ck_edges; active_clock_stops=source.active_clock_stops;
    reason=source.reason;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_transfer other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(timed_read!=other.timed_read || payload_edges!=other.payload_edges ||
       strobe_count!=other.strobe_count || late_lanes!=other.late_lanes ||
       read_idle_ck!=other.read_idle_ck ||
       hyperflash_expected_page_pause_ck!=other.hyperflash_expected_page_pause_ck ||
       unknown_lanes!=other.unknown_lanes) return 0;
    if(words!==other.words) return 0;
    if(ca!==other.ca) return 0;
    if(address!==other.address) return 0;
    if(write_en!==other.write_en) return 0;
    if(register_space!==other.register_space) return 0;
    if(linear!==other.linear) return 0;
    if(extra_latency!==other.extra_latency) return 0;
    if(hyperflash_id_cfi!=other.hyperflash_id_cfi || hyperflash_sector_base!=other.hyperflash_sector_base ||
       hyperflash_addressed_sector!=other.hyperflash_addressed_sector ||
       hyperflash_ssr_active!=other.hyperflash_ssr_active ||
       hyperflash_ssr_sector_base!=other.hyperflash_ssr_sector_base ||
       hyperflash_asp_space!=other.hyperflash_asp_space ||
       hyperflash_password_payload!=other.hyperflash_password_payload ||
       hyperflash_read_password_restricted!=other.hyperflash_read_password_restricted ||
       hyperflash_status_read!=other.hyperflash_status_read ||
       hyperflash_blank_check!=other.hyperflash_blank_check ||
       hyperflash_evaluate_erase_status!=other.hyperflash_evaluate_erase_status ||
       hyperflash_ees_status_read!=other.hyperflash_ees_status_read ||
       hyperflash_crc_command!=other.hyperflash_crc_command ||
       hyperflash_crc_active!=other.hyperflash_crc_active ||
       hyperflash_crc_result_read!=other.hyperflash_crc_result_read ||
       hyperflash_dpd_event!=other.hyperflash_dpd_event ||
       hyperflash_cold_por!=other.hyperflash_cold_por || hyperflash_rsto_low_time!=other.hyperflash_rsto_low_time ||
       hyperflash_dcars_read!=other.hyperflash_dcars_read ||
       hyperflash_dcars_phase_error!=other.hyperflash_dcars_phase_error ||
       hyperflash_psc_to_rwds_min_ps!=other.hyperflash_psc_to_rwds_min_ps ||
       hyperflash_psc_to_rwds_max_ps!=other.hyperflash_psc_to_rwds_max_ps ||
       hyperflash_ecc_space!=other.hyperflash_ecc_space ||
       hyperflash_ecc_register_read!=other.hyperflash_ecc_register_read ||
       hyperflash_nvcr_erase!=other.hyperflash_nvcr_erase ||
       hyperflash_interrupt_access!=other.hyperflash_interrupt_access ||
       hyperflash_protection_space!=other.hyperflash_protection_space ||
       hyperflash_combined_protection_read!=other.hyperflash_combined_protection_read) return 0;
    if(masks!==other.masks || effective!==other.effective ||
       ck_edges!=other.ck_edges || active_clock_stops!=other.active_clock_stops) return 0;
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="hyperbus_transfer";
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    text={text,$sformatf(" aborted_by_reset=%0h",aborted_by_reset)};
    text={text,$sformatf(" malformed=%0h",malformed)};
    text={text,$sformatf(" start_cycle=%0h",start_cycle)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    text={text,$sformatf(" ca=%0h",ca)};
    text={text,$sformatf(" address=%0h",address)};
    text={text,$sformatf(" write_en=%0h",write_en)};
    text={text,$sformatf(" register_space=%0h",register_space)};
    text={text,$sformatf(" linear=%0h",linear)};
    text={text,$sformatf(" extra_latency=%0h",extra_latency)};
    text={text,$sformatf(" ck_edges=%0d clock_stops=%0d effective=%p",ck_edges,active_clock_stops,effective)};
    foreach(masks[i]) text={text,$sformatf(" masks[%0d]=%0h",i,masks[i])};
    text={text,$sformatf(" timed_read=%b payload_edges=%0d strobes=%0d late=%h unknown=%h",
      timed_read,payload_edges,strobe_count,late_lanes,unknown_lanes)};
    text={text," ",reason};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
    recorder.record_field("aborted_by_reset",aborted_by_reset,$bits(aborted_by_reset),UVM_HEX);
    recorder.record_field("malformed",malformed,$bits(malformed),UVM_HEX);
    recorder.record_field("start_cycle",start_cycle,$bits(start_cycle),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    recorder.record_field("ca",ca,$bits(ca),UVM_HEX);
    recorder.record_field("address",address,$bits(address),UVM_HEX);
    recorder.record_field("write_en",write_en,$bits(write_en),UVM_HEX);
    recorder.record_field("register_space",register_space,$bits(register_space),UVM_HEX);
    recorder.record_field("linear",linear,$bits(linear),UVM_HEX);
    recorder.record_field("extra_latency",extra_latency,$bits(extra_latency),UVM_HEX);
    recorder.record_field("hyperflash_id_cfi",hyperflash_id_cfi,1,UVM_BIN);
    recorder.record_field("hyperflash_sector_base",hyperflash_sector_base,32,UVM_HEX);
    recorder.record_field("hyperflash_addressed_sector_base",hyperflash_addressed_sector.first_word,32,UVM_HEX);
    recorder.record_field("hyperflash_addressed_sector_words",hyperflash_addressed_sector.word_count,32,UVM_DEC);
    recorder.record_field("hyperflash_parameter_sector",hyperflash_addressed_sector.protection_key[32],1,UVM_BIN);
    recorder.record_field("hyperflash_ssr_active",hyperflash_ssr_active,1,UVM_BIN);
    recorder.record_field("hyperflash_ssr_sector_base",hyperflash_ssr_sector_base,32,UVM_HEX);
    recorder.record_field("hyperflash_asp_space",hyperflash_asp_space,2,UVM_DEC);
    recorder.record_field("hyperflash_password_payload",hyperflash_password_payload,1,UVM_BIN);
    recorder.record_field("hyperflash_read_password_restricted",hyperflash_read_password_restricted,1,UVM_BIN);
    recorder.record_field("hyperflash_status_read",hyperflash_status_read,1,UVM_BIN);
    recorder.record_field("hyperflash_blank_check",hyperflash_blank_check,1,UVM_BIN);
    recorder.record_field("hyperflash_evaluate_erase_status",hyperflash_evaluate_erase_status,1,UVM_BIN);
    recorder.record_field("hyperflash_ees_status_read",hyperflash_ees_status_read,1,UVM_BIN);
    recorder.record_field("hyperflash_crc_command",hyperflash_crc_command,4,UVM_DEC);
    recorder.record_field("hyperflash_crc_active",hyperflash_crc_active,1,UVM_BIN);
    recorder.record_field("hyperflash_crc_result_read",hyperflash_crc_result_read,1,UVM_BIN);
    recorder.record_field("hyperflash_dpd_event",hyperflash_dpd_event,3,UVM_DEC);
    recorder.record_field("hyperflash_cold_por",hyperflash_cold_por,1,UVM_BIN);
    recorder.record_field("hyperflash_dcars_read",hyperflash_dcars_read,1,UVM_BIN);
    recorder.record_field("hyperflash_dcars_phase_error",hyperflash_dcars_phase_error,1,UVM_BIN);
    recorder.record_field("hyperflash_psc_to_rwds_min_ps",hyperflash_psc_to_rwds_min_ps,64,UVM_DEC);
    recorder.record_field("hyperflash_psc_to_rwds_max_ps",hyperflash_psc_to_rwds_max_ps,64,UVM_DEC);
    recorder.record_field("hyperflash_rsto_low_time",hyperflash_rsto_low_time,64,UVM_TIME);
    recorder.record_field("hyperflash_ecc_space",hyperflash_ecc_space,3,UVM_DEC);
    recorder.record_field("hyperflash_ecc_register_read",hyperflash_ecc_register_read,1,UVM_BIN);
    recorder.record_field("hyperflash_nvcr_erase",hyperflash_nvcr_erase,1,UVM_BIN);
    recorder.record_field("hyperflash_interrupt_access",hyperflash_interrupt_access,3,UVM_DEC);
    recorder.record_field("hyperflash_protection_space",hyperflash_protection_space,2,UVM_DEC);
    recorder.record_field("hyperflash_combined_protection_read",hyperflash_combined_protection_read,1,UVM_BIN);
    recorder.record_field("ck_edges",ck_edges,32,UVM_DEC);
    recorder.record_field("active_clock_stops",active_clock_stops,32,UVM_DEC);
    foreach(effective[i]) recorder.record_field($sformatf("effective[%0d]",i),effective[i],32,UVM_HEX);
    foreach(masks[i]) recorder.record_field($sformatf("masks[%0d]",i),masks[i],$bits(masks[i]),UVM_HEX);
    recorder.record_field("timed_read",timed_read,1,UVM_BIN);
    recorder.record_field("strobe_count",strobe_count,32,UVM_DEC);
    recorder.record_field("read_idle_ck",read_idle_ck,32,UVM_DEC);
    recorder.record_field("hyperflash_expected_page_pause_ck",hyperflash_expected_page_pause_ck,32,UVM_DEC);
    recorder.record_field("payload_edges",payload_edges,32,UVM_DEC);
    recorder.record_field("late_lanes",late_lanes,8,UVM_HEX);
    recorder.record_field("unknown_lanes",unknown_lanes,8,UVM_HEX);
    recorder.record_string("reason",reason);
  endfunction
  function new(string name="hyperbus_transfer");
    super.new(name); started=$time;
  endfunction
endclass

class hyperbus_monitor extends uvm_monitor;
  `uvm_component_utils(hyperbus_monitor)
  hyperbus_cfg cfg;
  uvm_analysis_port #(hyperbus_sample) samples;
  typedef hyperbus_transfer transfer_t;
  uvm_analysis_port #(transfer_t) transfers,internal_ap;
  uvm_analysis_port #(int unsigned) outstanding_ap;
  bit in_reset=1;
  int unsigned outstanding=0;
  longint unsigned cycle_count=0;
  protected transfer_t active_items[$];
  protected uvm_phase current_phase;
  function transfer_t begin_transfer(string label);
    transfer_t item;
    item=transfer_t::type_id::create(label);
    item.start_cycle=cycle_count;
    if(!outstanding) current_phase.raise_objection(this,"receiving");
    active_items.push_back(item);
    outstanding=active_items.size(); outstanding_ap.write(outstanding);
    return item;
  endfunction
  logic [15:0] observed_cr0=hyperram64_pkg::RESET_CR0;
  logic [15:0] observed_cr1=hyperram64_pkg::RESET_CR1;
  logic [15:0] observed_cr0_upper=hyperram64_pkg::RESET_CR0;
  logic [15:0] observed_cr1_upper=hyperram64_pkg::RESET_CR1;
  bit wake_low,wake_hybrid_recovery;
  realtime sleep_entry,wake_start,wake_ready;
  virtual function void post_observe(transfer_t item);
  endfunction
  function void publish(transfer_t item);
    int index;
    index=-1;
    foreach(active_items[j]) if(active_items[j]==item) begin index=j; break; end
    if(index<0) return;
    active_items.delete(index);
    item.finished=$time; outstanding=active_items.size();
    if(item.aborted_by_reset) item.reason="reset";
    else if(item.malformed && !item.reason.len()) item.reason="framing";
    internal_ap.write(item);
    post_observe(item);
    if(cfg.trace_en) `uvm_info("OBSERVED",item.convert2string(),UVM_MEDIUM)
    if(cfg.en_monitor_ap) transfers.write(item);
    outstanding_ap.write(outstanding);
    if(!outstanding) current_phase.drop_objection(this,"received");
  endfunction
  function void terminate_partial(bit reset,string reason="framing");
    while(active_items.size()) begin
      transfer_t partial;
      partial=active_items[0]; partial.aborted_by_reset=reset; partial.malformed=!reset; partial.reason=reason;
      if(partial==frame && hyperflash_password_frame()) redact_hyperflash_password(partial);
      publish(partial);
    end
    flush_decoder();
  endfunction
  function new(string name,uvm_component parent);
    super.new(name,parent); transfers=new("transfers",this);
    internal_ap=new("internal_ap",this);
    outstanding_ap=new("outstanding_ap",this); samples=new("samples",this);
  endfunction
  bit wait_for_cs_high;
  task run_phase(uvm_phase phase);
    hyperbus_sample pkt;
    current_phase=phase;
    if(cfg.drain_time_ns) phase.phase_done.set_drain_time(this,cfg.drain_time_ns*1ns);
    observed_hyperflash_nvcr=cfg.monitor_hyperflash_boot_nvcr;
    observed_hyperflash_active_cr=observed_hyperflash_nvcr;
    observed_hyperflash_config_timing=cfg.monitor_hyperflash_use_config_timing;
    flush_decoder();
    fork
      watch_strobes();
      if(cfg.monitor_hyperflash_dcars) watch_hyperflash_psc();
    join_none
    forever begin
      @(cfg.vif.mon);
      cycle_count++;
      if(cfg.monitor_hyperflash_sector_words && cfg.monitor_hyperflash_rsto &&
         observe_hyperflash_por(cfg.vif.mon.hyperflash_rsto_in,cfg.vif.mon.cs_n)) continue;
      if(cfg.vif.mon.rst_n!==1) begin
        if(!in_reset) begin
          observed_dpd_reset_phase=hyperflash_pkg::flash_dpd_phase_at(
              observed_dpd_phase,observed_dpd_deadline,$realtime);
          observed_dpd_reset_begin=$realtime;
          observed_dpd_reset_asserted=cfg.vif.mon.rst_n===0;
          observed_dpd_select=0;
          terminate_partial(1);
          if(observed_dpd_reset_phase==hyperflash_pkg::FLASH_DPD_IDLE) restore_observed_hyperflash_boot();
          if(!observed_cr0[15] || ($realtime<wake_ready && !wake_hybrid_recovery))
            wake_ready=$realtime+150us;
          else if(observed_cr1[5] || $realtime<wake_ready)
            wake_ready=$realtime+hyperram64_pkg::HS_RECOVERY;
          reset_registers();
        end
        in_reset=1; continue;
      end
      if(in_reset && cfg.monitor_hyperflash_sector_words &&
         observed_dpd_reset_phase!=hyperflash_pkg::FLASH_DPD_IDLE && observed_dpd_reset_asserted &&
         $realtime-observed_dpd_reset_begin>=hyperflash_pkg::FLASH_RESET_PULSE_MIN) begin
        transfer_t event_frame;
        restore_observed_hyperflash_boot();
        observed_dpd_phase=hyperflash_pkg::FLASH_DPD_RECOVERY;
        observed_dpd_deadline=$realtime+hyperflash_pkg::flash_dpd_reset_recovery(
            observed_dpd_reset_phase,$realtime-observed_dpd_reset_begin);
        event_frame=begin_transfer("hyperflash_dpd_reset");
        event_frame.started=observed_dpd_reset_begin;
        event_frame.hyperflash_dpd_event=hyperflash_pkg::FLASH_DPD_RESET_WAKE;
        publish(event_frame);
      end
      in_reset=0;
      if(cfg.decode_limit && active_items.size() &&
         cycle_count-active_items[0].start_cycle>=cfg.decode_limit)
        begin terminate_partial(0,"timeout"); wait_for_cs_high=1; end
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
      decode_step(pkt);
      samples.write(pkt);
    end
  endtask

  transfer_t frame;
  logic old_ck,old_rwds;
  hyperflash_pkg::id_cfi_state_t observed_hyperflash_id;
  hyperflash_pkg::ssr_state_t observed_hyperflash_ssr;
  hyperflash_pkg::asp_state_t observed_hyperflash_asp;
  bit [15:0] observed_hyperflash_aspr=hyperflash_pkg::ASPR_RESET,observed_hyperflash_aspr_next;
  bit observed_hyperflash_ppb_locked;
  bit observed_aspr_pending,observed_password_unlock_pending;
  hyperflash_pkg::program_state_t observed_hyperflash_program;
  hyperflash_pkg::protection_state_t observed_hyperflash_protection;
  hyperflash_pkg::ecc_state_t observed_hyperflash_ecc;
  hyperflash_pkg::interrupt_access_t observed_hyperflash_interrupt;
  bit observed_hyperflash_status_pending;
  bit observed_hyperflash_ees_pending;
  bit observed_crc_active,observed_crc_suspended,observed_crc_selected;
  hyperflash_pkg::flash_dpd_phase_t observed_dpd_phase=hyperflash_pkg::FLASH_DPD_IDLE;
  hyperflash_pkg::flash_dpd_phase_t observed_dpd_reset_phase;
  realtime observed_dpd_deadline,observed_dpd_reset_begin,observed_dpd_select_begin;
  bit observed_dpd_reset_asserted,observed_dpd_select;
  bit observed_cold_por;
  time observed_rsto_start;
  logic [15:0] observed_hyperflash_nvcr,observed_hyperflash_active_cr;
  bit observed_hyperflash_config_timing,observed_hyperflash_nvcr_updated;
  bit data_ck_low;
  realtime data_ck_fall_ns;
  function bit hyperram_profile();
    return cfg.monitor_hyperram64 || cfg.monitor_hyperram128;
  endfunction
  function bit observed_boot_only();
    return observed_hyperflash_aspr[2:1]==2'b01 && !observed_hyperflash_aspr[5] &&
           observed_hyperflash_ppb_locked;
  endfunction
  function void restore_observed_hyperflash_boot();
    observed_hyperflash_ppb_locked=observed_hyperflash_aspr[2:1]==2'b01;
    observed_hyperflash_active_cr=observed_hyperflash_nvcr;
    if(observed_hyperflash_nvcr_updated) observed_hyperflash_config_timing=1;
  endfunction

  function bit observe_hyperflash_por(input logic reset_out_n,chip_select_n);
    if(reset_out_n===0) begin
      if(!observed_cold_por) begin
        terminate_partial(1);
        observed_cold_por=1;
        observed_rsto_start=$time;
        observed_dpd_phase=hyperflash_pkg::FLASH_DPD_IDLE;
        observed_dpd_select=0;
      end
      return 1;
    end
    if(observed_cold_por && reset_out_n===1) begin
      transfer_t event_frame;
      observed_cold_por=0;
      in_reset=0;
      restore_observed_hyperflash_boot();
      wait_for_cs_high=chip_select_n!==1;
      event_frame=begin_transfer("hyperflash_cold_por");
      event_frame.started=observed_rsto_start;
      event_frame.hyperflash_cold_por=1;
      event_frame.hyperflash_rsto_low_time=$time-observed_rsto_start;
      publish(event_frame);
    end
    return observed_cold_por;
  endfunction
  function int unsigned observed_flash_latency();
    int unsigned configured_latency;
    configured_latency=hyperflash_pkg::flash_config_latency(observed_hyperflash_active_cr);
    return observed_hyperflash_config_timing && configured_latency ? configured_latency : cfg.monitor_latency;
  endfunction
  function int unsigned observed_flash_wrap();
    int unsigned configured_wrap;
    configured_wrap=hyperflash_pkg::flash_config_wrap(observed_hyperflash_active_cr);
    return observed_hyperflash_config_timing && configured_wrap ? configured_wrap : cfg.monitor_wrap_words;
  endfunction
  function logic [15:0] observed_config0(logic [31:0] addr);
    return (cfg.monitor_hyperram128 && addr[22])?observed_cr0_upper:observed_cr0;
  endfunction
  function void reset_registers();
    observed_cr0=hyperram64_pkg::RESET_CR0;
    observed_cr1=hyperram64_pkg::RESET_CR1;
    observed_cr0_upper=hyperram64_pkg::RESET_CR0;
    observed_cr1_upper=hyperram64_pkg::RESET_CR1;
    wake_low=0;
  endfunction
  function void observe_register();
    bit [31:0] offset;
    if(frame.malformed || !frame.register_space || !frame.words.size()) return;
    offset=hyperram64_pkg::register_offset(frame.address,cfg.monitor_hyperram128);
    if(frame.write_en) begin
      if(!frame.linear || !hyperram64_pkg::valid_write(frame.address,frame.words[0][15:0],
                                                       cfg.monitor_hyperram128)) begin
        frame.malformed=1; frame.reason="invalid register write"; return;
      end
      if(cfg.monitor_hyperram128 && frame.address[22]) begin
        if(offset==hyperram64_pkg::CR0) observed_cr0_upper=frame.words[0][15:0];
        else observed_cr1_upper=frame.words[0][15:0];
      end else if(offset==hyperram64_pkg::CR0) begin
        observed_cr0=frame.words[0][15:0];
        if(!observed_cr0[15]) sleep_entry=$realtime;
      end else begin
        observed_cr1=frame.words[0][15:0];
        if(observed_cr1[5]) sleep_entry=$realtime;
      end
    end else begin
      foreach(frame.words[i]) if(frame.words[i]!==frame.words[0]) begin
        frame.malformed=1; frame.reason="register changed during read";
      end
    end
  endfunction
  int edges,payload_bytes,skip;
  logic [7:0] first_byte;
  logic first_mask;
  // One handle per RWDS edge. Delayed samplers never update a published frame.
  class lane_sample;
    logic [7:0] value;
    bit [7:0] ready;
    bit closed;
  endclass
  lane_sample captures[$];
  realtime hyperflash_psc_edge_ns;
  logic last_hyperflash_psc;
  bit hyperflash_psc_pending,hyperflash_psc_pair_valid,hyperflash_phase_measured;

  task watch_hyperflash_psc();
    forever begin
      @(cfg.vif.hyperflash_psc_in);
      if(frame==null || !frame.hyperflash_dcars_read || cfg.vif.cs_n!==0 || cfg.vif.rst_n!==1) continue;
      #0;
      if(frame==null || !frame.hyperflash_dcars_read || cfg.vif.cs_n!==0 || cfg.vif.rst_n!==1) continue;
      last_hyperflash_psc=cfg.vif.hyperflash_psc_in;
      hyperflash_psc_edge_ns=$realtime;
      hyperflash_psc_pending=1;
      hyperflash_psc_pair_valid=!cfg.monitor_hyperflash_dcars_differential ||
          (!$isunknown(last_hyperflash_psc) && cfg.vif.hyperflash_psc_n_in===!last_hyperflash_psc);
    end
  endtask

  function void observe_dcars_strobe();
    longint unsigned delay_ps;
    if(!hyperflash_psc_pending || !hyperflash_psc_pair_valid ||
       last_hyperflash_psc!==cfg.vif.rwds_in) begin
      frame.hyperflash_dcars_phase_error=1;
      hyperflash_psc_pending=0;
      return;
    end
    hyperflash_psc_pending=0;
    delay_ps=64'(($realtime-hyperflash_psc_edge_ns)*1000.0);
    if(!hyperflash_phase_measured || delay_ps<frame.hyperflash_psc_to_rwds_min_ps)
      frame.hyperflash_psc_to_rwds_min_ps=delay_ps;
    if(!hyperflash_phase_measured || delay_ps>frame.hyperflash_psc_to_rwds_max_ps)
      frame.hyperflash_psc_to_rwds_max_ps=delay_ps;
    hyperflash_phase_measured=1;
  endfunction

  task sample_octet(lane_sample entry);
    fork
      begin
        for(int k=0;k<8;k++) begin
          automatic int lane=k;
          fork
            begin
              #(cfg.monitor_lane_ns[lane]*1ns);
              if(!entry.closed && cfg.vif.cs_n===0 && cfg.vif.rst_n===1) begin
                entry.value[lane]=cfg.vif.dq_in[lane];
                entry.ready[lane]=1;
              end
            end
          join_none
        end
        wait fork;
      end
      wait(cfg.vif.cs_n!==0 || cfg.vif.rst_n!==1);
    join_any
    disable fork;
  endtask
  task watch_strobes();
    forever begin
      @(cfg.vif.rwds_in);
      if(frame==null || cfg.vif.cs_n!==0 || cfg.vif.rst_n!==1 ||
         !frame.timed_read || skip>0 || $isunknown(cfg.vif.rwds_in)) continue;
      // Released RWDS can settle to zero before the first data edge.
      if(!captures.size() && !cfg.vif.rwds_in) continue;
      if(cfg.vif.rwds_in!==(captures.size()%2==0)) begin
        frame.malformed=1; frame.reason="RWDS edge order"; continue;
      end
      if(frame.hyperflash_dcars_read) observe_dcars_strobe();
      if(captures.size()) captures[$].closed=1;
      begin
        automatic lane_sample entry=new();
        captures.push_back(entry);
        frame.strobe_count++;
        fork sample_octet(entry); join_none
      end
    end
  endtask
  function void flush_decoder();
    if(captures.size()) captures[$].closed=1;
    captures.delete(); frame=null; old_ck=0; old_rwds=0;
    observed_hyperflash_id='0;
    observed_hyperflash_ssr='0;
    observed_hyperflash_asp='0;
    observed_aspr_pending=0;
    observed_password_unlock_pending=0;
    observed_hyperflash_program='0;
    observed_hyperflash_protection='0;
    observed_hyperflash_ecc='0;
    observed_hyperflash_interrupt=hyperflash_pkg::IRQ_NONE;
    observed_hyperflash_status_pending=0;
    observed_hyperflash_ees_pending=0;
    observed_crc_active=0; observed_crc_suspended=0; observed_crc_selected=0;
  endfunction

  function void append_payload(logic [7:0] value,logic rwds_mask);
    if(payload_bytes%2==0) begin first_byte=value; first_mask=rwds_mask; end
    else begin
      int unsigned index,wrap;
      logic [63:0] origin,effective;
      logic [15:0] cr0;
      bit hybrid;
      cr0=observed_config0(frame.address);
      index=frame.words.size();
      wrap=hyperram_profile()?hyperram64_pkg::wrap_of(cr0):cfg.monitor_wrap_words;
      hybrid=hyperram_profile()?!cr0[2]:cfg.monitor_hybrid;
      if(cfg.monitor_hyperflash_sector_words) begin
        wrap=observed_flash_wrap();
        hybrid|=!observed_hyperflash_aspr[11];
        if(wrap==32) hybrid=0;
      end
      origin=frame.address-frame.address%wrap;
      if(hyperram_profile() && frame.register_space)
        effective=frame.address;
      else if(frame.linear || frame.register_space || (cfg.monitor_hyperflash_sector_words && frame.write_en))
        effective=64'(frame.address)+index;
      else if(hybrid && index>=wrap)
        effective=origin+index;
      else effective=origin+(frame.address%wrap+index)%wrap;
      if(cfg.monitor_hyperflash_sector_words && !frame.write_en && !frame.register_space &&
         frame.linear && !observed_hyperflash_id.active && cfg.monitor_capacity_words &&
         frame.address<cfg.monitor_capacity_words) effective%=cfg.monitor_capacity_words;
      if(cfg.monitor_hyperflash_sector_words && !frame.write_en && !frame.register_space &&
         cfg.monitor_capacity_words && effective<cfg.monitor_capacity_words && observed_boot_only() &&
         !observed_hyperflash_id.active && observed_hyperflash_asp.space==hyperflash_pkg::ASP_ARRAY &&
         !observed_hyperflash_status_pending)
        effective=64'(hyperflash_pkg::flash_boot_sector_base(cfg.monitor_capacity_words,
            cfg.monitor_hyperflash_sector_words,observed_hyperflash_active_cr[8]))+
            effective%cfg.monitor_hyperflash_sector_words;
      frame.effective.push_back(effective[31:0]);
      if(effective>=64'h100000000 || (!frame.register_space &&
         cfg.monitor_capacity_words && effective>=cfg.monitor_capacity_words)) begin
        frame.malformed=1; frame.reason="effective address exceeds capacity";
      end
      if(hyperram_profile() && !frame.register_space) begin
        if(effective>=hyperram64_pkg::device_words(cfg.monitor_hyperram128)) begin
          frame.malformed=1; frame.reason="effective address exceeds HyperRAM capacity";
        end else if(cfg.monitor_hyperram128 &&
                    effective/hyperram64_pkg::DIE_WORDS!=frame.address/hyperram64_pkg::DIE_WORDS) begin
          frame.malformed=1; frame.reason="HyperRAM die boundary crossed under CS";
        end
      end
      if(!frame.register_space && cfg.monitor_boundary_words!=0) begin
        if(frame.address/cfg.monitor_boundary_words !=
           effective/cfg.monitor_boundary_words) begin
          frame.malformed=1; frame.reason="memory region crossed under CS";
        end
      end
      if(!frame.register_space &&
         hyperbus_memory_pkg::window_error(cfg.monitor_windows,frame.address,effective,frame.write_en)==8) begin
        frame.malformed=1; frame.reason="memory window crossed under CS";
      end
      frame.words.push_back({first_byte,value});
      frame.masks.push_back(frame.write_en && !frame.register_space &&
                            !cfg.monitor_hyperflash_sector_words?{first_mask,rwds_mask}:0);
    end
    payload_bytes++;
  endfunction

  function void collect_read();
    int unsigned pause_budget;
    if(captures.size()) captures[$].closed=1;
    foreach(captures[i]) begin
      frame.late_lanes|=~captures[i].ready;
      for(int k=0;k<8;k++) if(captures[i].ready[k] && $isunknown(captures[i].value[k]))
        frame.unknown_lanes[k]=1;
      append_payload(captures[i].value,0);
    end
    if(frame.late_lanes || frame.unknown_lanes) begin
      frame.malformed=1; frame.reason="late or unknown DQ sample";
    end
    if(frame.hyperflash_dcars_phase_error) begin
      frame.malformed=1; frame.reason="HyperFlash RWDS lacks a matching PSC edge";
    end
    pause_budget=frame.register_space?0:cfg.monitor_read_stall_budget_ck;
    if(cfg.monitor_hyperflash_sector_words && !frame.register_space && !observed_hyperflash_id.active &&
       !observed_hyperflash_status_pending &&
       observed_hyperflash_protection.space==hyperflash_pkg::PROTECTION_ARRAY &&
       observed_hyperflash_ecc.space==hyperflash_pkg::ECC_ARRAY &&
       observed_hyperflash_asp.space==hyperflash_pkg::ASP_ARRAY &&
       (!observed_crc_active || observed_crc_suspended) &&
       observed_hyperflash_interrupt==hyperflash_pkg::IRQ_NONE &&
       (frame.linear || observed_flash_wrap()==2*hyperflash_pkg::FLASH_READ_PAGE_WORDS) &&
       frame.words.size()>hyperflash_pkg::flash_first_page_words(frame.address)) begin
      frame.hyperflash_expected_page_pause_ck=
          hyperflash_pkg::flash_first_page_pause(frame.address,observed_flash_latency());
      if(frame.hyperflash_expected_page_pause_ck>pause_budget)
        pause_budget=frame.hyperflash_expected_page_pause_ck;
    end
    if(frame.payload_edges>=frame.strobe_count)
      frame.read_idle_ck=(frame.payload_edges-frame.strobe_count)/2;
    if(frame.payload_edges<frame.strobe_count ||
       ((frame.payload_edges-frame.strobe_count)%2)!=0 ||
       frame.read_idle_ck>pause_budget) begin
      frame.malformed=1; frame.reason="RWDS and CK counts differ beyond pause budget";
    end else if(frame.read_idle_ck<frame.hyperflash_expected_page_pause_ck) begin
      frame.malformed=1; frame.reason="Missing HyperFlash page crossing pause";
    end
    captures.delete();
  endfunction
  function bit observe_hyperflash_interrupt_write();
    import hyperflash_pkg::*;
    interrupt_access_t pending_access;
    logic [15:0] value;
    if(observed_hyperflash_interrupt==IRQ_NONE) begin
      if(observed_hyperflash_protection.space!=PROTECTION_ARRAY || observed_hyperflash_ecc.space!=ECC_ARRAY)
        return 0;
      observed_hyperflash_interrupt=decode_interrupt_entry(observed_hyperflash_id,observed_hyperflash_program,
                                                           frame.address,frame.words);
      if(observed_hyperflash_interrupt==IRQ_NONE) return 0;
      frame.hyperflash_interrupt_access=observed_hyperflash_interrupt;
      return 1;
    end
    pending_access=observed_hyperflash_interrupt;
    observed_hyperflash_interrupt=IRQ_NONE;
    frame.hyperflash_interrupt_access=pending_access;
    if(frame.words.size()!=1) frame.malformed=1;
    else begin
      value=frame.words[0][15:0];
      case(pending_access)
        IRQ_LOAD_ICR: frame.malformed=$isunknown(value & ICR_WRITABLE);
        IRQ_CLEAR_ISR: frame.malformed=$isunknown(value & ISR_WRITABLE);
        default: frame.malformed=value[7:0]!==8'hf0 && value[7:0]!==8'hff;
      endcase
    end
    if(frame.malformed) frame.reason="Invalid HyperFlash interrupt register write";
    return 1;
  endfunction

  function bit hyperflash_password_frame();
    import hyperflash_pkg::*;
    if(frame==null || observed_hyperflash_asp.space!=ASP_PASSWORD) return 0;
    if(!frame.write_en) return !observed_hyperflash_status_pending;
    return observed_hyperflash_asp.step inside {ASP_DATA,ASP_UNLOCK_DATA};
  endfunction

  function void redact_hyperflash_password(input transfer_t item);
    item.hyperflash_password_payload=1;
    foreach(item.words[i]) item.words[i]='x;
  endfunction

  function bit observe_hyperflash_asp_write(ref hyperflash_pkg::flash_action_t flash_action);
    import hyperflash_pkg::*;
    asp_action_t action;
    if(observed_hyperflash_protection.space!=PROTECTION_ARRAY || observed_hyperflash_ecc.space!=ECC_ARRAY ||
       observed_hyperflash_interrupt!=IRQ_NONE) return 0;
    action=decode_asp_command(observed_hyperflash_asp,observed_hyperflash_id,observed_hyperflash_program,
                              frame.address,frame.words,observed_boot_only());
    if(action==ASP_OTHER) return 0;
    observed_hyperflash_status_pending=0;
    if(observed_hyperflash_asp.space!=ASP_ARRAY) frame.hyperflash_asp_space=observed_hyperflash_asp.space;
    case(action)
      ASP_PROGRAM_REGISTER: begin
        observed_hyperflash_aspr_next=observed_hyperflash_aspr & (frame.words[0][15:0] | ~ASPR_WRITABLE);
        observed_aspr_pending=1;
      end
      ASP_UNLOCK_PASSWORD: observed_password_unlock_pending=1;
      ASP_READ_SR: flash_action=CMD_STATUS;
      ASP_CLEAR_SR: flash_action=CMD_CLEAR;
      ASP_INVALID: flash_action=CMD_INVALID;
      default: ;
    endcase
    return 1;
  endfunction

  function void observe_hyperflash_asp_ready(input logic [15:0] status_word);
    import hyperflash_pkg::*;
    if(status_word[7]!==1'b1) return;
    if((status_word & (SR_PROGRAM_FAIL | SR_PROTECTION_FAIL))===16'h0000) begin
      if(observed_aspr_pending) observed_hyperflash_aspr=observed_hyperflash_aspr_next;
      if(observed_password_unlock_pending) observed_hyperflash_ppb_locked=0;
    end
    observed_aspr_pending=0;
    observed_password_unlock_pending=0;
  endfunction

  function bit observe_hyperflash_crc_write(ref hyperflash_pkg::flash_action_t flash_action);
    import hyperflash_pkg::*;
    crc_action_t crc_command;
    if(!observed_crc_active) begin
      if(observed_boot_only() || observed_hyperflash_ssr.active || observed_hyperflash_asp.space!=ASP_ARRAY ||
         observed_hyperflash_ecc.space!=ECC_ARRAY || observed_hyperflash_interrupt!=IRQ_NONE ||
         observed_hyperflash_protection.space!=PROTECTION_ARRAY ||
         !enter_flash_crc(observed_hyperflash_id,observed_hyperflash_program,frame.address,frame.words))
        return 0;
      observed_crc_active=1;
      observed_hyperflash_status_pending=0;
      frame.hyperflash_crc_active=1;
      frame.hyperflash_crc_command=CRC_ENTER;
      return 1;
    end
    crc_command=decode_flash_crc_command(frame.address,frame.words);
    frame.hyperflash_crc_command=crc_command;
    case(crc_command)
      CRC_LOAD_START,CRC_LOAD_END: observed_crc_selected=0;
      CRC_RESUME: observed_crc_suspended=0;
      CRC_SELECT_RESULT: observed_crc_selected=1;
      CRC_READ_SR: flash_action=CMD_STATUS;
      CRC_CLEAR_SR: flash_action=CMD_CLEAR;
      CRC_EXIT: begin
        observed_crc_active=0; observed_crc_suspended=0; observed_crc_selected=0;
        flash_action=CMD_RESET;
      end
      CRC_INVALID: flash_action=CMD_INVALID;
      default: ;
    endcase
    return 1;
  endfunction

  function bit observe_hyperflash_dpd(input logic chip_select_n);
    import hyperflash_pkg::*;
    if(observed_dpd_select) begin
      if(chip_select_n!==0) begin
        transfer_t event_frame;
        observed_dpd_select=0;
        event_frame=begin_transfer("hyperflash_dpd_select");
        event_frame.started=observed_dpd_select_begin;
        if(chip_select_n===1 && observed_dpd_phase==FLASH_DPD_ASLEEP &&
           $realtime-observed_dpd_select_begin>=FLASH_DPD_CS_MIN) begin
          restore_observed_hyperflash_boot();
          flush_decoder();
          observed_dpd_phase=FLASH_DPD_RECOVERY;
          observed_dpd_deadline=$realtime+FLASH_DPD_EXIT_TIME;
          event_frame.hyperflash_dpd_event=FLASH_DPD_CS_WAKE;
        end else event_frame.hyperflash_dpd_event=FLASH_DPD_IGNORED;
        publish(event_frame);
      end
      return 1;
    end
    observed_dpd_phase=flash_dpd_phase_at(observed_dpd_phase,observed_dpd_deadline,$realtime);
    if(observed_dpd_phase==FLASH_DPD_IDLE) return 0;
    if(chip_select_n===0) begin
      observed_dpd_select=1;
      observed_dpd_select_begin=$realtime;
    end
    return 1;
  endfunction

  function void decode_step(hyperbus_sample p);

    bit clock_edge,strobe,valid;
    logic [7:0] value;
    clock_edge=old_ck!==p.ck; old_ck=p.ck;
    strobe=!$isunknown({old_rwds,p.rwds_in}) && old_rwds!=p.rwds_in;
    old_rwds=p.rwds_in;
    if(cfg.monitor_hyperflash_sector_words && observe_hyperflash_dpd(p.cs_n)) return;
    if(wait_for_cs_high) begin
      if(p.cs_n===1) wait_for_cs_high=0;
      return;
    end
    if(cfg.monitor_hyperram64 && !cfg.monitor_hyperram128 && (!observed_cr0[15] || observed_cr1[5])) begin
      if(p.cs_n===0 && !wake_low) begin wake_low=1; wake_start=$realtime; end
      if(p.cs_n===1 && wake_low) begin
        wake_low=0;
        if(!observed_cr0[15]) begin
          if(wake_start-sleep_entry>=10us && $realtime-wake_start>=200ns) begin
            reset_registers(); wake_ready=$realtime+150us;
            wake_hybrid_recovery=0;
          end
        end else if(hyperram64_pkg::valid_hs_wake(wake_start-sleep_entry,$realtime-wake_start)) begin
          observed_cr1[5]=0;
          wake_ready=wake_start+hyperram64_pkg::HS_RECOVERY;
          wake_hybrid_recovery=1;
        end
      end
      return;
    end
    if(p.cs_n!==0) begin
      if(frame!=null) begin
        bit password_payload;
        password_payload=hyperflash_password_frame();
        if(frame.timed_read) collect_read();
        frame.malformed|=edges<6 || !payload_bytes || payload_bytes%2 || p.cs_n!==1 ||
          (frame.register_space && frame.write_en && payload_bytes!=2);
        if(cfg.monitor_max_cs && $time-frame.started>cfg.monitor_max_cs) begin
          frame.malformed=1; frame.reason="CS low time exceeded";
        end
        if(hyperram_profile()) observe_register();
        if(cfg.monitor_hyperflash_sector_words) begin
          frame.hyperflash_asp_space=observed_hyperflash_asp.space;
          frame.hyperflash_crc_active=observed_crc_active;
          frame.hyperflash_read_password_restricted=observed_boot_only();
          frame.hyperflash_addressed_sector=hyperflash_pkg::flash_sector_at(frame.address,
              cfg.monitor_hyperflash_sector_words,cfg.monitor_capacity_words,observed_hyperflash_active_cr[9:8]);
          frame.hyperflash_ssr_active=observed_hyperflash_ssr.active;
          frame.hyperflash_ssr_sector_base=observed_hyperflash_ssr.sector_base;
          frame.hyperflash_ecc_space=observed_hyperflash_ecc.space;
          if(frame.write_en) begin
            hyperflash_pkg::flash_action_t action;
            hyperflash_pkg::protection_action_t protection_action;
            hyperflash_pkg::ecc_action_t ecc_action;
            action=hyperflash_pkg::CMD_OTHER;
            if(frame.malformed) begin
              action=hyperflash_pkg::abort_program_sequence(observed_hyperflash_program);
              observed_hyperflash_protection.step=hyperflash_pkg::PROTECTION_IDLE;
              observed_hyperflash_protection.combined_read=0;
              observed_hyperflash_ecc.register_read=0;
              observed_hyperflash_interrupt=hyperflash_pkg::IRQ_NONE;
              observed_hyperflash_asp.step=hyperflash_pkg::ASP_IDLE;
              observed_hyperflash_asp.supplied=0;
              observed_hyperflash_ssr.legacy_exit_pending=0;
              observed_hyperflash_ssr.decode.unlock_step=0;
              if(observed_hyperflash_ecc.space inside {hyperflash_pkg::ECC_VCR_LOAD,hyperflash_pkg::ECC_VCR_READ,
                  hyperflash_pkg::FLASH_NVCR_LOAD,hyperflash_pkg::FLASH_NVCR_READ,
                  hyperflash_pkg::FLASH_PORTIME_LOAD,hyperflash_pkg::FLASH_PORTIME_READ})
                observed_hyperflash_ecc='0;
            end else if(observe_hyperflash_crc_write(action)) begin
              if(action!=hyperflash_pkg::CMD_STATUS) observed_hyperflash_status_pending=0;
            end else if(observed_hyperflash_ssr.active) begin
              action=hyperflash_pkg::decode_ssr_command(observed_hyperflash_ssr,observed_hyperflash_program,
                  frame.address,frame.words,cfg.monitor_hyperflash_sector_words,
                  cfg.monitor_capacity_words,observed_hyperflash_active_cr[9:8]);
            end else if(!observed_boot_only() && observed_hyperflash_asp.space==hyperflash_pkg::ASP_ARRAY &&
                        observed_hyperflash_interrupt==hyperflash_pkg::IRQ_NONE &&
                        observed_hyperflash_ecc.space==hyperflash_pkg::ECC_ARRAY &&
                        observed_hyperflash_protection.space==hyperflash_pkg::PROTECTION_ARRAY &&
                        hyperflash_pkg::enter_ssr(observed_hyperflash_ssr,observed_hyperflash_id,
                            observed_hyperflash_program,frame.address,frame.words,
                            cfg.monitor_hyperflash_sector_words,cfg.monitor_capacity_words,
                            observed_hyperflash_active_cr[9:8])) begin
              observed_hyperflash_status_pending=0;
              frame.hyperflash_ssr_active=1;
              frame.hyperflash_ssr_sector_base=observed_hyperflash_ssr.sector_base;
            end else if(observe_hyperflash_asp_write(action)) begin
              // The decoded operation selected the ordinary flash action when needed.
            end else if(observe_hyperflash_interrupt_write()) begin
              observed_hyperflash_status_pending=0;
            end else begin
              ecc_action=hyperflash_pkg::ECC_OTHER;
              if(observed_hyperflash_protection.space==hyperflash_pkg::PROTECTION_ARRAY)
                ecc_action=hyperflash_pkg::decode_ecc_command(observed_hyperflash_ecc,
                    observed_hyperflash_id,observed_hyperflash_program,frame.address,frame.words);
              if(ecc_action==hyperflash_pkg::ECC_INVALID) action=hyperflash_pkg::CMD_INVALID;
              else if(ecc_action!=hyperflash_pkg::ECC_OTHER) begin
                observed_hyperflash_status_pending=0;
                frame.hyperflash_nvcr_erase=ecc_action==hyperflash_pkg::FLASH_ERASE_NVCR;
                if(ecc_action==hyperflash_pkg::ECC_LOAD_VCR && observed_hyperflash_active_cr[11] &&
                   hyperflash_pkg::valid_flash_config(frame.words[0][15:0])) begin
                  bit ssr_unlocked;
                  ssr_unlocked=observed_hyperflash_active_cr[10];
                  observed_hyperflash_active_cr=frame.words[0][15:0];
                  observed_hyperflash_active_cr[10]&=ssr_unlocked;
                  observed_hyperflash_config_timing=1;
                end
                if(observed_hyperflash_ecc.space!=hyperflash_pkg::ECC_ARRAY)
                  frame.hyperflash_ecc_space=observed_hyperflash_ecc.space;
              end else begin
                protection_action=hyperflash_pkg::decode_protection_command(observed_hyperflash_protection,
                    observed_hyperflash_id,observed_hyperflash_program,frame.address,frame.words);
                case(protection_action)
                  hyperflash_pkg::PROTECTION_OTHER:
                    action=hyperflash_pkg::decode_flash_command(observed_hyperflash_id,observed_hyperflash_program,
                          frame.address,frame.words,cfg.monitor_hyperflash_sector_words,
                          cfg.monitor_capacity_words,observed_hyperflash_active_cr[9:8]);
                  hyperflash_pkg::PROTECTION_READ_SR: action=hyperflash_pkg::CMD_STATUS;
                  hyperflash_pkg::PROTECTION_CLEAR_SR: action=hyperflash_pkg::CMD_CLEAR;
                  hyperflash_pkg::PROTECTION_INVALID: action=hyperflash_pkg::CMD_INVALID;
                  hyperflash_pkg::PROTECTION_SET: begin
                    observed_hyperflash_status_pending=0;
                    if(observed_hyperflash_protection.space==hyperflash_pkg::PROTECTION_PPB_LOCK)
                      observed_hyperflash_ppb_locked=1;
                  end
                  default: observed_hyperflash_status_pending=0;
                endcase
              end
            end
            case(action)
              hyperflash_pkg::CMD_STATUS: observed_hyperflash_status_pending=1;
              hyperflash_pkg::CMD_BLANK_CHECK: begin
                frame.hyperflash_blank_check=1;
                observed_hyperflash_status_pending=0;
                observed_hyperflash_ees_pending=0;
              end
              hyperflash_pkg::CMD_EVALUATE_ERASE_STATUS: begin
                frame.hyperflash_evaluate_erase_status=1;
                observed_hyperflash_status_pending=0;
                observed_hyperflash_ees_pending=1;
              end
              hyperflash_pkg::CMD_ENTER_DPD: begin
                if(observed_hyperflash_status_pending || observed_boot_only()) begin
                  frame.malformed=1;
                  frame.reason="HyperFlash DPD entry requires standby array mode";
                end else begin
                  observed_dpd_phase=hyperflash_pkg::FLASH_DPD_ENTRY;
                  observed_dpd_deadline=$realtime+hyperflash_pkg::FLASH_DPD_ENTRY_TIME;
                  frame.hyperflash_dpd_event=hyperflash_pkg::FLASH_DPD_ACCEPT_ENTRY;
                end
              end
              hyperflash_pkg::CMD_CLEAR,hyperflash_pkg::CMD_RESET: begin
                observed_hyperflash_status_pending=0;
                observed_hyperflash_ees_pending=0;
                if(action==hyperflash_pkg::CMD_RESET) observed_hyperflash_asp='0;
              end
              hyperflash_pkg::CMD_WORD_DATA,hyperflash_pkg::CMD_BUFFER_START,
              hyperflash_pkg::CMD_SECTOR_ERASE,hyperflash_pkg::CMD_CHIP_ERASE:
                observed_hyperflash_ees_pending=0;
              hyperflash_pkg::CMD_INVALID,hyperflash_pkg::CMD_BUFFER_ABORT: begin
                observed_hyperflash_id.unlock_step=0;
                if(!frame.malformed) frame.reason="Invalid HyperFlash command or program load";
                frame.malformed=1;
              end
              default: ;
            endcase
          end else if(!frame.register_space && observed_hyperflash_interrupt!=hyperflash_pkg::IRQ_NONE) begin
            frame.hyperflash_interrupt_access=observed_hyperflash_interrupt;
            observed_hyperflash_interrupt=hyperflash_pkg::IRQ_NONE;
          end else if(!frame.register_space && observed_hyperflash_status_pending) begin
            frame.hyperflash_status_read=1;
            frame.hyperflash_ees_status_read=observed_hyperflash_ees_pending;
            observed_hyperflash_status_pending=0;
            if(!frame.malformed && frame.words.size()) begin
              if(frame.words[0][7]===1'b1) observed_hyperflash_ees_pending=0;
              if(observed_crc_active && frame.words[0][7]===1'b1 && !$isunknown(frame.words[0][8]))
                observed_crc_suspended=frame.words[0][8];
              observe_hyperflash_asp_ready(frame.words[0][15:0]);
            end
          end else if(!frame.register_space && frame.words.size()) begin
            if(observed_crc_active && observed_crc_selected) begin
              frame.hyperflash_crc_result_read=1;
              observed_crc_selected=0;
            end
            frame.hyperflash_combined_protection_read=observed_hyperflash_protection.combined_read;
            observed_hyperflash_protection.combined_read=0;
            frame.hyperflash_ecc_register_read=observed_hyperflash_ecc.register_read;
            observed_hyperflash_ecc.register_read=0;
            if(observed_hyperflash_ecc.space==hyperflash_pkg::FLASH_NVCR_READ && !frame.malformed &&
               !$isunknown(frame.words[0][15:0])) begin
              observed_hyperflash_nvcr_updated|=observed_hyperflash_nvcr!=frame.words[0][15:0];
              observed_hyperflash_nvcr=frame.words[0][15:0];
            end
            if(observed_hyperflash_ecc.space inside {hyperflash_pkg::ECC_VCR_READ,hyperflash_pkg::FLASH_NVCR_READ,
                                                   hyperflash_pkg::FLASH_PORTIME_READ})
              observed_hyperflash_ecc='0;
            if(observed_hyperflash_asp.space==hyperflash_pkg::ASP_REGISTER && !frame.malformed &&
               !$isunknown(frame.words[0][15:0] & hyperflash_pkg::ASPR_WRITABLE))
              observed_hyperflash_aspr=frame.words[0][15:0] & hyperflash_pkg::ASPR_WRITABLE |
                  (hyperflash_pkg::ASPR_RESET & ~hyperflash_pkg::ASPR_WRITABLE);
          end
          frame.hyperflash_protection_space=observed_hyperflash_protection.space;
          frame.hyperflash_id_cfi=observed_hyperflash_id.active;
          frame.hyperflash_sector_base=observed_hyperflash_id.sector_base;
        end
        if(password_payload) redact_hyperflash_password(frame);
        publish(frame); frame=null;
      end
      return;
    end
    if(frame==null) begin
      frame=begin_transfer("access"); edges=0; payload_bytes=0; skip=0; data_ck_low=0;
      hyperflash_psc_pending=0; hyperflash_phase_measured=0;
      if(cfg.monitor_hyperram64 && !cfg.monitor_hyperram128 && $realtime<wake_ready) begin
        frame.malformed=1; frame.reason="wake recovery";
      end
    end
    if(clock_edge) begin
      frame.ck_edges++;
      if(cfg.monitor_max_ck && (64'(frame.ck_edges)>2*64'(cfg.monitor_max_ck))) begin
        frame.malformed=1; frame.reason="CK budget exceeded";
      end
    end
    if(edges<6) begin
      if(!clock_edge) return;
      if($isunknown(p.dq_out) || p.dq_oe!==1) begin
        frame.malformed=1; frame.reason="invalid CA drive";
      end
      frame.ca[40-8*edges+:8]=p.dq_out; edges++;
      if(edges==2) frame.extra_latency=p.rwds_in;
      if(edges==6) begin
        frame.write_en=!frame.ca[47]; frame.register_space=frame.ca[46];
        frame.timed_read=cfg.monitor_use_rwds && frame.ca[47]===1;
        frame.hyperflash_dcars_read=cfg.monitor_hyperflash_dcars && frame.timed_read && !frame.register_space;
        frame.linear=frame.ca[45]; frame.address={frame.ca[44:16],frame.ca[2:0]};
        if(cfg.monitor_hyperflash_sector_words && (frame.register_space || frame.ca[15:3]!==0)) begin
          frame.malformed=1; frame.reason="Invalid HyperFlash CA";
        end
        if(!frame.register_space && !$isunknown(frame.ca) &&
           hyperbus_memory_pkg::window_error(cfg.monitor_windows,frame.address,frame.address,frame.write_en)) begin
          frame.malformed=1; frame.reason="memory window denies access";
        end
        if(hyperram_profile() && (frame.ca[15:3] ||
           (frame.register_space && !hyperram64_pkg::valid_register(frame.address,cfg.monitor_hyperram128)) ||
           (!frame.register_space &&
            frame.address>=hyperram64_pkg::device_words(cfg.monitor_hyperram128)))) frame.malformed=1;
        if(!(frame.write_en && (frame.register_space || cfg.monitor_hyperflash_sector_words))) begin
          int latency;
          logic [15:0] cr0;
          cr0=observed_config0(frame.address);
          latency=hyperram_profile()?hyperram64_pkg::latency_of(cr0):cfg.monitor_latency;
          if(cfg.monitor_hyperflash_sector_words) latency=observed_flash_latency();
          if(hyperram_profile() && ((cfg.monitor_hyperram128 || cr0[3]) && frame.extra_latency!==1 ||
             $isunknown(frame.extra_latency))) frame.malformed=1;
          skip=2*(latency*(frame.extra_latency===1?2:1)-3);
        end
      end
      return;
    end
    if(skip>0) begin if(clock_edge) skip--; return; end
    if(clock_edge) begin
      frame.payload_edges++;
      if(!frame.register_space && cfg.monitor_active_clock_stop_ns>0.0) begin
        if(p.ck===0) begin
          data_ck_low=1; data_ck_fall_ns=$realtime;
        end else begin
          if(p.ck===1 && data_ck_low && $realtime-data_ck_fall_ns>=cfg.monitor_active_clock_stop_ns)
            frame.active_clock_stops++;
          data_ck_low=0;
        end
      end
    end
    if(frame.timed_read) return;
    valid=frame.write_en?clock_edge && p.dq_oe:strobe;
    if(!valid) return;
    if(frame.write_en && cfg.monitor_hyperflash_sector_words && p.rwds_oe!==0) begin
      frame.malformed=1; frame.reason="Controller drove RWDS during HyperFlash command";
    end
    if(frame.write_en && !frame.register_space && !cfg.monitor_hyperflash_sector_words && $isunknown(p.rwds_out)) begin
      frame.malformed=1; frame.reason="unknown write mask";
    end
    value=frame.write_en?p.dq_out:p.dq_in;
    append_payload(value,p.rwds_out);
  endfunction
endclass
