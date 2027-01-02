// SPDX-License-Identifier: Apache-2.0
package hyperbus_responder_pkg;
  timeunit 1ns; timeprecision 1ps;
  class packet;
    longint unsigned ticket;
    int unsigned epoch;
    bit needs_reply;
    bit deferred_write,rolled_back;
    bit hyperflash_ecc_rwds_stall;
    bit hyperflash_dcars_read,hyperflash_dcars_error;
    int unsigned hyperflash_dcars_beats=0,hyperflash_dcars_strobes=0;
    hyperflash_pkg::flash_dpd_event_t hyperflash_dpd_event=hyperflash_pkg::FLASH_DPD_NO_EVENT;
    bit rwds_initial_extra,rwds_schedule_used,refresh_busy_at_select;
    int unsigned refresh_row;
    bit [1:0] refresh_busy_by_die;
    int unsigned refresh_row_by_die[2]='{default:0};
    longint unsigned rejected_address;
    int unsigned committed_words;
    longint unsigned read_pause_ck=0,read_page_pause_ck=0;
    int unsigned active_clock_stops=0;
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
  import hyperflash_pkg::*;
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
  int unsigned row_read_pause_ck=0; // HyperRAM64 whole CK cycles at a row crossing.
  int unsigned page_read_pause_ck=0; // HyperRAM64 whole CK cycles at a page crossing.
  bit fixed_latency;
  bit rwds_schedule[$];

  function automatic bit queue_rwds(input logic extra[$]);
    if(!extra.size() || 64'(rwds_schedule.size())+extra.size()>32'h7fffffff) return 0;
    foreach(extra[i]) if($isunknown(extra[i])) return 0;
    foreach(extra[i]) rwds_schedule.push_back(extra[i]);
    return 1;
  endfunction

  function automatic int unsigned pending_rwds();
    return rwds_schedule.size();
  endfunction
  realtime skew_ns=0.1;
  wire hyperflash_psc_in,hyperflash_psc_n_in;
  bit hyperflash_dcars_enabled,hyperflash_dcars_differential;
  realtime hyperflash_psc_rwds_delay_ns=0.1;
  realtime active_clock_stop_threshold_ns=0.0;
  bit mapped=0,hybrid=0;
  int unsigned wrap_words=16;
  int unsigned max_ck=0;
  int unsigned boundary_words;
  longint unsigned capacity_words=0;
  bit commit_on_cs=0;
  hyperbus_memory_pkg::memory_windows_t memory_windows;

  function automatic bit add_memory_window(input logic [31:0] low,high,
      input bit readable=1,writable=1,defer_writes=0);
    if(running || !hyperbus_memory_pkg::valid_window(memory_windows,low,high)) return 0;
    memory_windows.push_back('{low,high,readable,writable,defer_writes});
    return 1;
  endfunction
  longint unsigned rejected_bursts,rolled_back_bursts;
  function automatic bit crosses_region(input longint unsigned base,addr);
    if(!boundary_words) return 0;
    return base/boundary_words!=addr/boundary_words;
  endfunction
  time max_cs=0;
  typedef logic [15:0] flash_bank_t[bit [31:0]];
  flash_bank_t mem_words,reg_words,hyperflash_parameter_words;
  logic [15:0] fill_value='1;
  bit hyperram64,hyperram128,deep_sleep,array_invalid,hybrid_recovery;
  bit hyperflash;
  bit hyperflash_power_good=1,hyperflash_por_on_serve,hyperflash_por_active;
  wire hyperflash_rsto_n;
  bit [15:0] hyperflash_portime=FLASH_PORTIME_ERASED,hyperflash_portime_next;
  bit hyperflash_portime_written;
  embedded_operation_t hyperflash_portime_op;
  time hyperflash_por_clock=FLASH_POR_CLOCK_DEFAULT,hyperflash_portime_program_time=500us;
  flash_dpd_phase_t hyperflash_dpd_phase=FLASH_DPD_IDLE;
  realtime hyperflash_dpd_deadline;
  int unsigned hyperflash_sector_words;
  logic [15:0] hyperflash_id_image[$];
  hyperflash_pkg::id_cfi_state_t hyperflash_id;
  program_state_t hyperflash_program_cfg;
  ssr_state_t hyperflash_ssr;
  logic [15:0] hyperflash_ssr_words[SSR_WORDS];
  bit hyperflash_program_ssr,hyperflash_ssr_factory_rejected;
  protection_state_t hyperflash_protection;
  asp_state_t hyperflash_asp;
  bit [15:0] hyperflash_aspr=ASPR_RESET,hyperflash_aspr_next;
  logic [63:0] hyperflash_password='1,hyperflash_password_attempt;
  bit [3:0] hyperflash_password_programmed;
  bit [1:0] hyperflash_password_next,hyperflash_password_word_index;
  logic [15:0] hyperflash_password_word_value;
  asp_action_t hyperflash_asp_operation;
  embedded_operation_t hyperflash_asp_op;
  bit hyperflash_asp_failed,hyperflash_asp_protected;
  bit hyperflash_read_password_supported=1;
  time hyperflash_password_unlock_time=100us;
  ecc_state_t hyperflash_ecc;
  typedef struct packed {
    ecc_fault_t fault;
    bit programmed,disabled;
  } ecc_unit_t;
  ecc_unit_t hyperflash_ecc_units[flash_storage_key_t];
  bit hyperflash_ecc_detect_double=0,hyperflash_ecc_trap_single=0;
  bit hyperflash_ecc_corrected,hyperflash_ecc_double,hyperflash_ecc_trapped;
  bit [31:0] hyperflash_ecc_trap_address;
  bit [15:0] hyperflash_ecc_counter;
  interrupt_access_t hyperflash_irq_access=IRQ_NONE;
  bit [15:0] hyperflash_icr='1,hyperflash_isr='1;
  wire hyperflash_int_n;
  logic [15:0] hyperflash_vcr=ECC_VCR_RESET,hyperflash_nvcr=ECC_VCR_RESET;
  logic [15:0] hyperflash_active_cr=ECC_VCR_RESET,hyperflash_nvcr_next;
  bit hyperflash_use_config_timing,hyperflash_vcr_loaded,hyperflash_nvcr_updated;
  embedded_operation_t hyperflash_nvcr_op;
  bit hyperflash_nvcr_erase,hyperflash_nvcr_locked,hyperflash_nvcr_invalid;
  time hyperflash_nvcr_program_time=500us,hyperflash_nvcr_erase_time=2ms;
  bit hyperflash_program_ecc_rejected;
  bit hyperflash_dyb[flash_storage_key_t],hyperflash_ppb[flash_storage_key_t];
  bit hyperflash_ppb_locked;
  flash_storage_key_t hyperflash_ppb_sector;
  protection_action_t hyperflash_ppb_action;
  embedded_operation_t hyperflash_ppb_op;
  time hyperflash_ppb_program_time=200us,hyperflash_ppb_erase_time=2ms;
  time hyperflash_protection_error_time=20us;
  bit hyperflash_program_locked,hyperflash_erase_locked;
  time hyperflash_program_time=200us;
  time hyperflash_sector_erase_time=2ms,hyperflash_chip_erase_time=20ms;
  time hyperflash_parameter_erase_time=500us;
  time hyperflash_program_suspend_time=50us,hyperflash_erase_suspend_time=50us;
  embedded_operation_t hyperflash_program_op,hyperflash_erase_op;
  embedded_operation_t hyperflash_blank_op;
  embedded_operation_t hyperflash_ees_op;
  time hyperflash_ees_time=70us;
  bit hyperflash_ees_result;
  bit hyperflash_crc_active,hyperflash_crc_start_valid,hyperflash_crc_result_selected;
  bit [31:0] hyperflash_crc_first,hyperflash_crc_last;
  logic [31:0] hyperflash_crc_result;
  bit [31:0] hyperflash_crc_table[256];
  embedded_operation_t hyperflash_crc_op;
  time hyperflash_crc_setup_time=1us,hyperflash_crc_word_time=10ns;
  time hyperflash_crc_suspend_time=25us,hyperflash_crc_resume_time=25us;
  time hyperflash_crc_resuspend_gap=5us;
  realtime hyperflash_crc_suspend_allowed_at;
  typedef struct packed {
    bit complete;
    bit [31:0] first_word;
    int unsigned word_count;
  } erase_outcome_t;
  erase_outcome_t hyperflash_erase_history[flash_storage_key_t];
  bit hyperflash_erase_default;
  time hyperflash_blank_check_time=15ms;
  bit hyperflash_blank_non_erased,hyperflash_embedded_error;
  bit hyperflash_status_pending,hyperflash_chip_erase;
  flash_sector_t hyperflash_erasing;
  logic [15:0] hyperflash_status_errors=0;
  logic [15:0] hyperflash_program_data[$];

  assign hyperflash_rsto_n=(hyperflash && hyperflash_power_good && hyperflash_por_active) ? 1'b0 : 1'bz;
  assign hyperflash_int_n=(hyperflash && hyperflash_power_good && !hyperflash_por_active &&
                          rst_n===1 && hyperflash_dpd_phase==FLASH_DPD_IDLE && !hyperflash_icr[15] &&
                          (|(IRQ_EVENT_MASK & ~hyperflash_icr & ~hyperflash_isr))) ? 1'b0 : 1'bz;

  function automatic void hyperflash_latch_interrupt(input bit [15:0] source_mask);
    if(!hyperflash_icr[15])
      hyperflash_isr&=~(IRQ_EVENT_MASK & source_mask & ~hyperflash_icr);
  endfunction

  function automatic void reset_hyperflash_interrupts(input bit power_on);
    hyperflash_icr='1;
    hyperflash_isr=power_on ? ~ISR_POR : 16'hffff;
    hyperflash_irq_access=IRQ_NONE;
  endfunction

  function automatic bit configure_hyperflash(input longint unsigned words,
      input int unsigned sector_words,const ref logic [15:0] id_cfi_image[$]);
    if(running || hyperram64 || hyperram128 || !words || words>64'h100000000 ||
       sector_words<2048 || (sector_words & (sector_words-1)) || words%sector_words ||
       !(id_cfi_image.size() inside {[19:256]})) return 0;
    if({id_cfi_image[16][7:0],id_cfi_image[17][7:0],id_cfi_image[18][7:0]}!==24'h515259) return 0;
    mapped=1; hyperflash=1;
    capacity_words=words;
    hyperflash_sector_words=sector_words;
    hyperflash_portime=FLASH_PORTIME_ERASED;
    hyperflash_portime_written=0;
    hyperflash_portime_op.phase=OP_IDLE;
    hyperflash_dpd_phase=FLASH_DPD_IDLE;
    hyperflash_dpd_deadline=0;
    hyperflash_id_image=id_cfi_image;
    hyperflash_id='0;
    hyperflash_ssr='0;
    foreach(hyperflash_ssr_words[i]) hyperflash_ssr_words[i]=16'hffff;
    void'(configure_hyperflash_ssr_id(128'h5353525f53494d554c4154494f4e5f31));
    hyperflash_program_op.phase=OP_IDLE;
    hyperflash_erase_op.phase=OP_IDLE;
    hyperflash_blank_op.phase=OP_IDLE;
    hyperflash_ees_op.phase=OP_IDLE;
    hyperflash_erase_history.delete();
    hyperflash_erase_default=0;
    hyperflash_embedded_error=0;
    hyperflash_ppb_op.phase=OP_IDLE;
    hyperflash_protection='0;
    hyperflash_dyb.delete();
    hyperflash_ppb.delete();
    hyperflash_parameter_words.delete();
    hyperflash_ppb_locked=0;
    hyperflash_aspr=ASPR_RESET;
    hyperflash_password='1;
    hyperflash_password_programmed=0;
    hyperflash_password_next=0;
    reset_hyperflash_asp();
    hyperflash_ecc_units.delete();
    hyperflash_nvcr=ECC_VCR_RESET;
    hyperflash_nvcr_updated=0;
    reset_hyperflash_config();
    reset_hyperflash_ecc();
    reset_hyperflash_interrupts(1);
    reset_hyperflash_crc();
    foreach(hyperflash_crc_table[i]) begin
      bit [31:0] remainder;
      remainder=32'(i)<<24;
      repeat(8) remainder=(remainder<<1) ^ (remainder[31] ? FLASH_CRC_POLYNOMIAL : 32'h0);
      hyperflash_crc_table[i]=remainder;
    end
    return 1;
  endfunction

  function automatic bit configure_hyperflash_ssr_id(input logic [127:0] bench_id);
    if(running || !hyperflash || $isunknown(bench_id)) return 0;
    for(int i=0;i<SSR_ID_WORDS;i++) hyperflash_ssr_words[i]=bench_id[16*i+:16];
    return 1;
  endfunction

  function automatic void set_hyperflash_power_good(input bit power_good);
    hyperflash_power_good=power_good;
  endfunction

  function automatic bit configure_hyperflash_dcars(input bit enable,differential,
      input realtime psc_to_rwds_ns);
    if(running || !hyperflash || psc_to_rwds_ns<0.0) return 0;
    hyperflash_dcars_enabled=enable;
    hyperflash_dcars_differential=differential;
    hyperflash_psc_rwds_delay_ns=psc_to_rwds_ns;
    return 1;
  endfunction

  function automatic bit hyperflash_password_mode();
    return hyperflash_aspr[2:1]==2'b01;
  endfunction

  function automatic bit hyperflash_read_password_restricted();
    return hyperflash_password_mode() && !hyperflash_aspr[5] && hyperflash_ppb_locked;
  endfunction

  function automatic void reset_hyperflash_asp();
    hyperflash_asp='0;
    hyperflash_asp_op.phase=OP_IDLE;
    hyperflash_password_attempt=0;
    hyperflash_ppb_locked=hyperflash_password_mode();
  endfunction

  function automatic void start_hyperflash_asp(input asp_action_t action,input bit [31:0] address,
      input logic [15:0] value);
    hyperflash_asp_operation=action;
    hyperflash_asp_failed=0;
    hyperflash_asp_protected=0;
    case(action)
      ASP_PROGRAM_REGISTER: begin
        hyperflash_aspr_next=hyperflash_aspr & (value | ~ASPR_WRITABLE);
        hyperflash_asp_protected=hyperflash_aspr[2:1]!=2'b11;
        hyperflash_asp_failed=hyperflash_aspr_next[2:1]==2'b00 ||
            (!hyperflash_read_password_supported && !hyperflash_aspr_next[5]) ||
            (hyperflash_aspr_next[2:1]==2'b01 && !(&hyperflash_password_programmed));
      end
      ASP_PROGRAM_PASSWORD: begin
        hyperflash_password_word_index=address[1:0];
        hyperflash_password_word_value=value;
        hyperflash_asp_protected=hyperflash_password_mode();
        hyperflash_asp_failed=address!=32'(hyperflash_password_next);
      end
      ASP_UNLOCK_PASSWORD: begin
        hyperflash_asp_protected=!hyperflash_password_mode() ||
            hyperflash_password_attempt!==hyperflash_password;
        hyperflash_password_attempt=0;
      end
      default: return;
    endcase
    hyperflash_status_errors&=~(SR_PROGRAM_FAIL | SR_PROTECTION_FAIL);
    hyperflash_asp_op.phase=OP_RUNNING;
    hyperflash_asp_op.completion_time=$realtime+(action==ASP_UNLOCK_PASSWORD ?
        hyperflash_password_unlock_time : (hyperflash_asp_protected ?
        hyperflash_protection_error_time : hyperflash_program_time));
  endfunction

  function automatic bit hyperflash_ssr_locked(input int unsigned offset);
    logic [31:0] lock_words;
    lock_words={hyperflash_ssr_words[SSR_LOCK_HIGH],hyperflash_ssr_words[SSR_LOCK_LOW]};
    return !lock_words[offset/SSR_REGION_WORDS];
  endfunction

  function automatic void clear_hyperflash_ecc_status();
    hyperflash_ecc_corrected=0;
    hyperflash_ecc_double=0;
    hyperflash_ecc_trapped=0;
    hyperflash_ecc_trap_address=0;
  endfunction

  function automatic void reset_hyperflash_ecc();
    hyperflash_ecc='0;
    hyperflash_ecc_counter=0;
    clear_hyperflash_ecc_status();
  endfunction

  function automatic void reset_hyperflash_config();
    hyperflash_nvcr_op.phase=OP_IDLE;
    hyperflash_vcr=hyperflash_nvcr;
    hyperflash_active_cr=hyperflash_nvcr;
    hyperflash_vcr_loaded=0;
    if(hyperflash_nvcr_updated) hyperflash_use_config_timing=1;
  endfunction

  function automatic int unsigned hyperflash_configured_impedance(input bit vccq_3v);
    case(hyperflash_active_cr[14:12])
      3'd0: return vccq_3v?20:27;
      3'd1: return vccq_3v?71:117;
      3'd2: return vccq_3v?40:68;
      3'd3: return vccq_3v?27:45;
      3'd4: return vccq_3v?20:34;
      3'd5: return vccq_3v?16:27;
      3'd6: return vccq_3v?14:24;
      3'd7: return vccq_3v?12:20;
      default: return 0;
    endcase
  endfunction

  function automatic void start_hyperflash_nvcr(input bit erase,input logic [15:0] value);
    hyperflash_nvcr_erase=erase;
    hyperflash_nvcr_locked=!hyperflash_active_cr[11];
    hyperflash_nvcr_invalid=!erase && (!valid_flash_config(value) || (hyperflash_nvcr & value)!==value);
    hyperflash_nvcr_next=erase ? 16'hffff : value;
    hyperflash_status_errors&=~(SR_PROTECTION_FAIL | (erase?SR_ERASE_FAIL:SR_PROGRAM_FAIL));
    hyperflash_nvcr_op.phase=OP_RUNNING;
    hyperflash_nvcr_op.completion_time=$realtime+(hyperflash_nvcr_locked ?
        hyperflash_protection_error_time : (erase?hyperflash_nvcr_erase_time:hyperflash_nvcr_program_time));
  endfunction

  function automatic bit inject_hyperflash_ecc_fault(input logic [31:0] half_page_address,
      input logic [127:0] data_mask,input logic [7:0] syndrome_mask=0);
    ecc_unit_t unit_data;
    flash_storage_key_t key;
    if(!hyperflash || $isunknown({half_page_address,data_mask,syndrome_mask}) ||
       half_page_address[2:0]!=0 || 64'(half_page_address)>=capacity_words ||
       $countones({data_mask,syndrome_mask})>2) return 0;
    key=hyperflash_storage_at(half_page_address);
    unit_data=hyperflash_ecc_units.exists(key)?hyperflash_ecc_units[key]:'0;
    unit_data.fault.data_mask=data_mask;
    unit_data.fault.syndrome_mask=syndrome_mask;
    hyperflash_ecc_units[key]=unit_data;
    return 1;
  endfunction

  function automatic bit hyperflash_ecc_has_counter();
    return capacity_words!=64'h02000000;
  endfunction

  function automatic void observe_hyperflash_ecc(input bit [31:0] base,
      input ecc_unit_t unit_data,input bit allow_counter);
    int count;
    count=$countones(unit_data.fault);
    if(unit_data.disabled || !count || (count==2 && !hyperflash_ecc_detect_double && hyperflash_aspr[9])) return;
    hyperflash_ecc_corrected|=count==1;
    hyperflash_ecc_double|=count==2;
    hyperflash_latch_interrupt(count==2 ? IRQ_ECC_DOUBLE : IRQ_ECC_SINGLE);
    if(!hyperflash_ecc_trapped && (count==2 ||
       (hyperflash_ecc_has_counter() && (hyperflash_ecc_trap_single || !hyperflash_aspr[13])))) begin
      hyperflash_ecc_trap_address=base;
      hyperflash_ecc_trapped=1;
    end
    if(allow_counter && hyperflash_ecc_has_counter() && hyperflash_ecc_counter!=16'hffff)
      hyperflash_ecc_counter++;
  endfunction

  function automatic logic [15:0] read_hyperflash_ecc(input bit [31:0] address);
    bit [31:0] base;
    flash_storage_key_t key;
    ecc_unit_t unit_data;
    bit corrected;
    if(hyperflash_ecc.register_read) begin
      hyperflash_ecc.register_read=0;
      case(address[3:0])
        1: return hyperflash_ecc_trap_address[15:0];
        2: return hyperflash_ecc_trap_address[31:16];
        3: return hyperflash_ecc_has_counter()?hyperflash_ecc_counter:'x;
        default: return 'x;
      endcase
    end
    base={address[31:3],3'b000};
    key=hyperflash_storage_at(base);
    unit_data=hyperflash_ecc_units.exists(key)?hyperflash_ecc_units[key]:'0;
    observe_hyperflash_ecc(base,unit_data,0);
    corrected=!unit_data.disabled && $countones(unit_data.fault)==1;
    return {11'h0,hyperflash_ecc_double,hyperflash_ecc_corrected,
            corrected && (|unit_data.fault.syndrome_mask),
            corrected && (|unit_data.fault.data_mask),unit_data.disabled};
  endfunction

  function automatic flash_sector_t hyperflash_sector_at(input bit [31:0] address);
    return flash_sector_at(address,hyperflash_sector_words,capacity_words,hyperflash_active_cr[9:8]);
  endfunction

  function automatic flash_storage_key_t hyperflash_storage_at(input bit [31:0] address);
    return flash_word_key(address,hyperflash_sector_at(address));
  endfunction

  function automatic logic [15:0] hyperflash_array_value(input flash_storage_key_t key);
    bit [31:0] offset;
    offset=key[31:0];
    if(key[32]) return hyperflash_parameter_words.exists(offset)?hyperflash_parameter_words[offset]:16'hffff;
    return mem_words.exists(offset)?mem_words[offset]:16'hffff;
  endfunction

  function automatic logic [15:0] hyperflash_crc_word(input flash_storage_key_t key);
    flash_storage_key_t half_page;
    logic [15:0] value;
    ecc_unit_t unit_data;
    value=hyperflash_array_value(key);
    half_page={key[32:3],3'b000};
    if(hyperflash_ecc_units.exists(half_page)) begin
      unit_data=hyperflash_ecc_units[half_page];
      if(unit_data.disabled || $countones(unit_data.fault)>1)
        value^=unit_data.fault.data_mask[16*int'(key[2:0])+:16];
    end
    return value;
  endfunction

  function automatic logic [31:0] calculate_hyperflash_crc();
    logic [31:0] remainder;
    flash_sector_t sector;
    longint unsigned next_sector;
    remainder=0;
    next_sector=hyperflash_crc_first;
    for(longint unsigned address=hyperflash_crc_first;address<=64'(hyperflash_crc_last);address++) begin
      logic [15:0] value;
      if(address==next_sector) begin
        sector=hyperflash_sector_at(address[31:0]);
        next_sector=64'(sector.first_word)+sector.word_count;
      end
      value=hyperflash_crc_word(flash_word_key(address[31:0],sector));
      remainder=(remainder<<8) ^ hyperflash_crc_table[remainder[31:24]^value[15:8]];
      remainder=(remainder<<8) ^ hyperflash_crc_table[remainder[31:24]^value[7:0]];
    end
    return remainder;
  endfunction

  function automatic void close_hyperflash_crc();
    hyperflash_crc_active=0;
    hyperflash_crc_start_valid=0;
    hyperflash_crc_result_selected=0;
    hyperflash_crc_suspend_allowed_at=0;
    hyperflash_crc_op.phase=OP_IDLE;
  endfunction

  function automatic void reset_hyperflash_crc();
    close_hyperflash_crc();
    hyperflash_crc_first=0;
    hyperflash_crc_last=0;
    hyperflash_crc_result=0;
  endfunction

  function automatic bit hyperflash_sector_locked(input flash_storage_key_t key);
    return hyperflash_dyb.exists(key) || hyperflash_ppb.exists(key);
  endfunction

  function automatic bit hyperflash_erase_includes(input flash_storage_key_t key);
    bit [31:0] offset;
    flash_storage_key_t first_key,physical_sector;
    offset=key[31:0];
    if(hyperflash_chip_erase) begin
      physical_sector=key[32] ? {1'b1,offset-offset%FLASH_PARAMETER_SECTOR_WORDS} :
                               {1'b0,offset-offset%hyperflash_sector_words};
      return !hyperflash_sector_locked(physical_sector);
    end
    first_key=flash_word_key(hyperflash_erasing.first_word,hyperflash_erasing);
    return key>=first_key && key-first_key<hyperflash_erasing.word_count;
  endfunction

  function automatic erase_outcome_t hyperflash_last_erase(input flash_storage_key_t key);
    if(hyperflash_erase_history.exists(key)) return hyperflash_erase_history[key];
    return '{hyperflash_erase_default,key[31:0],
             key[32] ? FLASH_PARAMETER_SECTOR_WORDS : hyperflash_sector_words};
  endfunction

  function automatic void prepare_hyperflash_chip_erase();
    erase_outcome_t skipped[flash_storage_key_t];
    foreach(hyperflash_dyb[key]) skipped[key]=hyperflash_last_erase(key);
    foreach(hyperflash_ppb[key]) skipped[key]=hyperflash_last_erase(key);
    // The sparse entries preserve protected sectors while the default covers all other sectors.
    hyperflash_erase_history=skipped;
    hyperflash_erase_default=0;
  endfunction

  function automatic void start_hyperflash_ees(input flash_sector_t sector);
    erase_outcome_t last;
    flash_storage_key_t first;
    last=hyperflash_last_erase(sector.protection_key);
    first=flash_word_key(sector.first_word,sector);
    hyperflash_ees_result=last.complete && first[31:0]>=last.first_word &&
        (64'(first[31:0])-last.first_word+sector.word_count)<=last.word_count;
    hyperflash_status_errors&=~SR_ERASE_COMPLETE;
    hyperflash_status_pending=0;
    hyperflash_ees_op.phase=OP_RUNNING;
    hyperflash_ees_op.completion_time=$realtime+hyperflash_ees_time;
  endfunction

  function automatic logic [15:0] hyperflash_protection_value(input bit [31:0] address);
    bit dyb_locked,ppb_locked;
    flash_sector_t sector;
    sector=hyperflash_sector_at(address);
    dyb_locked=hyperflash_dyb.exists(sector.protection_key)!=0;
    ppb_locked=hyperflash_ppb.exists(sector.protection_key)!=0;
    if(hyperflash_protection.combined_read)
      return {13'h1fff,!ppb_locked,!dyb_locked,!(dyb_locked || ppb_locked)};
    case(hyperflash_protection.space)
      PROTECTION_DYB: return {15'h7fff,!dyb_locked};
      PROTECTION_PPB: return {15'h7fff,!ppb_locked};
      PROTECTION_PPB_LOCK: return {15'h7fff,!hyperflash_ppb_locked};
      default: return 'x;
    endcase
  endfunction

  function automatic int unsigned first_nonblank(const ref flash_bank_t bank,
      input bit [31:0] first_word,input int unsigned word_count);
    // Sparse, unwritten words already hold the erased value.
    foreach(bank[address])
      if(address>=first_word && address-first_word<word_count && bank[address]!==16'hffff)
        return address-first_word;
    return word_count;
  endfunction

  function automatic void start_hyperflash_blank_check(input flash_sector_t sector);
    int unsigned inspected,first_programmed;
    if(sector.protection_key[32])
      first_programmed=first_nonblank(hyperflash_parameter_words,sector.protection_key[31:0],sector.word_count);
    else first_programmed=first_nonblank(mem_words,sector.first_word,sector.word_count);
    hyperflash_blank_non_erased=first_programmed<sector.word_count;
    inspected=first_programmed+int'(hyperflash_blank_non_erased);
    hyperflash_status_errors&=~(SR_ERASE_FAIL | SR_PROTECTION_FAIL);
    hyperflash_status_pending=0;
    hyperflash_blank_op.completion_time=$realtime+
        realtime'(hyperflash_blank_check_time)*inspected/sector.word_count;
    hyperflash_blank_op.phase=OP_RUNNING;
  endfunction

  function automatic bit hyperflash_busy();
    return operation_busy(hyperflash_program_op) || operation_busy(hyperflash_erase_op) ||
           operation_busy(hyperflash_ppb_op) || operation_busy(hyperflash_blank_op) ||
           operation_busy(hyperflash_nvcr_op) || operation_busy(hyperflash_asp_op) ||
           operation_busy(hyperflash_ees_op) || operation_busy(hyperflash_crc_op) ||
           operation_busy(hyperflash_portime_op);
  endfunction

  function automatic void advance_hyperflash_operations();
    bit was_busy;
    was_busy=hyperflash_busy();
    if(advance_operation(hyperflash_crc_op,$realtime)) hyperflash_crc_result=calculate_hyperflash_crc();
    if(advance_operation(hyperflash_ees_op,$realtime) && hyperflash_ees_result)
      hyperflash_status_errors|=SR_ERASE_COMPLETE;
    if(advance_operation(hyperflash_portime_op,$realtime)) begin
      if(hyperflash_portime_written) hyperflash_status_errors|=SR_PROGRAM_FAIL | SR_PROTECTION_FAIL;
      else begin
        hyperflash_portime=hyperflash_portime_next;
        hyperflash_portime_written=1;
      end
    end
    if(advance_operation(hyperflash_blank_op,$realtime) && hyperflash_blank_non_erased) begin
      hyperflash_status_errors|=SR_ERASE_FAIL;
      hyperflash_embedded_error=1;
    end
    if(advance_operation(hyperflash_program_op,$realtime)) begin
      if(hyperflash_program_locked) hyperflash_status_errors|=SR_PROTECTION_FAIL | SR_PROGRAM_FAIL;
      else if(hyperflash_program_ecc_rejected || hyperflash_ssr_factory_rejected) begin
        hyperflash_status_errors|=SR_PROGRAM_FAIL;
        hyperflash_embedded_error=1;
      end else if(hyperflash_program_ssr) begin
        foreach(hyperflash_program_data[i]) begin
          int unsigned offset;
          offset=(hyperflash_program_cfg.first_word+i)%SSR_WORDS;
          if(offset>=SSR_ID_WORDS) hyperflash_ssr_words[offset]&=hyperflash_program_data[i];
        end
      end
      else foreach(hyperflash_program_data[i]) begin
        bit [31:0] address;
        flash_storage_key_t key,base;
        ecc_unit_t unit_data;
        logic [15:0] old_word;
        address=hyperflash_program_cfg.first_word+32'(i);
        key=hyperflash_storage_at(address);
        base={key[32:3],3'b000};
        if(i==0 || address[2:0]==0) begin
          unit_data=hyperflash_ecc_units.exists(base)?hyperflash_ecc_units[base]:'0;
          unit_data.disabled|=unit_data.programmed;
          unit_data.programmed=1;
          hyperflash_ecc_units[base]=unit_data;
        end
        old_word=hyperflash_array_value(key);
        if(key[32]) hyperflash_parameter_words[key[31:0]]=old_word & hyperflash_program_data[i];
        else store_memory_word(key[31:0],old_word & hyperflash_program_data[i]);
      end
      hyperflash_program_data.delete();
    end
    if(advance_operation(hyperflash_erase_op,$realtime)) begin
      if(hyperflash_erase_locked) hyperflash_status_errors|=SR_PROTECTION_FAIL | SR_ERASE_FAIL;
      else begin
        flash_storage_key_t affected[$];
        foreach(mem_words[address])
          if(hyperflash_erase_includes({1'b0,address})) affected.push_back({1'b0,address});
        foreach(hyperflash_parameter_words[offset])
          if(hyperflash_erase_includes({1'b1,offset})) affected.push_back({1'b1,offset});
        foreach(affected[i]) begin
          if(affected[i][32]) hyperflash_parameter_words.delete(affected[i][31:0]);
          else mem_words.delete(affected[i][31:0]);
        end
        affected.delete();
        foreach(hyperflash_ecc_units[base])
          if(hyperflash_erase_includes(base)) affected.push_back(base);
        foreach(affected[i]) hyperflash_ecc_units.delete(affected[i]);
        if(hyperflash_chip_erase) hyperflash_erase_default=1;
        else begin
          flash_storage_key_t first;
          first=flash_word_key(hyperflash_erasing.first_word,hyperflash_erasing);
          hyperflash_erase_history[hyperflash_erasing.protection_key]=
              '{1'b1,first[31:0],hyperflash_erasing.word_count};
        end
      end
    end
    if(advance_operation(hyperflash_ppb_op,$realtime)) begin
      if(hyperflash_ppb_locked)
        hyperflash_status_errors|=SR_PROTECTION_FAIL |
            (hyperflash_ppb_action==PROTECTION_SET ? SR_PROGRAM_FAIL : SR_ERASE_FAIL);
      else if(hyperflash_ppb_action==PROTECTION_SET) hyperflash_ppb[hyperflash_ppb_sector]=1;
      else hyperflash_ppb.delete();
    end
    if(advance_operation(hyperflash_nvcr_op,$realtime)) begin
      if(hyperflash_nvcr_locked || hyperflash_nvcr_invalid) begin
        hyperflash_status_errors|=hyperflash_nvcr_erase?SR_ERASE_FAIL:SR_PROGRAM_FAIL;
        if(hyperflash_nvcr_locked) hyperflash_status_errors|=SR_PROTECTION_FAIL;
        else hyperflash_embedded_error=1;
      end else begin
        hyperflash_nvcr_updated|=hyperflash_nvcr!=hyperflash_nvcr_next;
        hyperflash_nvcr=hyperflash_nvcr_next;
        if(!hyperflash_vcr_loaded) hyperflash_vcr=hyperflash_nvcr;
      end
    end
    if(advance_operation(hyperflash_asp_op,$realtime)) begin
      if(hyperflash_asp_protected) hyperflash_status_errors|=SR_PROGRAM_FAIL | SR_PROTECTION_FAIL;
      else if(hyperflash_asp_failed) begin
        hyperflash_status_errors|=SR_PROGRAM_FAIL;
        hyperflash_embedded_error=1;
      end else case(hyperflash_asp_operation)
        ASP_PROGRAM_REGISTER: hyperflash_aspr=hyperflash_aspr_next;
        ASP_PROGRAM_PASSWORD: begin
          hyperflash_password[16*int'(hyperflash_password_word_index)+:16]&=hyperflash_password_word_value;
          hyperflash_password_programmed[hyperflash_password_word_index]=1;
          hyperflash_password_next++;
        end
        ASP_UNLOCK_PASSWORD: hyperflash_ppb_locked=0;
        default: ;
      endcase
    end
    if(was_busy && !hyperflash_busy()) hyperflash_latch_interrupt(IRQ_READY);
  endfunction

  always @(posedge clk)
    if(rst_n===1 && hyperflash && hyperflash_power_good && !hyperflash_por_active)
      advance_hyperflash_operations();

  function automatic void accept_hyperflash_crc_write(input packet q);
    crc_action_t action;
    if(q.code) return;
    action=decode_flash_crc_command(q.address[31:0],q.data);
    if(operation_busy(hyperflash_crc_op) && !(action inside {CRC_READ_SR,CRC_SUSPEND,CRC_EXIT}))
      action=CRC_INVALID;
    if(hyperflash_crc_op.phase==OP_SUSPENDED && !(action inside {CRC_READ_SR,CRC_RESUME,CRC_EXIT}))
      action=CRC_INVALID;
    case(action)
      CRC_READ_SR: hyperflash_status_pending=1;
      CRC_CLEAR_SR: begin
        hyperflash_status_pending=0;
        hyperflash_status_errors=0;
      end
      CRC_LOAD_START: begin
        hyperflash_crc_first=q.address[31:0];
        hyperflash_crc_start_valid=1;
        hyperflash_crc_result_selected=0;
      end
      CRC_LOAD_END: begin
        hyperflash_crc_last=q.address[31:0];
        hyperflash_crc_result_selected=0;
        hyperflash_status_pending=0;
        hyperflash_status_errors&=~SR_BUFFER_ABORT;
        if(!hyperflash_crc_start_valid || q.address<64'(hyperflash_crc_first)+2) begin
          hyperflash_status_errors|=SR_BUFFER_ABORT;
          hyperflash_crc_result='x;
        end else begin
          hyperflash_crc_result=0;
          hyperflash_crc_op.phase=OP_RUNNING;
          hyperflash_crc_op.completion_time=$realtime+hyperflash_crc_setup_time+
              realtime'(hyperflash_crc_word_time)*(q.address-64'(hyperflash_crc_first)+1);
          hyperflash_crc_suspend_allowed_at=$realtime;
          advance_hyperflash_operations();
        end
      end
      CRC_SUSPEND: if(hyperflash_crc_op.phase==OP_RUNNING && $realtime>=hyperflash_crc_suspend_allowed_at) begin
        hyperflash_crc_op.phase=OP_SUSPEND_PENDING;
        hyperflash_crc_op.suspend_time=$realtime+hyperflash_crc_suspend_time;
        advance_hyperflash_operations();
      end else q.code[5]=1;
      CRC_RESUME: if(hyperflash_crc_op.phase==OP_SUSPENDED) begin
        hyperflash_crc_op.phase=OP_RUNNING;
        hyperflash_crc_op.completion_time=$realtime+hyperflash_crc_resume_time+
                                            hyperflash_crc_op.remaining_time;
        hyperflash_crc_suspend_allowed_at=$realtime+hyperflash_crc_resume_time+hyperflash_crc_resuspend_gap;
      end else q.code[5]=1;
      CRC_SELECT_RESULT: hyperflash_crc_result_selected=1;
      CRC_EXIT: begin
        if(operation_busy(hyperflash_crc_op)) hyperflash_latch_interrupt(IRQ_READY);
        close_hyperflash_crc();
        hyperflash_status_pending=0;
        hyperflash_status_errors=0;
      end
      default: q.code[5]=1;
    endcase
  endfunction

  function automatic void accept_hyperflash_write(input packet q);
    flash_action_t action;
    protection_action_t protection_action;
    ecc_action_t ecc_action;
    asp_action_t asp_action;
    interrupt_access_t irq_access;
    flash_sector_t sector;
    if(hyperflash_crc_active) begin
      accept_hyperflash_crc_write(q);
      return;
    end
    if(operation_busy(hyperflash_blank_op) || operation_busy(hyperflash_ees_op) ||
       hyperflash_embedded_error) begin
      if(q.code || q.count!=1) return;
      if(q.address[10:0]==UNLOCK_FIRST[10:0] && q.data[0][7:0]===8'h70) action=CMD_STATUS;
      else if(hyperflash_embedded_error && q.data[0][7:0] inside {8'hf0,8'hff}) action=CMD_RESET;
      else if(hyperflash_embedded_error && q.address[10:0]==UNLOCK_FIRST[10:0] &&
              q.data[0][7:0]===8'h71) action=CMD_CLEAR;
      else begin
        q.code[5]=1;
        return;
      end
    end else if(operation_busy(hyperflash_program_op) || operation_busy(hyperflash_erase_op) ||
       operation_busy(hyperflash_ppb_op) || operation_busy(hyperflash_nvcr_op) ||
       operation_busy(hyperflash_asp_op) || operation_busy(hyperflash_portime_op) ||
       hyperflash_program_op.phase==OP_SUSPENDED) begin
      if(q.code || q.count!=1) return;
      if(q.address[10:0]==UNLOCK_FIRST[10:0] && q.data[0][7:0]===8'h70) action=CMD_STATUS;
      else if(operation_busy(hyperflash_ppb_op) || operation_busy(hyperflash_nvcr_op) ||
              operation_busy(hyperflash_asp_op) || operation_busy(hyperflash_portime_op) ||
              (operation_busy(hyperflash_program_op) &&
               (hyperflash_program_locked || hyperflash_program_ecc_rejected || hyperflash_program_ssr)) ||
              (operation_busy(hyperflash_erase_op) && hyperflash_erase_locked)) action=CMD_INVALID;
      else if(hyperflash_program_op.phase==OP_SUSPENDED && q.data[0][7:0] inside {8'hf0,8'hff})
        action=CMD_RESET;
      else action=operation_control(q.data[0][7:0]);
      if(action==CMD_INVALID) begin
        if(hyperflash_program_op.phase==OP_SUSPENDED) begin
          if(q.data[0][7:0] inside {8'ha0,8'h25}) hyperflash_status_errors|=SR_PROGRAM_FAIL;
          if(q.data[0][7:0]===8'h80) hyperflash_status_errors|=SR_ERASE_FAIL;
        end
        q.code[5]=1;
        return;
      end
    end else if(q.code) begin
      hyperflash_irq_access=IRQ_NONE;
      hyperflash_protection.step=PROTECTION_IDLE;
      hyperflash_protection.combined_read=0;
      hyperflash_ecc.register_read=0;
      hyperflash_asp.step=ASP_IDLE;
      hyperflash_asp.supplied=0;
      hyperflash_password_attempt=0;
      hyperflash_ssr.legacy_exit_pending=0;
      hyperflash_ssr.decode.unlock_step=0;
      if(hyperflash_ecc.space inside {ECC_VCR_LOAD,ECC_VCR_READ,FLASH_NVCR_LOAD,FLASH_NVCR_READ,
                                     FLASH_PORTIME_READ,FLASH_PORTIME_LOAD})
        hyperflash_ecc='0;
      action=abort_program_sequence(hyperflash_program_cfg);
    end else if(hyperflash_ssr.active) begin
      action=decode_ssr_command(hyperflash_ssr,hyperflash_program_cfg,q.address[31:0],
                                q.data,hyperflash_sector_words,capacity_words,hyperflash_active_cr[9:8]);
    end else if(!hyperflash_read_password_restricted() &&
                hyperflash_irq_access==IRQ_NONE && hyperflash_ecc.space==ECC_ARRAY &&
                hyperflash_protection.space==PROTECTION_ARRAY &&
                enter_ssr(hyperflash_ssr,hyperflash_id,hyperflash_program_cfg,q.address[31:0],
                          q.data,hyperflash_sector_words,capacity_words,hyperflash_active_cr[9:8])) begin
      hyperflash_status_pending=0;
      return;
    end else begin
      if(!hyperflash_read_password_restricted() && hyperflash_erase_op.phase==OP_IDLE &&
         hyperflash_ecc.space==ECC_ARRAY && hyperflash_asp.space==ASP_ARRAY &&
         hyperflash_protection.space==PROTECTION_ARRAY && hyperflash_irq_access==IRQ_NONE &&
         enter_flash_crc(hyperflash_id,hyperflash_program_cfg,q.address[31:0],q.data)) begin
        hyperflash_crc_active=1;
        hyperflash_status_pending=0;
        return;
      end
      if(hyperflash_erase_op.phase!=OP_SUSPENDED && hyperflash_ecc.space==ECC_ARRAY &&
         hyperflash_protection.space==PROTECTION_ARRAY && hyperflash_irq_access==IRQ_NONE) begin
        asp_action=decode_asp_command(hyperflash_asp,hyperflash_id,hyperflash_program_cfg,
            q.address[31:0],q.data,hyperflash_read_password_restricted());
        if(asp_action!=ASP_OTHER) begin
          hyperflash_status_pending=asp_action==ASP_READ_SR;
          case(asp_action)
            ASP_PROGRAM_REGISTER,ASP_PROGRAM_PASSWORD,ASP_UNLOCK_PASSWORD: begin
              start_hyperflash_asp(asp_action,q.address[31:0],q.data[0][15:0]);
              advance_hyperflash_operations();
            end
            ASP_PASSWORD_WORD: hyperflash_password_attempt[16*int'(q.address[1:0])+:16]=q.data[0][15:0];
            ASP_CLEAR_SR: hyperflash_status_errors=0;
            ASP_INVALID: begin
              q.code[5]=1;
              hyperflash_status_errors|=SR_PROGRAM_FAIL;
              hyperflash_password_attempt=0;
            end
            default: if(hyperflash_asp.step==ASP_UNLOCK_COUNT || hyperflash_asp.space!=ASP_PASSWORD)
              hyperflash_password_attempt=0;
          endcase
          return;
        end
      end
      if(hyperflash_read_password_restricted()) begin
        case(q.data[0][7:0])
          8'haa,8'h55,8'h90,8'h98,8'h70,8'h71,8'hf0,8'hff: if(q.count!=1) begin
            q.code[5]=1;
            return;
          end
          8'h00: if(q.count!=1 || hyperflash_protection.space!=PROTECTION_PPB_LOCK ||
                    hyperflash_protection.step!=PROTECTION_EXIT) begin
            q.code[5]=1;
            return;
          end
          default: begin
            hyperflash_id.unlock_step=0;
            q.code[5]=1;
            return;
          end
        endcase
      end
      if(hyperflash_erase_op.phase!=OP_SUSPENDED) begin
        if(hyperflash_protection.space==PROTECTION_ARRAY) begin
          irq_access=hyperflash_irq_access;
          if(irq_access!=IRQ_NONE) begin
            hyperflash_irq_access=IRQ_NONE;
            if(q.count!=1) q.code[5]=1;
            else case(irq_access)
              IRQ_LOAD_ICR: begin
                if($isunknown(q.data[0][15:0] & ICR_WRITABLE)) q.code[5]=1;
                else begin
                  hyperflash_icr=q.data[0][15:0] | ~ICR_WRITABLE;
                  if(hyperflash_icr[15]) hyperflash_isr='1;
                  else hyperflash_isr|=hyperflash_icr & IRQ_EVENT_MASK;
                end
              end
              IRQ_CLEAR_ISR: begin
                if($isunknown(q.data[0][15:0] & ISR_WRITABLE)) q.code[5]=1;
                else hyperflash_isr|=q.data[0][15:0] & ISR_WRITABLE;
              end
              default: begin
                if(q.data[0][7:0]!==8'hf0 && q.data[0][7:0]!==8'hff) q.code[5]=1;
              end
            endcase
            return;
          end
          if(hyperflash_ecc.space==ECC_ARRAY) begin
            hyperflash_irq_access=decode_interrupt_entry(hyperflash_id,hyperflash_program_cfg,
                                                        q.address[31:0],q.data);
            if(hyperflash_irq_access!=IRQ_NONE) begin
              hyperflash_status_pending=0;
              return;
            end
          end
          ecc_action=decode_ecc_command(hyperflash_ecc,hyperflash_id,hyperflash_program_cfg,
                                        q.address[31:0],q.data);
          if(ecc_action!=ECC_OTHER) begin
            hyperflash_status_pending=0;
            case(ecc_action)
              ECC_EXIT: clear_hyperflash_ecc_status();
              ECC_CLEAR_COUNTER: if(hyperflash_ecc_has_counter()) hyperflash_ecc_counter=0;
              ECC_LOAD_VCR: begin
                if(!hyperflash_active_cr[11] || !valid_flash_config(q.data[0][15:0])) q.code[5]=1;
                else begin
                  hyperflash_vcr=q.data[0][15:0];
                  hyperflash_vcr[10]&=hyperflash_active_cr[10];
                  hyperflash_active_cr=hyperflash_vcr;
                  hyperflash_vcr_loaded=1;
                  hyperflash_use_config_timing=1;
                end
              end
              FLASH_LOAD_NVCR,FLASH_ERASE_NVCR: begin
                start_hyperflash_nvcr(ecc_action==FLASH_ERASE_NVCR,q.data[0][15:0]);
                advance_hyperflash_operations();
              end
              FLASH_LOAD_PORTIME: begin
                if($isunknown(q.data[0][15:0])) q.code[5]=1;
                else begin
                  hyperflash_portime_next=q.data[0][15:0];
                  hyperflash_status_errors&=~(SR_PROGRAM_FAIL | SR_PROTECTION_FAIL);
                  hyperflash_portime_op.phase=OP_RUNNING;
                  hyperflash_portime_op.completion_time=$realtime+(hyperflash_portime_written ?
                      hyperflash_protection_error_time : hyperflash_portime_program_time);
                  advance_hyperflash_operations();
                end
              end
              ECC_INVALID: q.code[5]=1;
              default: ;
            endcase
            return;
          end
        end
        protection_action=decode_protection_command(hyperflash_protection,hyperflash_id,
            hyperflash_program_cfg,q.address[31:0],q.data);
        if(protection_action!=PROTECTION_OTHER) begin
          sector=hyperflash_sector_at(q.address[31:0]);
          case(protection_action)
            PROTECTION_SET,PROTECTION_CLEAR,PROTECTION_ERASE_ALL: begin
              if(hyperflash_protection.space==PROTECTION_DYB) begin
                if(protection_action==PROTECTION_SET) hyperflash_dyb[sector.protection_key]=1;
                else hyperflash_dyb.delete(sector.protection_key);
              end else if(hyperflash_protection.space==PROTECTION_PPB_LOCK) hyperflash_ppb_locked=1;
              else begin
                hyperflash_ppb_sector=sector.protection_key;
                hyperflash_ppb_action=protection_action;
                hyperflash_status_errors&=~(SR_PROTECTION_FAIL |
                    (protection_action==PROTECTION_SET ? SR_PROGRAM_FAIL : SR_ERASE_FAIL));
                hyperflash_ppb_op.phase=OP_RUNNING;
                hyperflash_ppb_op.completion_time=$realtime+(hyperflash_ppb_locked ?
                    hyperflash_protection_error_time : (protection_action==PROTECTION_SET ?
                    hyperflash_ppb_program_time : hyperflash_ppb_erase_time));
                advance_hyperflash_operations();
              end
            end
            PROTECTION_READ_SR: hyperflash_status_pending=1;
            PROTECTION_CLEAR_SR: begin
              hyperflash_status_pending=0;
              hyperflash_status_errors=0;
            end
            PROTECTION_INVALID: q.code[5]=1;
            default: hyperflash_status_pending=0;
          endcase
          return;
        end
      end
      action=decode_flash_command(hyperflash_id,hyperflash_program_cfg,q.address[31:0],
                                 q.data,hyperflash_sector_words,capacity_words,hyperflash_active_cr[9:8]);
    end
    case(action)
      CMD_STATUS: hyperflash_status_pending=1;
      CMD_CLEAR,CMD_RESET: begin
        if(action==CMD_RESET) begin
          hyperflash_ssr='0;
          hyperflash_asp='0;
          hyperflash_password_attempt=0;
        end
        hyperflash_embedded_error=0;
        hyperflash_status_pending=0;
        hyperflash_status_errors=0;
        if(hyperflash_program_op.phase==OP_IDLE) hyperflash_program_data.delete();
      end
      CMD_BUFFER_SETUP: hyperflash_program_data.delete();
      CMD_BLANK_CHECK: begin
        if(hyperflash_erase_op.phase!=OP_IDLE) q.code[5]=1;
        else begin
          start_hyperflash_blank_check(hyperflash_sector_at(q.address[31:0]));
          advance_hyperflash_operations();
        end
      end
      CMD_EVALUATE_ERASE_STATUS: begin
        if(hyperflash_erase_op.phase!=OP_IDLE) q.code[5]=1;
        else begin
          start_hyperflash_ees(hyperflash_sector_at(q.address[31:0]));
          advance_hyperflash_operations();
        end
      end
      CMD_ENTER_DPD: begin
        if(hyperflash_erase_op.phase!=OP_IDLE || hyperflash_status_pending) q.code[5]=1;
        else begin
          hyperflash_status_pending=0;
          hyperflash_dpd_phase=FLASH_DPD_ENTRY;
          hyperflash_dpd_deadline=$realtime+FLASH_DPD_ENTRY_TIME;
          q.hyperflash_dpd_event=FLASH_DPD_ACCEPT_ENTRY;
        end
      end
      CMD_BUFFER_DATA: hyperflash_program_data.push_back(q.data[0][15:0]);
      CMD_WORD_DATA,CMD_BUFFER_START: begin
        sector=hyperflash_sector_at(hyperflash_program_cfg.first_word);
        if(!hyperflash_ssr.active && hyperflash_erase_op.phase==OP_SUSPENDED &&
           sector.protection_key==hyperflash_erasing.protection_key) begin
          hyperflash_status_errors|=SR_PROGRAM_FAIL;
          hyperflash_program_data.delete();
          q.code[5]=1;
          return;
        end
        if(action==CMD_WORD_DATA) begin
          hyperflash_program_data.delete();
          foreach(q.data[i]) hyperflash_program_data.push_back(q.data[i][15:0]);
        end
        if(hyperflash_ssr.active && !hyperflash_active_cr[10]) begin
          hyperflash_program_data.delete();
          return;
        end
        hyperflash_program_op.phase=OP_RUNNING;
        hyperflash_status_errors&=~(SR_PROTECTION_FAIL | SR_PROGRAM_FAIL);
        hyperflash_program_ssr=hyperflash_ssr.active;
        hyperflash_program_locked=0;
        hyperflash_program_ecc_rejected=0;
        hyperflash_ssr_factory_rejected=0;
        if(hyperflash_program_ssr) begin
          foreach(hyperflash_program_data[i]) begin
            int unsigned offset;
            offset=(hyperflash_program_cfg.first_word+i)%SSR_WORDS;
            if(offset<SSR_ID_WORDS && hyperflash_program_data[i]!==16'hffff)
              hyperflash_ssr_factory_rejected=1;
            else if(hyperflash_ssr_locked(offset)) hyperflash_program_locked=1;
          end
        end else begin
          hyperflash_program_locked=hyperflash_sector_locked(sector.protection_key);
        end
        if(!hyperflash_program_ssr && (hyperflash_ecc_detect_double || !hyperflash_aspr[9])) begin
          foreach(hyperflash_program_data[i]) begin
            bit [31:0] address;
            flash_storage_key_t base;
            address=hyperflash_program_cfg.first_word+32'(i);
            base=hyperflash_storage_at({address[31:3],3'b000});
            if((i==0 || address[2:0]==0) && hyperflash_ecc_units.exists(base) &&
               hyperflash_ecc_units[base].programmed) begin
              hyperflash_program_ecc_rejected=1;
              break;
            end
          end
        end
        hyperflash_program_op.completion_time=$realtime+(hyperflash_program_locked ?
            hyperflash_protection_error_time : hyperflash_program_time);
        advance_hyperflash_operations();
      end
      CMD_SECTOR_ERASE,CMD_CHIP_ERASE: begin
        if(hyperflash_erase_op.phase!=OP_IDLE || hyperflash_program_op.phase!=OP_IDLE) begin
          hyperflash_status_errors|=SR_ERASE_FAIL;
          q.code[5]=1;
          return;
        end
        hyperflash_chip_erase=(action==CMD_CHIP_ERASE);
        hyperflash_erasing=hyperflash_sector_at(q.address[31:0]);
        if(hyperflash_chip_erase) prepare_hyperflash_chip_erase();
        else hyperflash_erase_history[hyperflash_erasing.protection_key]='0;
        hyperflash_status_errors&=~(SR_PROTECTION_FAIL | SR_ERASE_FAIL);
        hyperflash_erase_locked=!hyperflash_chip_erase && hyperflash_sector_locked(hyperflash_erasing.protection_key);
        hyperflash_erase_op.phase=OP_RUNNING;
        hyperflash_erase_op.completion_time=$realtime+(hyperflash_erase_locked ?
            hyperflash_protection_error_time :
            (hyperflash_chip_erase ? hyperflash_chip_erase_time :
             (hyperflash_erasing.protection_key[32] ? hyperflash_parameter_erase_time :
              hyperflash_sector_erase_time)));
        advance_hyperflash_operations();
      end
      CMD_PROGRAM_SUSPEND: if(hyperflash_program_op.phase==OP_RUNNING) begin
        hyperflash_program_op.phase=OP_SUSPEND_PENDING;
        hyperflash_program_op.suspend_time=$realtime+hyperflash_program_suspend_time;
        advance_hyperflash_operations();
      end
      CMD_ERASE_SUSPEND: if(hyperflash_erase_op.phase==OP_RUNNING && !hyperflash_chip_erase) begin
        hyperflash_erase_op.phase=OP_SUSPEND_PENDING;
        hyperflash_erase_op.suspend_time=$realtime+hyperflash_erase_suspend_time;
        advance_hyperflash_operations();
      end
      CMD_PROGRAM_RESUME: if(hyperflash_program_op.phase==OP_SUSPENDED) begin
        hyperflash_program_op.phase=OP_RUNNING;
        hyperflash_program_op.completion_time=$realtime+hyperflash_program_op.remaining_time;
      end
      CMD_ERASE_RESUME: if(hyperflash_erase_op.phase==OP_SUSPENDED && hyperflash_program_op.phase==OP_IDLE) begin
        hyperflash_erase_op.phase=OP_RUNNING;
        hyperflash_erase_op.completion_time=$realtime+hyperflash_erase_op.remaining_time;
      end
      CMD_BUFFER_ABORT,CMD_INVALID: begin
        if(action==CMD_BUFFER_ABORT) begin
          hyperflash_status_errors|=SR_PROGRAM_FAIL | SR_BUFFER_ABORT;
          hyperflash_program_data.delete();
        end
        else if(hyperflash_program_cfg.phase==PROGRAM_IDLE && !hyperflash_program_cfg.aborted)
          hyperflash_status_errors|=SR_PROGRAM_FAIL;
        hyperflash_id.unlock_step=0;
        q.code[5]=1;
      end
      default: ;
    endcase
  endfunction
  import hyperram64_pkg::*;
  realtime nominal_refresh_ns=4000.0,next_refresh_ns,entry_ns,ready_ns;
  realtime refresh_busy_duration_ns,refresh_busy_until_ns,refresh_idle_since_ns;
  longint unsigned refresh_rows_started;
  localparam int unsigned HYPERRAM64_ROWS=8192, PASR_PART_WORDS=DIE_WORDS/8;
  int unsigned refresh_cursor,refresh_active_row;
  realtime upper_nominal_refresh_ns=4000.0,upper_refresh_busy_duration_ns,upper_refresh_offset_ns;
  realtime upper_next_refresh_ns,upper_refresh_busy_until_ns;
  longint unsigned upper_refresh_rows_started;
  int unsigned upper_refresh_cursor,upper_refresh_active_row;
  realtime pasr_retention_ns=64000000.0;
  bit [7:0] pasr_excluded='0,pasr_fill_expired='0;
  realtime pasr_excluded_since[8],pasr_last_write[bit [31:0]];
  logic [15:0] id_word0=16'h0c81,id_word1=0;

  function automatic void update_cr0(logic [15:0] value);
    reg_words[CR0]=value;
    fixed_latency=value[3]; latency=latency_of(value);
    hybrid=!value[2]; wrap_words=wrap_of(value);
    if(!value[15]) begin
      deep_sleep=1; entry_ns=$realtime;
      mem_words.delete(); pasr_last_write.delete(); array_invalid=1;
    end
  endfunction
  function automatic void expire_pasr(input realtime now_ns);
    bit [7:0] overdue;
    overdue='0;
    foreach(pasr_excluded_since[i])
      overdue[i]=pasr_excluded[i] && now_ns-pasr_excluded_since[i]>=pasr_retention_ns;
    if(!overdue) return;
    pasr_fill_expired|=overdue;
    foreach(mem_words[addr]) begin
      int unsigned partition;
      realtime since_ns;
      partition=addr/PASR_PART_WORDS;
      if(partition>=8 || !overdue[partition]) continue;
      since_ns=pasr_last_write.exists(addr)?pasr_last_write[addr]:pasr_excluded_since[partition];
      if(now_ns-since_ns>=pasr_retention_ns) begin
        mem_words[addr]='x;
        pasr_last_write.delete(addr);
      end
    end
  endfunction

  function automatic void select_pasr(input bit [2:0] selection,input realtime now_ns);
    bit [7:0] excluded;
    int unsigned first,limit;
    expire_pasr(now_ns);
    first=pasr_first(selection,8);
    limit=first+pasr_size(selection,8);
    foreach(pasr_excluded_since[i]) begin
      excluded[i]=i<first || i>=limit;
      if(excluded[i] && !pasr_excluded[i]) pasr_excluded_since[i]=now_ns;
    end
    foreach(pasr_last_write[addr])
      if(!excluded[addr/PASR_PART_WORDS]) pasr_last_write.delete(addr);
    if(pasr_excluded!=excluded) refresh_cursor=0;
    pasr_excluded=excluded;
  endfunction

  function automatic void store_memory_word(input bit [31:0] addr,input logic [15:0] data);
    int unsigned partition;
    mem_words[addr]=data;
    partition=addr/PASR_PART_WORDS;
    if(partition<8 && pasr_excluded[partition]) pasr_last_write[addr]=$realtime;
  endfunction

  function automatic void restart_refresh(input realtime from_ns);
    refresh_cursor=0; refresh_active_row=0;
    next_refresh_ns=from_ns+refresh_ns(reg_words[CR1],nominal_refresh_ns);
    refresh_idle_since_ns=from_ns;
    refresh_busy_until_ns=from_ns;
    upper_refresh_cursor=0; upper_refresh_active_row=0;
    upper_refresh_busy_until_ns=from_ns;
    if(hyperram128)
      upper_next_refresh_ns=from_ns+upper_refresh_offset_ns+
                            refresh_ns(reg_words[UPPER_DIE+CR1],upper_nominal_refresh_ns);
  endfunction

  // Account for refreshes since the last CS release without running a timer process.
  // An operation due while the array was selected starts in the next idle interval.
  function automatic bit advance_refresh(input realtime selected_ns,
      input logic [15:0] cr1,input realtime nominal_ns,busy_duration_ns,
      ref realtime next_ns,busy_until_ns,
      ref int unsigned cursor,active_row,ref longint unsigned rows_started,
      output int unsigned row);
    realtime first_ns,period_ns,last_ns;
    longint unsigned starts;
    int unsigned row_count;
    row_count=pasr_size(cr1[4:2],HYPERRAM64_ROWS);
    if(row_count && selected_ns>refresh_idle_since_ns) begin
      first_ns=next_ns>refresh_idle_since_ns?next_ns:refresh_idle_since_ns;
      if(first_ns<=selected_ns) begin
        period_ns=refresh_ns(cr1,nominal_ns);
        starts=1+longint'($floor((selected_ns-first_ns)/period_ns));
        last_ns=first_ns+(starts-1)*period_ns;
        rows_started+=starts;
        active_row=pasr_first(cr1[4:2],HYPERRAM64_ROWS)+(cursor+starts-1)%row_count;
        cursor=(cursor+starts)%row_count;
        busy_until_ns=last_ns+busy_duration_ns;
        next_ns=last_ns+period_ns;
      end
    end
    row=0;
    if(selected_ns>=busy_until_ns) return 0;
    row=active_row;
    return 1;
  endfunction

  function automatic bit refresh_at_select(input realtime selected_ns,output int unsigned row);
    return advance_refresh(selected_ns,reg_words[CR1],nominal_refresh_ns,refresh_busy_duration_ns,
                           next_refresh_ns,refresh_busy_until_ns,
                           refresh_cursor,refresh_active_row,refresh_rows_started,row);
  endfunction

  function automatic void reset_registers();
    select_pasr(3'b000,$realtime);
    deep_sleep=0; hybrid_recovery=0; ready_ns=0;
    reg_words[ID0]=id_word0; reg_words[ID1]=id_word1;
    update_cr0(RESET_CR0); reg_words[CR1]=RESET_CR1;
    if(hyperram128) begin
      reg_words[ID0]={2'b00,id_word0[13],5'd13,id_word0[7:0]};
      reg_words[UPPER_DIE+ID0]={2'b01,id_word0[13],5'd13,id_word0[7:0]};
      reg_words[UPPER_DIE+ID1]=id_word1;
      reg_words[UPPER_DIE+CR0]=RESET_CR0;
      reg_words[UPPER_DIE+CR1]=RESET_CR1;
    end
    refresh_rows_started=0;
    upper_refresh_rows_started=0;
    restart_refresh($realtime);
  endfunction
  function automatic bit configure_hyperram64(input realtime refresh_period_ns=4000.0,
      input realtime row_refresh_busy_ns=0.0,input realtime retention_ns=64000000.0);
    if(running || refresh_period_ns<=0 || row_refresh_busy_ns<0 ||
       row_refresh_busy_ns>=refresh_period_ns || retention_ns<0) return 0;
    hyperram64=1; hyperram128=0; mapped=1; nominal_refresh_ns=refresh_period_ns;
    refresh_busy_duration_ns=row_refresh_busy_ns; pasr_retention_ns=retention_ns;
    reset_registers(); return 1;
  endfunction
  function automatic bit configure_hyperram128(input realtime lower_period_ns=4000.0,
      input realtime lower_busy_ns=0.0,input realtime upper_period_ns=4000.0,
      input realtime upper_busy_ns=0.0,input realtime upper_offset_ns=0.0);
    if(running || lower_period_ns<=0 || upper_period_ns<=0 ||
       lower_busy_ns<0 || lower_busy_ns>=lower_period_ns ||
       upper_busy_ns<0 || upper_busy_ns>=upper_period_ns || upper_offset_ns<0) return 0;
    hyperram64=1; hyperram128=1; mapped=1;
    nominal_refresh_ns=lower_period_ns; refresh_busy_duration_ns=lower_busy_ns;
    upper_nominal_refresh_ns=upper_period_ns;
    upper_refresh_busy_duration_ns=upper_busy_ns; upper_refresh_offset_ns=upper_offset_ns;
    reset_registers(); return 1;
  endfunction

  function automatic int unsigned hyperflash_read_wrap();
    int unsigned configured_wrap;
    configured_wrap=flash_config_wrap(hyperflash_active_cr);
    return hyperflash_use_config_timing && configured_wrap ? configured_wrap : wrap_words;
  endfunction

  function automatic longint unsigned extended_address(input packet q,input int unsigned index);
    longint unsigned base;
    int unsigned wrap;
    bit use_hybrid;
    base=q.address;
    if(hyperram64 && q.meta[1]) return base;
    if(q.meta[0] || q.meta[1]) begin
      if(hyperflash && !q.write && !q.meta[1] && !hyperflash_id.active &&
         capacity_words && base<capacity_words) return (base+index)%capacity_words;
      return base+index;
    end
    wrap=wrap_words; use_hybrid=hybrid;
    if(hyperflash) begin
      wrap=hyperflash_read_wrap();
      use_hybrid|=!hyperflash_aspr[11];
      if(wrap==32) use_hybrid=0;
    end
    if(hyperram128 && q.address[22]) begin
      wrap=wrap_of(reg_words[UPPER_DIE+CR0]);
      use_hybrid=!reg_words[UPPER_DIE+CR0][2];
    end
    if(!wrap) $fatal(1,"HyperBus wrap length");
    if(use_hybrid && index>=wrap) return base-base%wrap+index;
    return base-base%wrap+(base%wrap+index)%wrap;
  endfunction
  // Preserve the legacy low-word view while keeping address-window checks
  // ahead of array indexing. HyperFlash linear reads wrap at device capacity.
  function automatic bit[31:0] address_at(input packet q,input int unsigned index);
    return extended_address(q,index);
  endfunction
  function automatic int unsigned address_error(input packet q,input longint unsigned addr);
    if(addr>=64'h100000000) return 9;
    if(!q.meta[1]) begin
      if(hyperram64 && addr>=device_words(hyperram128)) return 5;
      if(hyperram128 && addr/DIE_WORDS!=q.address/DIE_WORDS) return 8;
      if(capacity_words && addr>=capacity_words) return 9;
      if(crosses_region(q.address,addr)) return 8;
      return hyperbus_memory_pkg::window_error(memory_windows,q.address,addr,q.write);
    end
    return 0;
  endfunction
  function automatic logic[15:0] mapped_value(input bit reg_space,input bit[31:0] addr);
    if(hyperflash && hyperflash_id.active) begin
      if(addr>=hyperflash_id.sector_base && addr-hyperflash_id.sector_base<hyperflash_id_image.size())
        return hyperflash_id_image[addr-hyperflash_id.sector_base];
      return 'x;
    end
    if(reg_space) return reg_words.exists(addr)?reg_words[addr]:fill_value;
    if(hyperflash) return hyperflash_array_value(hyperflash_storage_at(addr));
    if(mem_words.exists(addr)) return mem_words[addr];
    if(array_invalid ||
       (addr<DIE_WORDS && pasr_fill_expired[addr/PASR_PART_WORDS])) return 'x;
    return fill_value;
  endfunction
  function automatic bit [47:0] encode_ca(input bit rd,reg_space,linear,input bit [31:0] word_address);
    return {rd,reg_space,linear,word_address[31:3],13'b0,word_address[2:0]};
  endfunction

  task automatic idle();
    dq_oe=0; rwds_oe=0; dq_out=0; rwds_out=0;
  endtask

  function automatic void reset_hyperflash_volatile(input bit power_on);
    hyperflash_id='0;
    hyperflash_ssr='0;
    hyperflash_program_cfg='0;
    hyperflash_status_errors=0;
    hyperflash_program_data.delete();
    hyperflash_program_op.phase=OP_IDLE;
    hyperflash_erase_op.phase=OP_IDLE;
    hyperflash_blank_op.phase=OP_IDLE;
    hyperflash_ees_op.phase=OP_IDLE;
    hyperflash_portime_op.phase=OP_IDLE;
    hyperflash_embedded_error=0;
    hyperflash_ppb_op.phase=OP_IDLE;
    hyperflash_protection='0;
    hyperflash_dyb.delete();
    reset_hyperflash_asp();
    reset_hyperflash_crc();
    reset_hyperflash_ecc();
    reset_hyperflash_config();
    reset_hyperflash_interrupts(power_on);
    hyperflash_status_pending=0;
  endfunction

  task automatic respond();
    packet q,r;
    int unsigned edge_count;
    time selected_at;
    realtime selected_ns;
    bit ca_done,half_word,data_ck_low;
    realtime data_ck_fall_ns;
    logic [15:0] staged[bit[31:0]];
    int unsigned staged_words;
    bit dcars_pending,dcars_level;
    realtime dcars_ck_edge;
    wait(cs_n===0); selected_at=$time; selected_ns=$realtime; q=new(); edge_count=0;
    if(hyperflash) begin
      hyperflash_dpd_phase=flash_dpd_phase_at(hyperflash_dpd_phase,hyperflash_dpd_deadline,selected_ns);
      if(hyperflash_dpd_phase!=FLASH_DPD_IDLE) begin
        wait(cs_n!==0);
        if(hyperflash_dpd_phase==FLASH_DPD_ASLEEP && cs_n===1 &&
           $realtime-selected_ns>=FLASH_DPD_CS_MIN) begin
          reset_hyperflash_volatile(1);
          hyperflash_dpd_phase=FLASH_DPD_RECOVERY;
          hyperflash_dpd_deadline=$realtime+FLASH_DPD_EXIT_TIME;
          q.hyperflash_dpd_event=FLASH_DPD_CS_WAKE;
          q.code[6]=1;
        end else begin
          q.hyperflash_dpd_event=FLASH_DPD_IGNORED;
          q.code[7]=1;
        end
        notify_request(q);
        return;
      end
    end
    if(hyperram64 && (deep_sleep || reg_words[CR1][5] || $realtime<ready_ns)) begin
      realtime low_start;
      low_start=$realtime;
      @(posedge cs_n);
      if(deep_sleep && low_start-entry_ns>=10000.0 && $realtime-low_start>=200.0) begin
        reset_registers(); ready_ns=$realtime+150000.0;
        restart_refresh(ready_ns); q.code[6]=1;
      end else if(reg_words[CR1][5] &&
                  valid_hs_wake(low_start-entry_ns,$realtime-low_start)) begin
        reg_words[CR1][5]=0;
        hybrid_recovery=1; ready_ns=low_start+HS_RECOVERY;
        restart_refresh(ready_ns); q.code[6]=1;
      end else q.code[7]=1;
      notify_request(q); return;
    end
    if(hyperram64 && !hyperram128) expire_pasr(selected_ns);
    if(hyperram64 && refresh_busy_duration_ns>0.0)
      q.refresh_busy_by_die[0]=refresh_at_select(selected_ns,q.refresh_row_by_die[0]);
    if(hyperram128 && upper_refresh_busy_duration_ns>0.0)
      q.refresh_busy_by_die[1]=advance_refresh(selected_ns,reg_words[UPPER_DIE+CR1],
        upper_nominal_refresh_ns,upper_refresh_busy_duration_ns,
        upper_next_refresh_ns,upper_refresh_busy_until_ns,upper_refresh_cursor,
        upper_refresh_active_row,upper_refresh_rows_started,q.refresh_row_by_die[1]);
    if(!hyperram128) begin
      q.refresh_busy_at_select=q.refresh_busy_by_die[0];
      q.refresh_row=q.refresh_row_by_die[0];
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
        int unsigned access_latency;
        bit extra;
        if(hyperflash) extra=0;
        else if(rwds_schedule.size()) begin
          bit requested_extra;
          requested_extra=rwds_schedule.pop_front();
          extra=hyperram128 || fixed_latency || requested_extra;
          q.rwds_schedule_used=1;
        end else begin
          extra=hyperram128 || fixed_latency || r.code[0] || (refresh_interval!=0 && ++accesses%refresh_interval==0);
          if(hyperram64 && refresh_busy_duration_ns>0.0) extra|=q.refresh_busy_at_select;
          else if(hyperram64 && !hyperram128 && reg_words[CR1][4:2]!=3'b100 &&
                  selected_ns>=next_refresh_ns) begin
            extra=1;
            next_refresh_ns=selected_ns+refresh_ns(reg_words[CR1],nominal_refresh_ns);
          end
        end
        q.rwds_initial_extra=extra;
        rwds_oe=1; rwds_out=extra;
        for(int i=5;i>=0;i--) begin @(ck); ca[8*i+:8]=dq_in; end
        ca_done=1;
        q.write=!ca[47]; q.address={ca[44:16],ca[2:0]}; q.meta=ca[47:45];
        rwds_oe=hyperflash && q.write; rwds_out=0;
        if($isunknown(ca)) begin q.code[1]=1; wait(1'b0); end
        if(hyperflash && (ca[46] || ca[15:3]!=0 || q.address>=capacity_words)) begin
          q.rejected_address=q.address; q.code[5]=1; wait(1'b0);
        end
        q.deferred_write=!hyperflash && mapped && commit_on_cs && q.write && !ca[46];
        if(hyperram64 && (ca[15:3]!=0 ||
            (ca[46] && (!valid_register(q.address,hyperram128) || (q.write && !ca[45]))) ||
            (!ca[46] && q.address>=device_words(hyperram128)))) begin
          q.rejected_address=q.address; q.code[5]=1; wait(1'b0);
        end
        if(hyperram128) begin
          q.refresh_busy_at_select=q.refresh_busy_by_die[q.address[22]];
          q.refresh_row=q.refresh_row_by_die[q.address[22]];
        end
        if(mapped && !ca[46] && memory_windows.size()) begin
          int window_index;
          if(hyperbus_memory_pkg::window_error(memory_windows,q.address,q.address,q.write)) begin
            q.rejected_address=q.address; q.code[11]=1; wait(1'b0);
          end
          window_index=hyperbus_memory_pkg::find_window(memory_windows,q.address);
          if(q.write && memory_windows[window_index].defer_writes) q.deferred_write=1;
        end
        if(!mapped && !q.write) begin
          packet match;
          if(take_key({ca[46],q.address[31:0]},match)) r=match;
        end
        q.hyperflash_dcars_read=hyperflash && hyperflash_dcars_enabled && !q.write;
        access_latency=(hyperram128 && q.address[22])?latency_of(reg_words[UPPER_DIE+CR0]):latency;
        if(hyperflash && hyperflash_use_config_timing && flash_config_latency(hyperflash_active_cr))
          access_latency=flash_config_latency(hyperflash_active_cr);
        cycles=((ca[46] || hyperflash) && q.write)?0:access_latency*(extra?2:1)-3;
        q.delay_cycles=cycles+3;
        repeat(2*cycles) @(ck);
        if(q.write) begin
          forever begin
            logic [15:0] v;
            logic [1:0] m;
            longint unsigned effective;
            int unsigned err;
            @(ck);
            effective=hyperflash ? q.address+q.data.size() : extended_address(q,q.data.size());
            err=address_error(q,effective);
            if(err) begin
              q.rejected_address=effective; q.code[err]=1; wait(1'b0);
            end
            half_word=1; v[15:8]=dq_in; m[1]=rwds_in;
            @(ck); half_word=0; v[7:0]=dq_in; m[0]=rwds_in;
            if(ca[46] || hyperflash) m=0;
            else if($isunknown(m)) q.code[3]=1;
            q.side.push_back(effective[31:0]);
            if(q.deferred_write) for(int k=0;k<2;k++)
              if(m[k]===0 && $isunknown(v[8*k+:8])) q.code[10]=1;
            if(!hyperflash && mapped && !(hyperram64 && ca[46])) begin
              bit [31:0] addr;
              logic [15:0] merged;
              addr=effective[31:0];
              if(q.deferred_write && staged.exists(addr)) merged=staged[addr];
              else merged=mapped_value(ca[46],addr);
              for(int k=0;k<2;k++) if(m[k]===0) merged[8*k+:8]=v[8*k+:8];
              if(ca[46]) reg_words[addr]=merged;
              else if(q.deferred_write) begin
                if(m!==2'b11) begin staged[addr]=merged; staged_words++; end
              end else if(m!==2'b11) begin
                store_memory_word(addr,merged); q.committed_words++;
              end
            end
            q.data.push_back(v); q.mask.push_back(m);
          end
        end else begin
          bit status_read,embedded_busy,program_suspended,erase_suspended,crc_suspended,crc_result_read;
          int unsigned flash_page_pause_ck,flash_page_words;
          ecc_space_t config_read;
          interrupt_access_t irq_read;
          bit ecc_seen[flash_storage_key_t];
          logic [15:0] status_word;
          status_read=0; embedded_busy=0; program_suspended=0; erase_suspended=0;
          crc_suspended=0; crc_result_read=0;
          config_read=ECC_ARRAY;
          irq_read=IRQ_NONE;
          flash_page_pause_ck=0;
          flash_page_words=0;
          if(hyperflash) begin
            advance_hyperflash_operations();
            status_read=hyperflash_status_pending;
            hyperflash_status_pending=0;
            if(hyperflash_ecc.space inside {ECC_VCR_READ,FLASH_NVCR_READ,FLASH_PORTIME_READ}) begin
              config_read=hyperflash_ecc.space;
              hyperflash_ecc='0;
            end
            irq_read=hyperflash_irq_access;
            hyperflash_irq_access=IRQ_NONE;
            embedded_busy=hyperflash_busy();
            program_suspended=(hyperflash_program_op.phase==OP_SUSPENDED);
            erase_suspended=(hyperflash_erase_op.phase==OP_SUSPENDED);
            crc_suspended=(hyperflash_crc_op.phase==OP_SUSPENDED);
            crc_result_read=hyperflash_crc_result_selected;
            if(!status_read) hyperflash_crc_result_selected=0;
            status_word=embedded_busy?16'h0000:(SR_READY | hyperflash_status_errors |
                        (program_suspended?SR_PROGRAM_SUSPEND:16'h0000) |
                        (erase_suspended?SR_ERASE_SUSPEND:16'h0000) |
                        (crc_suspended?SR_CRC_SUSPEND:16'h0000));
            if(!status_read && !embedded_busy && !hyperflash_program_cfg.aborted &&
               !hyperflash_embedded_error && !hyperflash_id.active &&
               config_read==ECC_ARRAY && irq_read==IRQ_NONE && hyperflash_ecc.space==ECC_ARRAY &&
               hyperflash_protection.space==PROTECTION_ARRAY && hyperflash_asp.space==ASP_ARRAY &&
               (!hyperflash_crc_active || crc_suspended) &&
               (ca[45] || hyperflash_read_wrap()==2*FLASH_READ_PAGE_WORDS)) begin
              flash_page_words=flash_first_page_words(q.address[31:0]);
              flash_page_pause_ck=flash_first_page_pause(q.address[31:0],access_latency);
            end
          end
          dq_oe=1; rwds_oe=1;
          while(mapped || q.data.size()<r.data.size()) begin
            logic [15:0] word_value;
            bit [31:0] addr,ecc_logical_base;
            flash_storage_key_t ecc_base;
            bit ecc_array_data,ecc_double,ecc_status_word;
            ecc_unit_t ecc_unit;
            longint unsigned effective;
            int unsigned err;
            ecc_array_data=0;
            ecc_double=0;
            ecc_status_word=0;
            effective=extended_address(q,q.data.size());
            err=address_error(q,effective);
            // The controller can legally end CS after the last valid word.
            if(err) begin
              @(ck); dq_oe=0; rwds_oe=0;
              q.rejected_address=effective; q.code[err]=1; wait(1'b0);
            end
            addr=effective[31:0];
            if(hyperflash && hyperflash_read_password_restricted() && hyperflash_asp.space==ASP_ARRAY &&
               !hyperflash_id.active && hyperflash_protection.space==PROTECTION_ARRAY)
              addr=flash_boot_sector_base(capacity_words,hyperflash_sector_words,hyperflash_active_cr[8])+
                   addr%hyperflash_sector_words;
            if(flash_page_pause_ck && q.data.size()==flash_page_words) begin
              repeat(flash_page_pause_ck) begin
                @(ck); @(ck);
                q.read_pause_ck++;
                q.read_page_pause_ck++;
              end
            end
            if(hyperram64 && !ca[46] && q.side.size()) begin
              bit row_pause;
              int unsigned pause_ck;
              // A row crossing is also a page crossing. Select one delay.
              row_pause=row_read_pause_ck!=0 && addr[31:9]!=q.side[$][31:9];
              if(row_pause) pause_ck=row_read_pause_ck;
              else if(addr[31:4]!=q.side[$][31:4]) pause_ck=page_read_pause_ck;
              else pause_ck=0;
              // The prior word ended with RWDS low. Keep it low through the gap.
              repeat(pause_ck) begin
                @(ck); @(ck);
                q.read_pause_ck++;
                if(!row_pause) q.read_page_pause_ck++;
              end
            end
            if(status_read) word_value=q.data.size() ? 'x : status_word;
            else if(embedded_busy ||
                    (hyperflash && (hyperflash_program_cfg.aborted || hyperflash_embedded_error))) word_value='x;
            else if(hyperflash && hyperflash_crc_active && !crc_suspended) begin
              word_value='x;
              if(crc_result_read && !q.data.size()) begin
                case(addr[3:0])
                  0: word_value=hyperflash_crc_result[15:0];
                  1: word_value=hyperflash_crc_result[31:16];
                  default: ;
                endcase
              end
            end
            else if(hyperflash && hyperflash_asp.space==ASP_REGISTER)
              word_value=(q.data.size() || hyperflash_read_password_restricted()) ? 'x : hyperflash_aspr;
            else if(hyperflash && hyperflash_asp.space==ASP_PASSWORD)
              word_value=(!hyperflash_password_mode() && addr<=3) ?
                         hyperflash_password[16*int'(addr[1:0])+:16] : 'x;
            else if(hyperflash && hyperflash_read_password_restricted() &&
                    (config_read!=ECC_ARRAY || irq_read!=IRQ_NONE || hyperflash_ssr.active ||
                     hyperflash_protection.space!=PROTECTION_ARRAY || hyperflash_ecc.space!=ECC_ARRAY))
              word_value='x;
            else if(irq_read!=IRQ_NONE) begin
              case(irq_read)
                IRQ_READ_ICR: word_value=q.data.size() ? 'x : hyperflash_icr;
                IRQ_READ_ISR: word_value=q.data.size() ? 'x : hyperflash_isr;
                default: word_value='x;
              endcase
            end
            else if(config_read!=ECC_ARRAY) begin
              word_value='x;
              if(!q.data.size()) case(config_read)
                ECC_VCR_READ: word_value=hyperflash_vcr;
                FLASH_NVCR_READ: word_value=hyperflash_nvcr;
                FLASH_PORTIME_READ: word_value=hyperflash_portime;
                default: ;
              endcase
            end
            else if(hyperflash && hyperflash_ecc.space==ECC_STATUS) begin
              word_value='x;
              ecc_status_word=q.data.size()==0;
            end
            else if(hyperflash && (hyperflash_ecc.space inside {ECC_VCR_LOAD,FLASH_NVCR_LOAD,FLASH_PORTIME_LOAD}))
              word_value='x;
            else if(hyperflash && hyperflash_protection.space!=PROTECTION_ARRAY) begin
              word_value=q.data.size() ? 'x : hyperflash_protection_value(addr);
              hyperflash_protection.combined_read=0;
            end else if(hyperflash && hyperflash_ssr.active && addr>=hyperflash_ssr.sector_base &&
                        addr-hyperflash_ssr.sector_base<hyperflash_ssr.sector_words) begin
              word_value=(addr-hyperflash_ssr.sector_base<SSR_WORDS) ?
                         hyperflash_ssr_words[addr-hyperflash_ssr.sector_base] : 'x;
            end else if(!hyperflash_id.active && ((program_suspended &&
                    addr[31:8]==hyperflash_program_cfg.first_word[31:8]) || (erase_suspended &&
                    addr>=hyperflash_erasing.first_word &&
                    addr-hyperflash_erasing.first_word<hyperflash_erasing.word_count)))
              word_value='x;
            else if(mapped) begin
              word_value=mapped_value(ca[46],addr);
              if(hyperflash && !hyperflash_id.active) begin
                ecc_logical_base={addr[31:3],3'b000};
                ecc_base=hyperflash_storage_at(ecc_logical_base);
                if(hyperflash_ecc_units.exists(ecc_base)) begin
                  ecc_unit=hyperflash_ecc_units[ecc_base];
                  ecc_array_data=|ecc_unit.fault;
                  ecc_double=ecc_array_data && !ecc_unit.disabled &&
                             (hyperflash_ecc_detect_double || !hyperflash_aspr[9]) &&
                             $countones(ecc_unit.fault)==2;
                  if(ecc_unit.disabled || $countones(ecc_unit.fault)>1)
                    word_value^=ecc_unit.fault.data_mask[16*int'(addr[2:0])+:16];
                end
              end
            end
            else word_value=r.data[q.data.size()][15:0];
            for(int j=1;j>=0;j--) begin
              @(ck);
              if(j==1 && ecc_array_data && !ecc_seen.exists(ecc_base)) begin
                observe_hyperflash_ecc(ecc_logical_base,ecc_unit,1);
                ecc_seen[ecc_base]=1;
                if(ecc_double && !hyperflash_active_cr[2]) q.hyperflash_ecc_rwds_stall=1;
              end
              if(q.hyperflash_dcars_read && !q.hyperflash_ecc_rwds_stall) begin
                if(dcars_pending) q.hyperflash_dcars_error=1;
                q.hyperflash_dcars_beats++;
                dcars_ck_edge=$realtime;
                dcars_level=j[0];
                dcars_pending=1;
              end
              #(skew_ns); half_word=j[0];
              if(j==1 && ecc_status_word) word_value=read_hyperflash_ecc(addr);
              dq_out=word_value[8*j+:8];
              if(q.hyperflash_ecc_rwds_stall) rwds_out=0;
              else if(!q.hyperflash_dcars_read) rwds_out=!rwds_out;
            end
            q.data.push_back(word_value); q.side.push_back(addr);
          end
          // Script exhausted. No more strobes may be fabricated.
          forever begin @(ck); q.code[4]=1; end
        end
      end
      forever begin
        @(ck); edge_count++;
        if(dcars_pending && dcars_ck_edge<$realtime) begin
          dcars_pending=0;
          q.hyperflash_dcars_error=1;
        end
        if(active_clock_stop_threshold_ns>0.0 && ca_done && !q.meta[1] &&
           64'(edge_count)>2*64'(q.delay_cycles)) begin
          if(ck===0) begin
            data_ck_low=1; data_ck_fall_ns=$realtime;
          end else begin
            if(ck===1 && data_ck_low && $realtime-data_ck_fall_ns>=active_clock_stop_threshold_ns)
              q.active_clock_stops++;
            data_ck_low=0;
          end
        end
        if(max_ck && 64'(edge_count)>2*64'(max_ck)) q.code[2]=1;
      end
      begin
        if(hyperflash && hyperflash_dcars_enabled) forever begin
          @(hyperflash_psc_in);
          if(!dcars_pending) continue;
          #0;
          if(!dcars_pending) continue;
          dcars_pending=0;
          if(hyperflash_psc_in!==dcars_level || $realtime<=dcars_ck_edge ||
             (hyperflash_dcars_differential && hyperflash_psc_n_in!==!dcars_level)) begin
            q.hyperflash_dcars_error=1;
          end else fork
            automatic bit level=dcars_level;
            begin
              #(hyperflash_psc_rwds_delay_ns);
              rwds_out=level;
              q.hyperflash_dcars_strobes++;
            end
          join_none
        end
        wait(1'b0);
      end
      @(posedge cs_n);
    join_any
    disable fork;
    if(q.hyperflash_dcars_beats!=q.hyperflash_dcars_strobes) q.hyperflash_dcars_error=1;
    q.count=q.data.size();
    refresh_idle_since_ns=$realtime;
    if(max_cs && $time-selected_at>max_cs) q.code[2]=1;
    if(!ca_done || half_word || (!q.count && !q.code[11]) || (q.meta[1] && q.write && q.count!=1))
      q.code[1]=1;
    if(hyperflash && q.write) begin
      advance_hyperflash_operations();
      accept_hyperflash_write(q);
    end
    // A malformed multiword write must never partially reconfigure the link.
    if(hyperram64 && q.meta[1] && q.write && !q.code) begin
      if(!valid_write(q.address,q.data[0][15:0],hyperram128)) q.code[5]=1;
      else if(hyperram128 && q.address[22]) begin
        reg_words[q.address]=q.data[0][15:0];
        if(q.address==UPPER_DIE+CR1) begin
          realtime base_ns;
          base_ns=upper_refresh_busy_until_ns>$realtime?upper_refresh_busy_until_ns:$realtime;
          upper_next_refresh_ns=base_ns+
                                refresh_ns(reg_words[UPPER_DIE+CR1],upper_nominal_refresh_ns);
        end
      end
      else if(q.address==CR0) update_cr0(q.data[0][15:0]);
      else begin
        realtime base_ns;
        if(!hyperram128) select_pasr(q.data[0][4:2],$realtime);
        reg_words[CR1]=q.data[0][15:0];
        if(reg_words[CR1][5]) entry_ns=$realtime;
        base_ns=refresh_busy_until_ns>$realtime?refresh_busy_until_ns:$realtime;
        next_refresh_ns=base_ns+refresh_ns(reg_words[CR1],nominal_refresh_ns);
      end
    end
    if(q.deferred_write) begin
      if(!q.code && rst_n===1) begin
        foreach(staged[k]) store_memory_word(k,staged[k]);
        q.committed_words=staged_words;
      end else if(staged.num()) begin
        q.rolled_back=1; rolled_back_bursts++;
      end
    end
    if(q.code[11] || q.code[9] || q.code[8] || q.code[5]) rejected_bursts++;
    idle(); notify_request(q);
  endtask

  task automatic run_hyperflash_cold_por();
    realtime reset_started_at,reset_ready_at,ready_at;
    bit reset_low;
    reset_hyperflash_volatile(1);
    hyperflash_dpd_phase=FLASH_DPD_IDLE;
    hyperflash_dpd_deadline=0;
    reset_low=rst_n===0;
    reset_started_at=$realtime;
    reset_ready_at=0;
    hyperflash_por_active=1;
    fork begin
      fork
        begin
          #(flash_por_hold_time(hyperflash_portime,hyperflash_por_clock));
          ready_at=reset_low ? reset_started_at+FLASH_RESET_TO_ACCESS : reset_ready_at;
          while(ready_at>$realtime) begin
            #(ready_at-$realtime);
            ready_at=reset_low ? reset_started_at+FLASH_RESET_TO_ACCESS : reset_ready_at;
          end
        end
        forever begin
          @(rst_n);
          if(rst_n===0 && !reset_low) begin
            reset_low=1;
            reset_started_at=$realtime;
          end else if(rst_n===1 && reset_low) begin
            reset_low=0;
            if($realtime-reset_started_at>=FLASH_RESET_PULSE_MIN) begin
              reset_ready_at=reset_started_at+FLASH_RESET_TO_ACCESS;
              if(reset_ready_at<$realtime+FLASH_RESET_HIGH_TO_CS)
                reset_ready_at=$realtime+FLASH_RESET_HIGH_TO_CS;
            end
          end
        end
        wait(!hyperflash_power_good);
      join_any
      disable fork;
    end join
    hyperflash_por_active=0;
    if(hyperflash_power_good) begin
      bit wait_reset_release;
      wait_reset_release=rst_n!==1;
      wait((cs_n===1 && rst_n===1) || !hyperflash_power_good);
      if(wait_reset_release && hyperflash_power_good) #(FLASH_RESET_HIGH_TO_CS);
    end
  endtask

  task automatic serve();
    packet reset_event;
    if(running) $fatal(1,"Responder already active");
    if(capacity_words>64'h100000000 || ((commit_on_cs || memory_windows.size()) && !mapped))
      $fatal(1,"Invalid HyperBus storage policy");
    if(hyperflash && (hyperram64 || hyperram128 || !mapped || !hyperflash_sector_words ||
                     commit_on_cs || memory_windows.size() || $isunknown({hyperflash_program_time,
                       hyperflash_sector_erase_time,hyperflash_chip_erase_time,hyperflash_program_suspend_time,
                       hyperflash_erase_suspend_time,hyperflash_ppb_program_time,hyperflash_ppb_erase_time,
                       hyperflash_protection_error_time,hyperflash_blank_check_time,
                       hyperflash_nvcr_program_time,hyperflash_nvcr_erase_time,hyperflash_parameter_erase_time,
                       hyperflash_password_unlock_time,hyperflash_ees_time,hyperflash_crc_setup_time,
                       hyperflash_crc_word_time,hyperflash_crc_suspend_time,hyperflash_crc_resume_time,
                       hyperflash_crc_resuspend_gap,hyperflash_portime_program_time,hyperflash_por_clock}) ||
                     !(hyperflash_por_clock inside {[25us:42us]})))
      $fatal(1,"Invalid HyperFlash ID-CFI profile");
    running=1;
    idle();
    if(hyperflash && hyperflash_power_good && hyperflash_por_on_serve) run_hyperflash_cold_por();
    forever begin
      if(hyperflash && !hyperflash_power_good) begin
        wait(hyperflash_power_good);
        run_hyperflash_cold_por();
        continue;
      end
      wait(rst_n===1 || (hyperflash && !hyperflash_power_good));
      if(hyperflash && !hyperflash_power_good) continue;
      if(hyperram64 && (refresh_busy_duration_ns>0.0 ||
                       (hyperram128 && upper_refresh_busy_duration_ns>0.0)))
        restart_refresh(ready_ns>$realtime?ready_ns:$realtime);
      fork
        begin forever respond(); end
        wait(rst_n!==1 || (hyperflash && !hyperflash_power_good));
      join_any
      disable fork;
      idle();
      reset_event=null;
      if(hyperflash) begin
        flash_dpd_phase_t interrupted_phase;
        realtime reset_started_at;
        bit reset_asserted;
        advance_hyperflash_operations();
        reset_started_at=$realtime;
        interrupted_phase=flash_dpd_phase_at(hyperflash_dpd_phase,hyperflash_dpd_deadline,reset_started_at);
        reset_asserted=rst_n===0;
        if(!hyperflash_power_good) reset_hyperflash_volatile(1);
        else if(interrupted_phase==FLASH_DPD_IDLE) reset_hyperflash_volatile(0);
        else begin
          wait(rst_n===1 || !hyperflash_power_good);
          if(hyperflash_power_good && reset_asserted && $realtime-reset_started_at>=FLASH_RESET_PULSE_MIN) begin
            reset_hyperflash_volatile(interrupted_phase!=FLASH_DPD_ENTRY);
            hyperflash_dpd_phase=FLASH_DPD_RECOVERY;
            hyperflash_dpd_deadline=$realtime+flash_dpd_reset_recovery(
                interrupted_phase,$realtime-reset_started_at);
            reset_event=new();
            reset_event.hyperflash_dpd_event=FLASH_DPD_RESET_WAKE;
            reset_event.code[6]=1;
          end
        end
      end
      if(hyperram64) begin
        time recovery;
        recovery=0;
        if(deep_sleep || ($realtime<ready_ns && !hybrid_recovery)) recovery=150us;
        else if(reg_words[CR1][5] || $realtime<ready_ns) recovery=HS_RECOVERY;
        reset_registers();
        if(recovery) begin
          ready_ns=$realtime+recovery;
          restart_refresh(ready_ns);
        end
      end
      reset_epoch++;
      if(flush_on_reset) discard_queued();
      if(reset_event!=null) notify_request(reset_event);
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
    by_key.delete(); rwds_schedule.delete();
    while(requests.try_get(old)) begin end
    while(replies.try_get(old)) begin end

  endfunction
endinterface
