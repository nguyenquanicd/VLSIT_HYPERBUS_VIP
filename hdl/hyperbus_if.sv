// SPDX-License-Identifier: Apache-2.0
package hyperram64_pkg;
  timeunit 1ns; timeprecision 1ps;
  // Register word addresses in the existing HyperBus CA encoding.
  localparam bit [31:0] ID0=0,ID1=1,CR0='h800,CR1='h801;
  localparam int unsigned DIE_WORDS=32'h00400000;
  localparam bit [31:0] UPPER_DIE=32'h00400000;

  function automatic int unsigned device_words(input bit stacked);
    return stacked?2*DIE_WORDS:DIE_WORDS;
  endfunction

  function automatic bit [31:0] register_offset(input bit [31:0] addr,input bit stacked);
    return stacked?(addr & ~UPPER_DIE):addr;
  endfunction

  function automatic bit valid_register(input bit [31:0] addr,input bit stacked);
    return register_offset(addr,stacked) inside {ID0,ID1,CR0,CR1};
  endfunction

  localparam bit [15:0] RESET_CR0=16'h8f1f,RESET_CR1=16'h0002;
  localparam time HS_ENTRY=3us,HS_MIN_PULSE=60ns,HS_MAX_PULSE=3us,HS_RECOVERY=100us;

  function automatic bit valid_hs_wake(input realtime since_entry,pulse);
    return since_entry>=HS_ENTRY && pulse>=HS_MIN_PULSE && pulse<=HS_MAX_PULSE;
  endfunction
  function automatic int unsigned latency_of(input logic [15:0] value);
    case(value[7:4])
      0:return 5;
      1:return 6;
      14:return 3;
      15:return 4;
      default:return 0;
    endcase
  endfunction
  function automatic int unsigned wrap_of(input logic [15:0] value);
    case(value[1:0])
      0:return 64;
      1:return 32;
      2:return 8;
      default:return 16;
    endcase
  endfunction
  function automatic bit valid_write(input bit [31:0] addr,input logic [15:0] value,
                                     input bit stacked=0);
    if($isunknown(value)) return 0;
    case(register_offset(addr,stacked))
      CR0:return value[11:8]==4'hf && latency_of(value)!=0 && (!stacked || (value[15] && value[3]));
      CR1:return !(value & (stacked ? 16'hfffc : 16'hffc0));
      default:return 0;
    endcase
  endfunction
  function automatic int unsigned pasr_size(input bit [2:0] selection,input int unsigned total);
    if(selection==3'b100) return 0;
    return total >> selection[1:0];
  endfunction

  function automatic int unsigned pasr_first(input bit [2:0] selection,input int unsigned total);
    if(!selection[2] || selection==3'b100) return 0;
    return total-pasr_size(selection,total);
  endfunction

  function automatic realtime refresh_ns(input logic [15:0] value,input realtime nominal);
    case(value[1:0])
      0:return 2.0*nominal;
      1:return 4.0*nominal;
      2:return nominal;
      default:return 1.5*nominal;
    endcase
  endfunction
endpackage

package hyperbus_memory_pkg;
  timeunit 1ns; timeprecision 1ps;
  typedef struct packed {
    bit [31:0] low,high;
    bit readable,writable,defer_writes;
  } memory_window_t;
  typedef memory_window_t memory_windows_t[$];

  function automatic bit valid_window(const ref memory_windows_t windows,input logic [31:0] low,high);
    if($isunknown({low,high}) || low>high) return 0;
    foreach(windows[i])
      if(low<=windows[i].high && high>=windows[i].low) return 0;
    return 1;
  endfunction

  function automatic int find_window(const ref memory_windows_t windows,input longint unsigned word_address);
    foreach(windows[i])
      if(word_address>=windows[i].low && word_address<=windows[i].high) return i;
    return -1;
  endfunction

  function automatic int unsigned window_error(const ref memory_windows_t windows,
      input longint unsigned first,word_address,input bit wr);
    int index;
    if(!windows.size()) return 0;
    index=find_window(windows,first);
    if(index<0) return 11;
    if(wr?!windows[index].writable:!windows[index].readable) return 11;
    if(word_address<windows[index].low || word_address>windows[index].high) return 8;
    return 0;
  endfunction
endpackage

package hyperflash_pkg;
  timeunit 1ns; timeprecision 1ps;
  typedef enum bit [2:0] {PROGRAM_IDLE, WORD_LOAD, BUFFER_COUNT, BUFFER_LOAD, BUFFER_CONFIRM} program_phase_t;
  typedef enum {CMD_OTHER, CMD_INVALID, CMD_STATUS, CMD_CLEAR, CMD_RESET, CMD_WORD_DATA,
                CMD_BUFFER_SETUP, CMD_BUFFER_DATA, CMD_BUFFER_START, CMD_BUFFER_ABORT,
                CMD_SECTOR_ERASE, CMD_CHIP_ERASE, CMD_ERASE_SUSPEND, CMD_ERASE_RESUME,
                CMD_PROGRAM_SUSPEND, CMD_PROGRAM_RESUME, CMD_BLANK_CHECK,
                CMD_EVALUATE_ERASE_STATUS, CMD_ENTER_DPD} flash_action_t;
  typedef struct packed {
    program_phase_t phase;
    bit aborted;
    bit [1:0] erase_step;
    bit [31:0] sector_base,first_word;
    int unsigned expected,loaded;
  } program_state_t;
  typedef struct packed {
    bit active;
    bit [1:0] unlock_step;
    bit [31:0] sector_base;
  } id_cfi_state_t;
  typedef struct packed {
    bit active,legacy_exit_pending;
    bit [31:0] sector_base;
    int unsigned sector_words;
    id_cfi_state_t decode;
  } ssr_state_t;
  typedef enum {READ_SSR, PROGRAM_SSR, LOCK_SSR_REGION} ssr_request_t;
  typedef enum bit [1:0] {ASP_ARRAY, ASP_REGISTER, ASP_PASSWORD} asp_space_t;
  typedef enum bit [2:0] {ASP_IDLE, ASP_DATA, ASP_EXIT_WAIT, ASP_UNLOCK_COUNT,
                          ASP_UNLOCK_DATA, ASP_UNLOCK_CONFIRM} asp_step_t;
  typedef struct packed {
    asp_space_t space;
    asp_step_t step;
    bit [3:0] supplied;
  } asp_state_t;
  typedef enum {ASP_OTHER, ASP_HANDLED, ASP_INVALID, ASP_PROGRAM_REGISTER,
                ASP_PROGRAM_PASSWORD, ASP_PASSWORD_WORD, ASP_UNLOCK_PASSWORD,
                ASP_READ_SR, ASP_CLEAR_SR} asp_action_t;
  typedef enum {READ_ASPR, PROGRAM_ASPR, READ_PASSWORD, PROGRAM_PASSWORD,
                UNLOCK_PASSWORD} asp_request_t;
  typedef enum {CRC_NONE, CRC_ENTER, CRC_LOAD_START, CRC_LOAD_END, CRC_SUSPEND,
                CRC_RESUME, CRC_SELECT_RESULT, CRC_EXIT, CRC_READ_SR,
                CRC_CLEAR_SR, CRC_INVALID} crc_action_t;
  typedef enum {CRC_RUN, CRC_BEGIN, CRC_GET_RESULT, CRC_PAUSE,
                CRC_CONTINUE, CRC_LEAVE} crc_request_t;
  typedef enum bit [1:0] {FLASH_DPD_IDLE, FLASH_DPD_ENTRY, FLASH_DPD_ASLEEP,
                          FLASH_DPD_RECOVERY} flash_dpd_phase_t;
  typedef enum bit [2:0] {FLASH_DPD_NO_EVENT, FLASH_DPD_ACCEPT_ENTRY, FLASH_DPD_CS_WAKE,
                          FLASH_DPD_IGNORED, FLASH_DPD_RESET_WAKE} flash_dpd_event_t;
  localparam bit [15:0] ASPR_RESET=16'hfeff, ASPR_WRITABLE=16'h2a26;
  typedef enum bit [1:0] {PROTECTION_ARRAY, PROTECTION_DYB, PROTECTION_PPB,
                          PROTECTION_PPB_LOCK} protection_space_t;
  typedef enum bit [1:0] {PROTECTION_IDLE, PROTECTION_WRITE, PROTECTION_ERASE,
                          PROTECTION_EXIT} protection_step_t;
  typedef struct packed {
    protection_space_t space;
    protection_step_t step;
    bit combined_read;
  } protection_state_t;
  typedef enum {PROTECTION_OTHER, PROTECTION_HANDLED, PROTECTION_INVALID,
                PROTECTION_SET, PROTECTION_CLEAR, PROTECTION_ERASE_ALL,
                PROTECTION_READ_SR, PROTECTION_CLEAR_SR} protection_action_t;
  typedef enum {
    READ_DYB, SET_DYB, CLEAR_DYB, READ_PPB, PROGRAM_PPB, ERASE_ALL_PPB,
    READ_PPB_LOCK, LOCK_PPB, READ_SECTOR_PROTECTION
  } protection_request_t;
  typedef enum bit [2:0] {ECC_ARRAY, ECC_STATUS, ECC_VCR_READ, ECC_VCR_LOAD,
                          FLASH_NVCR_READ, FLASH_NVCR_LOAD, FLASH_PORTIME_READ, FLASH_PORTIME_LOAD} ecc_space_t;
  typedef struct packed {
    ecc_space_t space;
    bit register_read;
  } ecc_state_t;
  typedef enum {ECC_OTHER, ECC_HANDLED, ECC_INVALID, ECC_EXIT, ECC_CLEAR_COUNTER,
                ECC_LOAD_VCR, FLASH_LOAD_NVCR, FLASH_ERASE_NVCR, FLASH_LOAD_PORTIME} ecc_action_t;
  typedef enum {READ_VCR, LOAD_VCR, READ_NVCR, PROGRAM_NVCR, ERASE_NVCR} config_request_t;
  typedef struct packed {
    bit [127:0] data_mask;
    bit [7:0] syndrome_mask;
  } ecc_fault_t;
  typedef enum bit [2:0] {IRQ_NONE, IRQ_READ_ICR, IRQ_READ_ISR, IRQ_LOAD_ICR,
                          IRQ_CLEAR_ISR} interrupt_access_t;

  localparam bit [31:0] UNLOCK_FIRST=32'h555, UNLOCK_SECOND=32'h2aa;
  localparam int unsigned WRITE_BUFFER_WORDS=256;
  localparam int unsigned SSR_WORDS=512,SSR_REGION_WORDS=16;
  localparam int unsigned SSR_ID_WORDS=8,SSR_LOCK_LOW=8,SSR_LOCK_HIGH=9;
  localparam int unsigned FLASH_MAIN_SECTOR_WORDS=131072, FLASH_PARAMETER_SECTOR_WORDS=2048;
  localparam int unsigned FLASH_PARAMETER_WORDS=8*FLASH_PARAMETER_SECTOR_WORDS;
  typedef bit [32:0] flash_storage_key_t;
  typedef struct packed {
    bit [31:0] first_word;
    int unsigned word_count;
    flash_storage_key_t protection_key;
  } flash_sector_t;

  function automatic bit [31:0] flash_boot_sector_base(input longint unsigned capacity_words,
      input int unsigned main_words,input bit top);
    return top && capacity_words>=main_words ? 32'(capacity_words-main_words) : 0;
  endfunction

  function automatic flash_sector_t flash_sector_at(input bit [31:0] address,
      input int unsigned main_words,input longint unsigned capacity_words,input bit [1:0] mapping);
    flash_sector_t result;
    bit [31:0] main_base,boot_base,parameter_base,offset;
    main_base=address-address%main_words;
    result='{main_base,main_words,{1'b0,main_base}};
    if(mapping[1] || main_words!=FLASH_MAIN_SECTOR_WORDS || capacity_words<main_words) return result;
    boot_base=flash_boot_sector_base(capacity_words,main_words,mapping[0]);
    if(main_base!=boot_base) return result;
    parameter_base=mapping[0] ? boot_base+main_words-FLASH_PARAMETER_WORDS : boot_base;
    if(address>=parameter_base && address-parameter_base<FLASH_PARAMETER_WORDS) begin
      offset=address-parameter_base;
      offset-=offset%FLASH_PARAMETER_SECTOR_WORDS;
      result='{parameter_base+offset,FLASH_PARAMETER_SECTOR_WORDS,{1'b1,offset}};
    end else begin
      result.word_count=main_words-FLASH_PARAMETER_WORDS;
      if(!mapping[0]) result.first_word=boot_base+FLASH_PARAMETER_WORDS;
    end
    return result;
  endfunction

  function automatic flash_storage_key_t flash_word_key(input bit [31:0] address,
      input flash_sector_t sector);
    if(sector.protection_key[32])
      return sector.protection_key+(address-sector.first_word);
    return {1'b0,address};
  endfunction
  localparam bit [15:0] SR_READY=16'h0080,SR_PROGRAM_FAIL=16'h0010,SR_BUFFER_ABORT=16'h0008;
  localparam bit [15:0] SR_ERASE_SUSPEND=16'h0040,SR_ERASE_FAIL=16'h0020,SR_PROGRAM_SUSPEND=16'h0004;
  localparam bit [15:0] SR_PROTECTION_FAIL=16'h0002;
  localparam bit [15:0] SR_ERASE_COMPLETE=16'h0001;
  localparam bit [15:0] SR_CRC_SUSPEND=16'h0100;
  localparam bit [31:0] FLASH_CRC_POLYNOMIAL=32'h1edc6f41;
  localparam time FLASH_DPD_ENTRY_TIME=10us, FLASH_DPD_EXIT_TIME=300us,
                  FLASH_DPD_CS_MIN=25ns, FLASH_RESET_PULSE_MIN=200ns,
                  FLASH_RESET_TO_ACCESS=30us, FLASH_RESET_HIGH_TO_CS=150ns;
  localparam time FLASH_COLD_POR_TIME=300us, FLASH_POR_CLOCK_DEFAULT=33us;
  localparam bit [15:0] FLASH_PORTIME_ERASED=16'hffff;

  function automatic realtime flash_por_hold_time(input bit [15:0] portime,input time por_clock);
    if(portime==FLASH_PORTIME_ERASED) return FLASH_COLD_POR_TIME;
    return FLASH_COLD_POR_TIME+(realtime'(portime)+1.0)*por_clock;
  endfunction

  function automatic flash_dpd_phase_t flash_dpd_phase_at(input flash_dpd_phase_t phase,
      input realtime deadline,now);
    if(now<deadline) return phase;
    case(phase)
      FLASH_DPD_ENTRY: return FLASH_DPD_ASLEEP;
      FLASH_DPD_RECOVERY: return FLASH_DPD_IDLE;
      default: return phase;
    endcase
  endfunction

  function automatic realtime flash_dpd_reset_recovery(input flash_dpd_phase_t phase,
      input realtime reset_low_ns);
    realtime reset_remaining;
    if(phase!=FLASH_DPD_ENTRY) return FLASH_DPD_EXIT_TIME;
    reset_remaining=FLASH_RESET_TO_ACCESS-reset_low_ns;
    return reset_remaining>FLASH_RESET_HIGH_TO_CS ? reset_remaining : FLASH_RESET_HIGH_TO_CS;
  endfunction
  localparam logic [15:0] ECC_VCR_RESET=16'h8ebb, FLASH_CR_RESERVED=16'h8008;

  function automatic int unsigned flash_config_latency(input logic [15:0] value);
    if($isunknown(value[7:4]) || value[7:4]>11) return 0;
    return 5+int'(value[7:4]);
  endfunction

  function automatic int unsigned flash_config_wrap(input logic [15:0] value);
    case(value[1:0])
      2'b01: return 32;
      2'b10: return 8;
      2'b11: return 16;
      default: return 0;
    endcase
  endfunction

  localparam int unsigned FLASH_READ_PAGE_WORDS=16, FLASH_READ_SUBPAGE_WORDS=8;

  function automatic int unsigned flash_first_page_words(input bit [31:0] address);
    return FLASH_READ_PAGE_WORDS-address%FLASH_READ_PAGE_WORDS;
  endfunction

  function automatic int unsigned flash_first_page_pause(input bit [31:0] address,
      input int unsigned initial_latency);
    int unsigned access_time;
    access_time=initial_latency+address%FLASH_READ_SUBPAGE_WORDS;
    return access_time>FLASH_READ_PAGE_WORDS ? access_time-FLASH_READ_PAGE_WORDS : 0;
  endfunction

  function automatic bit valid_flash_config(input logic [15:0] value);
    return !$isunknown(value) && (value & FLASH_CR_RESERVED)==FLASH_CR_RESERVED &&
           flash_config_latency(value)!=0 && flash_config_wrap(value)!=0;
  endfunction

  function automatic bit enter_flash_crc(ref id_cfi_state_t id,input program_state_t program_cfg,
      input bit [31:0] address,const ref logic [31:0] words[$]);
    if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
       program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
       address[10:0]!=UNLOCK_FIRST[10:0] || words[0][7:0]!==8'h78) return 0;
    id.unlock_step=0;
    return 1;
  endfunction

  function automatic crc_action_t decode_flash_crc_command(input bit [31:0] address,
      const ref logic [31:0] words[$]);
    if(words.size()!=1) return CRC_INVALID;
    case(words[0][7:0])
      8'hc3: return CRC_LOAD_START;
      8'h3c: return CRC_LOAD_END;
      8'hc0: return CRC_SUSPEND;
      8'hc1: return CRC_RESUME;
      8'h60: return CRC_SELECT_RESULT;
      8'hf0: return CRC_EXIT;
      8'h70: if(address[10:0]==UNLOCK_FIRST[10:0]) return CRC_READ_SR;
      8'h71: if(address[10:0]==UNLOCK_FIRST[10:0]) return CRC_CLEAR_SR;
      default: ;
    endcase
    return CRC_INVALID;
  endfunction

  function automatic asp_action_t decode_asp_command(ref asp_state_t asp,ref id_cfi_state_t id,
      input program_state_t program_cfg,input bit [31:0] address,
      const ref logic [31:0] words[$],input bit read_password_restricted);
    logic [15:0] value;
    if(asp.space==ASP_ARRAY) begin
      if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
         program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
         address[10:0]!=UNLOCK_FIRST[10:0]) return ASP_OTHER;
      case(words[0][7:0])
        8'h40: if(!read_password_restricted) asp.space=ASP_REGISTER;
               else return ASP_OTHER;
        8'h60: asp.space=ASP_PASSWORD;
        default: return ASP_OTHER;
      endcase
      id.unlock_step=0;
      return ASP_HANDLED;
    end
    if(words.size()!=1) begin
      asp.step=ASP_IDLE;
      asp.supplied=0;
      return ASP_INVALID;
    end
    value=words[0][15:0];
    case(asp.step)
      ASP_DATA: begin
        asp.step=ASP_IDLE;
        if($isunknown(value)) return ASP_INVALID;
        if(asp.space==ASP_REGISTER) return ASP_PROGRAM_REGISTER;
        if(address<=3) return ASP_PROGRAM_PASSWORD;
        return ASP_INVALID;
      end
      ASP_EXIT_WAIT: begin
        asp.step=ASP_IDLE;
        if(value[7:0]!==8'h00) return ASP_INVALID;
        asp='0;
        return ASP_HANDLED;
      end
      ASP_UNLOCK_COUNT: begin
        asp.step=ASP_IDLE;
        asp.supplied=0;
        if(address!=0 || value!==16'h0003) return ASP_INVALID;
        asp.step=ASP_UNLOCK_DATA;
        return ASP_HANDLED;
      end
      ASP_UNLOCK_DATA: begin
        if(address>3 || $isunknown(value) || asp.supplied[address[1:0]]) begin
          asp.step=ASP_IDLE;
          asp.supplied=0;
          return ASP_INVALID;
        end
        asp.supplied[address[1:0]]=1;
        if(&asp.supplied) asp.step=ASP_UNLOCK_CONFIRM;
        return ASP_PASSWORD_WORD;
      end
      ASP_UNLOCK_CONFIRM: begin
        asp.step=ASP_IDLE;
        asp.supplied=0;
        if(address==0 && value[7:0]===8'h29) return ASP_UNLOCK_PASSWORD;
        return ASP_INVALID;
      end
      default: ;
    endcase
    case(value[7:0])
      8'hf0: asp='0;
      8'h90: asp.step=ASP_EXIT_WAIT;
      8'h70: if(address[10:0]==UNLOCK_FIRST[10:0]) return ASP_READ_SR;
             else return ASP_INVALID;
      8'h71: if(address[10:0]==UNLOCK_FIRST[10:0]) return ASP_CLEAR_SR;
             else return ASP_INVALID;
      8'ha0: if(!read_password_restricted || asp.space==ASP_PASSWORD) asp.step=ASP_DATA;
             else return ASP_INVALID;
      8'h25: if(asp.space==ASP_PASSWORD && address==0) asp.step=ASP_UNLOCK_COUNT;
             else return ASP_INVALID;
      default: return ASP_INVALID;
    endcase
    return ASP_HANDLED;
  endfunction
  localparam bit [15:0] ICR_OUTPUT_MASK=16'h8000, IRQ_READY=16'h0010,
                        IRQ_ECC_DOUBLE=16'h0002, IRQ_ECC_SINGLE=16'h0001,
                        ISR_POR=16'h0004;
  localparam bit [15:0] IRQ_EVENT_MASK=IRQ_READY | IRQ_ECC_DOUBLE | IRQ_ECC_SINGLE;
  localparam bit [15:0] ICR_WRITABLE=ICR_OUTPUT_MASK | IRQ_EVENT_MASK;
  localparam bit [15:0] ISR_WRITABLE=IRQ_EVENT_MASK | ISR_POR;

  function automatic interrupt_access_t decode_interrupt_entry(ref id_cfi_state_t id,
      input program_state_t program_cfg,input bit [31:0] address,
      const ref logic [31:0] words[$]);
    interrupt_access_t access_kind;
    if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
       program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
       address[10:0]!=UNLOCK_FIRST[10:0]) return IRQ_NONE;
    case(words[0][7:0])
      8'hc4: access_kind=IRQ_READ_ICR;
      8'hc5: access_kind=IRQ_READ_ISR;
      8'h36: access_kind=IRQ_LOAD_ICR;
      8'h37: access_kind=IRQ_CLEAR_ISR;
      default: return IRQ_NONE;
    endcase
    id.unlock_step=0;
    return access_kind;
  endfunction

  function automatic ecc_action_t decode_ecc_command(ref ecc_state_t ecc,ref id_cfi_state_t id,
      input program_state_t program_cfg,input bit [31:0] address,const ref logic [31:0] words[$]);
    logic [7:0] command;
    bit exiting_ecc;
    if(ecc.space==ECC_ARRAY) begin
      if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
         program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
         address[10:0]!=UNLOCK_FIRST[10:0]) return ECC_OTHER;
      case(words[0][7:0])
        8'h75: ecc.space=ECC_STATUS;
        8'hc7: ecc.space=ECC_VCR_READ;
        8'h38: ecc.space=ECC_VCR_LOAD;
        8'hc6: ecc.space=FLASH_NVCR_READ;
        8'h39: ecc.space=FLASH_NVCR_LOAD;
        8'h3c: ecc.space=FLASH_PORTIME_READ;
        8'h34: ecc.space=FLASH_PORTIME_LOAD;
        8'hc8: begin id.unlock_step=0; return FLASH_ERASE_NVCR; end
        default: return ECC_OTHER;
      endcase
      id.unlock_step=0;
      return ECC_HANDLED;
    end
    if(words.size()!=1) return ECC_INVALID;
    if(ecc.space==ECC_VCR_LOAD) begin
      ecc='0;
      return ECC_LOAD_VCR;
    end
    if(ecc.space==FLASH_NVCR_LOAD) begin
      ecc='0;
      return FLASH_LOAD_NVCR;
    end
    if(ecc.space==FLASH_PORTIME_LOAD) begin
      ecc='0;
      return FLASH_LOAD_PORTIME;
    end
    command=words[0][7:0];
    if(command===8'hf0) begin
      exiting_ecc=ecc.space==ECC_STATUS;
      ecc='0;
      return exiting_ecc?ECC_EXIT:ECC_HANDLED;
    end
    if(ecc.space!=ECC_STATUS) return ECC_INVALID;
    case(command)
      8'h60: begin ecc.register_read=1; return ECC_HANDLED; end
      8'h50: begin ecc.register_read=0; return ECC_CLEAR_COUNTER; end
      default: return ECC_INVALID;
    endcase
  endfunction

  function automatic protection_action_t decode_protection_command(
      ref protection_state_t protection,ref id_cfi_state_t id,input program_state_t program_cfg,
      input bit [31:0] address,const ref logic [31:0] words[$]);
    logic [7:0] command;
    protection_step_t step;
    if(protection.space==PROTECTION_ARRAY) begin
      if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
         program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
         address[10:0]!=UNLOCK_FIRST[10:0]) return PROTECTION_OTHER;
      case(words[0][7:0])
        8'he0: protection.space=PROTECTION_DYB;
        8'hc0: protection.space=PROTECTION_PPB;
        8'h50: protection.space=PROTECTION_PPB_LOCK;
        default: return PROTECTION_OTHER;
      endcase
      id.unlock_step=0;
      return PROTECTION_HANDLED;
    end
    step=protection.step;
    protection.step=PROTECTION_IDLE;
    protection.combined_read=0;
    if(words.size()!=1) return PROTECTION_INVALID;
    command=words[0][7:0];
    if(command===8'hf0) begin
      protection='0;
      return PROTECTION_HANDLED;
    end
    case(step)
      PROTECTION_WRITE: begin
        if(command===8'h00) return PROTECTION_SET;
        if(command===8'h01 && protection.space==PROTECTION_DYB) return PROTECTION_CLEAR;
        return PROTECTION_INVALID;
      end
      PROTECTION_ERASE: begin
        if(command===8'h30 && address==0) return PROTECTION_ERASE_ALL;
        return PROTECTION_INVALID;
      end
      PROTECTION_EXIT: begin
        if(command!==8'h00) return PROTECTION_INVALID;
        protection='0;
        return PROTECTION_HANDLED;
      end
      default: ;
    endcase
    case(command)
      8'ha0: protection.step=PROTECTION_WRITE;
      8'h80: if(protection.space==PROTECTION_PPB) protection.step=PROTECTION_ERASE;
             else return PROTECTION_INVALID;
      8'h90: protection.step=PROTECTION_EXIT;
      8'h60: if(protection.space inside {PROTECTION_DYB,PROTECTION_PPB}) protection.combined_read=1;
             else return PROTECTION_INVALID;
      8'h70: if(address[10:0]==UNLOCK_FIRST[10:0]) return PROTECTION_READ_SR;
             else return PROTECTION_INVALID;
      8'h71: return PROTECTION_CLEAR_SR;
      default: return PROTECTION_INVALID;
    endcase
    return PROTECTION_HANDLED;
  endfunction
  typedef enum {OP_IDLE, OP_RUNNING, OP_SUSPEND_PENDING, OP_SUSPENDED} operation_phase_t;
  typedef struct {
    operation_phase_t phase;
    realtime completion_time,suspend_time,remaining_time;
  } embedded_operation_t;

  function automatic bit operation_busy(input embedded_operation_t op);
    return op.phase inside {OP_RUNNING,OP_SUSPEND_PENDING};
  endfunction

  function automatic bit advance_operation(ref embedded_operation_t op,input realtime now);
    if(!operation_busy(op)) return 0;
    if(op.phase==OP_SUSPEND_PENDING && op.suspend_time<op.completion_time && now>=op.suspend_time) begin
      op.remaining_time=op.completion_time-op.suspend_time;
      op.phase=OP_SUSPENDED;
    end else if(now>=op.completion_time) begin
      op.phase=OP_IDLE;
      return 1;
    end
    return 0;
  endfunction

  function automatic flash_action_t operation_control(input logic [7:0] command);
    case(command)
      8'hb0: return CMD_ERASE_SUSPEND;
      8'h30: return CMD_ERASE_RESUME;
      8'h51: return CMD_PROGRAM_SUSPEND;
      8'h50: return CMD_PROGRAM_RESUME;
      default: return CMD_INVALID;
    endcase
  endfunction

  function automatic bit apply_id_cfi_command(ref id_cfi_state_t state,
      input bit [31:0] address,input logic [7:0] command,input bit [31:0] sector_base);
    bit first_address,second_address,id_select;
    first_address=address[10:0]==UNLOCK_FIRST[10:0];
    second_address=address[10:0]==UNLOCK_SECOND[10:0];
    if(command inside {8'hf0,8'hff}) begin
      state='0;
      return 1;
    end
    id_select=!state.active && state.unlock_step==2 && command===8'h90;
    if(first_address && (command===8'h98 || id_select)) begin
      state.active=1;
      state.unlock_step=0;
      state.sector_base=sector_base;
      return 1;
    end
    if(!state.active && first_address && command===8'haa) begin
      state.unlock_step=1;
      return 1;
    end
    if(!state.active && second_address && command===8'h55 && state.unlock_step==1) begin
      state.unlock_step=2;
      return 1;
    end
    state.unlock_step=0;
    return 0;
  endfunction

  function automatic flash_action_t abort_program_sequence(ref program_state_t program_cfg);
    program_cfg.erase_step=0;
    if(program_cfg.phase inside {BUFFER_COUNT,BUFFER_LOAD,BUFFER_CONFIRM}) begin
      program_cfg.phase=PROGRAM_IDLE;
      program_cfg.aborted=1;
      return CMD_BUFFER_ABORT;
    end
    program_cfg.phase=PROGRAM_IDLE;
    return CMD_INVALID;
  endfunction

  function automatic flash_action_t decode_flash_command(ref id_cfi_state_t id,
      ref program_state_t program_cfg,input bit [31:0] address,
      const ref logic [31:0] words[$],input int unsigned sector_words,
      input longint unsigned capacity_words=0,input bit [1:0] mapping=2'b10);
    bit unlock_address;
    bit [31:0] sector_base;
    flash_sector_t sector;
    logic [7:0] command;
    if(!words.size()) return abort_program_sequence(program_cfg);
    unlock_address=address[10:0]==UNLOCK_FIRST[10:0];
    sector=flash_sector_at(address,sector_words,capacity_words,mapping);
    sector_base=sector.first_word;
    command=words[0][7:0];
    if(program_cfg.phase==WORD_LOAD) begin
      program_cfg.phase=PROGRAM_IDLE;
      if(words.size()>WRITE_BUFFER_WORDS-int'(address[7:0])) return CMD_INVALID;
      foreach(words[i]) if($isunknown(words[i][15:0])) return CMD_INVALID;
      program_cfg.first_word=address;
      return CMD_WORD_DATA;
    end
    if(program_cfg.phase!=PROGRAM_IDLE) begin
      if(words.size()!=1 || sector_base!=program_cfg.sector_base)
        return abort_program_sequence(program_cfg);
      case(program_cfg.phase)
        BUFFER_COUNT: begin
          if($isunknown(words[0][15:0]) || words[0][15:0]>=WRITE_BUFFER_WORDS)
            return abort_program_sequence(program_cfg);
          program_cfg.expected=int'(words[0][15:0])+1;
          program_cfg.loaded=0;
          program_cfg.phase=BUFFER_LOAD;
          return CMD_OTHER;
        end
        BUFFER_LOAD: begin
          if($isunknown(words[0][15:0])) return abort_program_sequence(program_cfg);
          if(!program_cfg.loaded) program_cfg.first_word=address;
          if(address!=program_cfg.first_word+program_cfg.loaded || address[31:8]!=program_cfg.first_word[31:8])
            return abort_program_sequence(program_cfg);
          program_cfg.loaded++;
          if(program_cfg.loaded==program_cfg.expected) program_cfg.phase=BUFFER_CONFIRM;
          return CMD_BUFFER_DATA;
        end
        BUFFER_CONFIRM: begin
          if(command!==8'h29) return abort_program_sequence(program_cfg);
          program_cfg.phase=PROGRAM_IDLE;
          return CMD_BUFFER_START;
        end
        default: return CMD_INVALID;
      endcase
    end
    if(words.size()!=1) return CMD_INVALID;
    if(unlock_address && command===8'h70) return CMD_STATUS;
    if(unlock_address && command===8'h71) begin
      program_cfg.aborted=0;
      program_cfg.erase_step=0;
      id.unlock_step=0;
      return CMD_CLEAR;
    end
    if(command inside {8'hf0,8'hff}) begin
      if(program_cfg.aborted && !(command==8'hf0 && unlock_address && id.unlock_step==2))
        return CMD_INVALID;
      program_cfg='0;
      id='0;
      return CMD_RESET;
    end
    if(program_cfg.erase_step!=0) begin
      case(program_cfg.erase_step)
        1: if(unlock_address && command===8'haa) begin program_cfg.erase_step=2; return CMD_OTHER; end
        2: if(address[10:0]==UNLOCK_SECOND[10:0] && command===8'h55) begin
          program_cfg.erase_step=3; return CMD_OTHER;
        end
        3: begin
          program_cfg.erase_step=0;
          if(unlock_address && command===8'h10) return CMD_CHIP_ERASE;
          if(command===8'h30) return CMD_SECTOR_ERASE;
        end
        default: ;
      endcase
      program_cfg.erase_step=0;
      return CMD_INVALID;
    end
    if(operation_control(command)!=CMD_INVALID) return operation_control(command);
    if(!id.active && !program_cfg.aborted && id.unlock_step==2 && command===8'hb9) begin
      id.unlock_step=0;
      return CMD_ENTER_DPD;
    end
    if(!id.active && !program_cfg.aborted && unlock_address &&
       (command inside {8'h33,8'hd0})) begin
      id.unlock_step=0;
      return command==8'h33 ? CMD_BLANK_CHECK : CMD_EVALUATE_ERASE_STATUS;
    end
    if(!id.active && !program_cfg.aborted && id.unlock_step==2) begin
      if(unlock_address && command===8'h80) begin
        id.unlock_step=0;
        program_cfg.erase_step=1;
        return CMD_OTHER;
      end
      if(unlock_address && command===8'ha0) begin
        id.unlock_step=0;
        program_cfg.phase=WORD_LOAD;
        return CMD_OTHER;
      end
      if(command===8'h25) begin
        id.unlock_step=0;
        program_cfg.phase=BUFFER_COUNT;
        program_cfg.sector_base=sector_base;
        return CMD_BUFFER_SETUP;
      end
    end
    if(program_cfg.aborted && !((unlock_address && command===8'haa) ||
        (address[10:0]==UNLOCK_SECOND[10:0] && command===8'h55 && id.unlock_step==1)))
      return CMD_INVALID;
    return apply_id_cfi_command(id,address,command,sector_base) ? CMD_OTHER : CMD_INVALID;
  endfunction

  function automatic bit enter_ssr(ref ssr_state_t ssr,ref id_cfi_state_t id,
      input program_state_t program_cfg,input bit [31:0] address,
      const ref logic [31:0] words[$],input int unsigned sector_words,
      input longint unsigned capacity_words=0,input bit [1:0] mapping=2'b10);
    flash_sector_t sector;
    if(id.active || id.unlock_step!=2 || program_cfg.phase!=PROGRAM_IDLE ||
       program_cfg.aborted || program_cfg.erase_step || words.size()!=1 ||
       address[10:0]!=UNLOCK_FIRST[10:0] || words[0][7:0]!==8'h88) return 0;
    id.unlock_step=0;
    ssr='0;
    ssr.active=1;
    sector=flash_sector_at(address,sector_words,capacity_words,mapping);
    ssr.sector_base=sector.first_word;
    ssr.sector_words=sector.word_count;
    return 1;
  endfunction

  function automatic flash_action_t decode_ssr_command(ref ssr_state_t ssr,
      ref program_state_t program_cfg,input bit [31:0] address,
      const ref logic [31:0] words[$],input int unsigned sector_words,
      input longint unsigned capacity_words=0,input bit [1:0] mapping=2'b10);
    flash_action_t action;
    logic [7:0] command;
    if(ssr.legacy_exit_pending) begin
      ssr.legacy_exit_pending=0;
      if(words.size()!=1 || words[0][7:0]!==8'h00) return CMD_INVALID;
      program_cfg='0;
      ssr='0;
      return CMD_RESET;
    end
    if(program_cfg.phase==PROGRAM_IDLE && words.size()==1) begin
      command=words[0][7:0];
      if(program_cfg.aborted && command===8'h71) return CMD_INVALID;
      if(address[10:0]==UNLOCK_FIRST[10:0] && ssr.decode.unlock_step==2 && command===8'h90) begin
        ssr.legacy_exit_pending=1;
        ssr.decode.unlock_step=0;
        return CMD_OTHER;
      end
      if(!(command inside {8'haa,8'h55,8'ha0,8'h25,8'h70,8'h71,8'hf0,8'hff})) begin
        ssr.decode.unlock_step=0;
        return CMD_INVALID;
      end
    end
    action=decode_flash_command(ssr.decode,program_cfg,address,words,sector_words,capacity_words,mapping);
    if(action==CMD_RESET) ssr='0;
    return action;
  endfunction
endpackage

interface hyperbus_if(input logic clk, rst_n);
  timeunit 1ns; timeprecision 1ps;
  // Only the active agent calls idle and transfer. Wire inputs to external pins.
  logic cs_n;
  logic ck;
  logic [7:0] dq_out;
  logic dq_oe;
  logic rwds_out;
  logic rwds_oe;
  wire [7:0] dq_in;
  wire rwds_in;
  wire hyperflash_rsto_in;
  wire hyperflash_psc_out,hyperflash_psc_n_out;
  wire hyperflash_psc_in,hyperflash_psc_n_in;
  bit hyperflash_dcars_enabled,hyperflash_psc_selected;
  realtime hyperflash_psc_phase_ns,hyperflash_psc_active_phase_ns;
  logic hyperflash_psc_shifted=0;
  assign hyperflash_psc_out=(rst_n===1 && cs_n===0 && hyperflash_psc_selected)
                            ? hyperflash_psc_shifted : 1'b0;
  assign hyperflash_psc_n_out=~hyperflash_psc_out;
  always @(ck) if(hyperflash_psc_selected)
    hyperflash_psc_shifted <= #(hyperflash_psc_active_phase_ns) ck;
  modport peer(input cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, output dq_in, rwds_in);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask

  task automatic idle();
    cs_n=1; ck='0; dq_out='0; dq_oe='0; rwds_out='0; rwds_oe='0;
    hyperflash_psc_selected=0;
  endtask
  task automatic transfer(
    input bit [47:0] ca,
    input bit [15:0] data,
    input bit [1:0] mask,
    input bit [5:0] latency,
    output logic [31:0] result);
    result='0;
    if(ca[47:46]!=0 || latency<3) $fatal(1,"Expected memory write and latency >=3");
    cs_n=0; dq_oe=1; tick();
    for(int i=5;i>=0;i--) begin dq_out=ca[i*8+:8]; tick(); ck=!ck; tick(); end
    dq_oe=0;
    repeat(2*(int'(latency)-3)) begin tick(); ck=!ck; tick(); end
    dq_oe=1; rwds_oe=1;
    for(int i=1;i>=0;i--) begin
      dq_out=data[i*8+:8]; rwds_out=mask[i]; tick(); ck=!ck; tick();
    end
    cs_n=1; dq_oe=0; rwds_oe=0; tick();
  endtask
  clocking mon @(posedge clk);
    default input #1step;
    input rst_n, cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, dq_in, rwds_in, hyperflash_rsto_in;
  endclocking
  hyperbus_checker u_checker (.*);
  `include "hyperbus_block.svh"
endinterface
