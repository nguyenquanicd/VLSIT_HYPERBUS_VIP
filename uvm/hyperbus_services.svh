// SPDX-License-Identifier: Apache-2.0
// Commands execute in the active driver under its reset and timeout policy.
virtual class hyperbus_service_item extends hyperbus_item;
  function new(string name="hyperbus_service_item");
    super.new(name);
    extended_mode=1;
  endfunction
  pure virtual task execute(virtual hyperbus_if bus);
endclass

class hyperbus_service_seq #(type CMD=hyperbus_item) extends uvm_sequence #(hyperbus_item);
  typedef hyperbus_service_seq #(CMD) self_t;
  `uvm_object_param_utils(self_t)
  CMD command;
  function new(string name="hyperbus_service_seq");
    super.new(name);
    command=CMD::type_id::create("command");
  endfunction
  virtual task body();
    if(command==null) `uvm_fatal("SERVICE","Missing command")
    start_item(command);
    finish_item(command);
  endtask
endclass

class hyperbus_hyperflash_id_cfi_cmd extends hyperbus_service_item;
  logic [31:0] p_sector_base=0;
  int unsigned p_word_count='h7a,p_read_latency=16;
  bit p_autoselect;
  logic [31:0] p_words[$];
  `uvm_object_utils_begin(hyperbus_hyperflash_id_cfi_cmd)
    `uvm_field_int(p_sector_base,UVM_DEFAULT)
    `uvm_field_int(p_word_count,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_autoselect,UVM_DEFAULT)
    `uvm_field_queue_int(p_words,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_id_cfi_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_read_id_cfi(p_sector_base,p_word_count,p_read_latency,p_autoselect,p_words,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_id_cfi_cmd) hyperbus_hyperflash_id_cfi_seq;

class hyperbus_hyperflash_program_cmd extends hyperbus_service_item;
  logic [31:0] p_address=0,p_payload[$];
  logic [15:0] p_flash_status;
  bit p_buffered,p_wait_for_completion=1;
  int unsigned p_sector_words=131072,p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_program_cmd)
    `uvm_field_int(p_address,UVM_DEFAULT)
    `uvm_field_queue_int(p_payload,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_buffered,UVM_DEFAULT)
    `uvm_field_int(p_wait_for_completion,UVM_DEFAULT)
    `uvm_field_int(p_sector_words,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_program_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_program(p_address,p_payload,p_buffered,p_sector_words,p_read_latency,p_polls,p_flash_status,
                           status,p_wait_for_completion);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_program_cmd) hyperbus_hyperflash_program_seq;

class hyperbus_hyperflash_erase_cmd extends hyperbus_service_item;
  logic [31:0] p_sector_address=0;
  logic [15:0] p_flash_status;
  bit p_chip_erase,p_wait_for_completion=1;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_erase_cmd)
    `uvm_field_int(p_sector_address,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_chip_erase,UVM_DEFAULT)
    `uvm_field_int(p_wait_for_completion,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_erase_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_erase(p_sector_address,p_chip_erase,p_read_latency,p_polls,p_flash_status,
                         status,p_wait_for_completion);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_erase_cmd) hyperbus_hyperflash_erase_seq;

class hyperbus_hyperflash_protection_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::protection_request_t request_t;
  request_t p_request=hyperflash_pkg::READ_SECTOR_PROTECTION;
  logic [31:0] p_address=0;
  logic [15:0] p_value,p_flash_status;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_protection_cmd)
    `uvm_field_enum(request_t,p_request,UVM_DEFAULT)
    `uvm_field_int(p_address,UVM_DEFAULT)
    `uvm_field_int(p_value,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_protection_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_sector_protection(p_request,p_address,p_read_latency,p_polls,p_value,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_protection_cmd) hyperbus_hyperflash_protection_seq;

class hyperbus_hyperflash_blank_check_cmd extends hyperbus_service_item;
  logic [31:0] p_sector_base=0;
  logic p_blank;
  logic [15:0] p_flash_status;
  int unsigned p_read_latency=16,p_polls=250000;
  `uvm_object_utils_begin(hyperbus_hyperflash_blank_check_cmd)
    `uvm_field_int(p_sector_base,UVM_DEFAULT)
    `uvm_field_int(p_blank,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_blank_check_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_blank_check(p_sector_base,p_read_latency,p_polls,p_blank,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_blank_check_cmd) hyperbus_hyperflash_blank_check_seq;

class hyperbus_hyperflash_evaluate_erase_cmd extends hyperbus_service_item;
  logic [31:0] p_sector_base=0;
  logic p_completed;
  logic [15:0] p_flash_status;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_evaluate_erase_cmd)
    `uvm_field_int(p_sector_base,UVM_DEFAULT)
    `uvm_field_int(p_completed,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_evaluate_erase_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_evaluate_erase_status(p_sector_base,p_read_latency,p_polls,
                                       p_completed,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_evaluate_erase_cmd) hyperbus_hyperflash_evaluate_erase_seq;

class hyperbus_hyperflash_ecc_cmd extends hyperbus_service_item;
  logic [31:0] p_address=0,p_trap_address;
  logic [15:0] p_ecc_status,p_error_count;
  bit p_read_counter,p_clear_counter,p_configure_stall,p_enable_stall=1;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_ecc_cmd)
    `uvm_field_int(p_address,UVM_DEFAULT)
    `uvm_field_int(p_trap_address,UVM_DEFAULT)
    `uvm_field_int(p_ecc_status,UVM_DEFAULT)
    `uvm_field_int(p_error_count,UVM_DEFAULT)
    `uvm_field_int(p_read_counter,UVM_DEFAULT)
    `uvm_field_int(p_clear_counter,UVM_DEFAULT)
    `uvm_field_int(p_configure_stall,UVM_DEFAULT)
    `uvm_field_int(p_enable_stall,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_ecc_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    if(p_configure_stall) begin
      p_ecc_status='x; p_error_count='x; p_trap_address='x;
      bus.hyperflash_set_ecc_rwds_stall(p_enable_stall,p_read_latency,p_polls,status);
    end else bus.hyperflash_read_ecc(p_address,p_read_latency,p_polls,p_read_counter,p_clear_counter,
                                   p_ecc_status,p_error_count,p_trap_address,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_ecc_cmd) hyperbus_hyperflash_ecc_seq;

class hyperbus_hyperflash_interrupt_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::interrupt_access_t access_t;
  access_t p_access=hyperflash_pkg::IRQ_READ_ISR;
  logic [15:0] p_value=16'hffff,p_result;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_interrupt_cmd)
    `uvm_field_enum(access_t,p_access,UVM_DEFAULT)
    `uvm_field_int(p_value,UVM_DEFAULT)
    `uvm_field_int(p_result,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_interrupt_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_interrupt_access(p_access,p_value,p_read_latency,p_polls,p_result,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_interrupt_cmd) hyperbus_hyperflash_interrupt_seq;

class hyperbus_hyperflash_configuration_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::config_request_t request_t;
  request_t p_request=hyperflash_pkg::READ_VCR;
  logic [15:0] p_value=hyperflash_pkg::ECC_VCR_RESET,p_result,p_flash_status;
  int unsigned p_read_latency=16,p_polls=32768;
  `uvm_object_utils_begin(hyperbus_hyperflash_configuration_cmd)
    `uvm_field_enum(request_t,p_request,UVM_DEFAULT)
    `uvm_field_int(p_value,UVM_DEFAULT)
    `uvm_field_int(p_result,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_configuration_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_configuration(p_request,p_value,p_read_latency,p_polls,p_result,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_configuration_cmd) hyperbus_hyperflash_configuration_seq;

class hyperbus_hyperflash_read_burst_cmd extends hyperbus_service_item;
  logic [31:0] p_word_address=0;
  logic [15:0] p_data[$];
  int unsigned p_word_count=16,p_read_latency=16,p_wrap_words=16;
  bit p_linear=1;
  `uvm_object_utils_begin(hyperbus_hyperflash_read_burst_cmd)
    `uvm_field_int(p_word_address,UVM_DEFAULT)
    `uvm_field_queue_int(p_data,UVM_DEFAULT)
    `uvm_field_int(p_word_count,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_wrap_words,UVM_DEFAULT)
    `uvm_field_int(p_linear,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_read_burst_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_read_burst(p_word_address,p_word_count,p_read_latency,p_linear,p_wrap_words,p_data,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_read_burst_cmd) hyperbus_hyperflash_read_burst_seq;

class hyperbus_hyperflash_ssr_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::ssr_request_t request_t;
  request_t p_request=hyperflash_pkg::READ_SSR;
  logic [31:0] p_sector_base=0;
  int unsigned p_offset=0,p_word_count=8,p_region=1;
  int unsigned p_sector_words=131072,p_read_latency=16,p_polls=4096;
  logic [15:0] p_data[$],p_flash_status;
  bit p_buffered;
  `uvm_object_utils_begin(hyperbus_hyperflash_ssr_cmd)
    `uvm_field_enum(request_t,p_request,UVM_DEFAULT)
    `uvm_field_int(p_sector_base,UVM_DEFAULT)
    `uvm_field_int(p_offset,UVM_DEFAULT)
    `uvm_field_int(p_word_count,UVM_DEFAULT)
    `uvm_field_int(p_region,UVM_DEFAULT)
    `uvm_field_int(p_sector_words,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
    `uvm_field_queue_int(p_data,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_buffered,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_ssr_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    p_flash_status='x;
    case(p_request)
      hyperflash_pkg::READ_SSR:
        bus.hyperflash_read_ssr(p_sector_base,p_offset,p_word_count,p_read_latency,p_polls,p_data,status);
      hyperflash_pkg::PROGRAM_SSR:
        bus.hyperflash_program_ssr(p_sector_base,p_offset,p_sector_words,p_read_latency,p_polls,
                                   p_data,p_buffered,p_flash_status,status);
      hyperflash_pkg::LOCK_SSR_REGION:
        bus.hyperflash_lock_ssr_region(p_sector_base,p_region,p_sector_words,p_read_latency,p_polls,
                                       p_flash_status,status);
      default: status=1;
    endcase
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_ssr_cmd) hyperbus_hyperflash_ssr_seq;

class hyperbus_hyperflash_asp_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::asp_request_t request_t;
  request_t p_request=hyperflash_pkg::READ_ASPR;
  logic [15:0] p_asp_value=hyperflash_pkg::ASPR_RESET,p_asp_result,p_flash_status;
  logic [63:0] p_password,p_password_result;
  int unsigned p_read_latency=16,p_polls=4096;
  `uvm_object_utils_begin(hyperbus_hyperflash_asp_cmd)
    `uvm_field_enum(request_t,p_request,UVM_DEFAULT)
    `uvm_field_int(p_asp_value,UVM_DEFAULT)
    `uvm_field_int(p_asp_result,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_password,UVM_DEFAULT | UVM_NOPRINT | UVM_NORECORD)
    `uvm_field_int(p_password_result,UVM_DEFAULT | UVM_NOPRINT | UVM_NORECORD)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_asp_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_asp_access(p_request,p_asp_value,p_password,p_read_latency,p_polls,
                              p_asp_result,p_flash_status,p_password_result,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_asp_cmd) hyperbus_hyperflash_asp_seq;

class hyperbus_hyperflash_crc_cmd extends hyperbus_service_item;
  typedef hyperflash_pkg::crc_request_t request_t;
  request_t p_request=hyperflash_pkg::CRC_RUN;
  logic [31:0] p_first_word=0,p_last_word=2,p_crc;
  logic [15:0] p_flash_status;
  int unsigned p_read_latency=16,p_polls=4096;
  `uvm_object_utils_begin(hyperbus_hyperflash_crc_cmd)
    `uvm_field_enum(request_t,p_request,UVM_DEFAULT)
    `uvm_field_int(p_first_word,UVM_DEFAULT)
    `uvm_field_int(p_last_word,UVM_DEFAULT)
    `uvm_field_int(p_crc,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_crc_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_crc_access(p_request,p_first_word,p_last_word,p_read_latency,p_polls,
                              p_crc,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_crc_cmd) hyperbus_hyperflash_crc_seq;

class hyperbus_hyperflash_dpd_cmd extends hyperbus_service_item;
  bit p_enter=1;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_dpd_cmd)
    `uvm_field_int(p_enter,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_dpd_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_deep_power_down(p_enter,p_read_latency,p_polls,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_dpd_cmd) hyperbus_hyperflash_dpd_seq;

class hyperbus_hyperflash_portime_cmd extends hyperbus_service_item;
  bit p_write;
  logic [15:0] p_value=hyperflash_pkg::FLASH_PORTIME_ERASED,p_result,p_flash_status;
  int unsigned p_read_latency=16,p_polls=4096;
  `uvm_object_utils_begin(hyperbus_hyperflash_portime_cmd)
    `uvm_field_int(p_write,UVM_DEFAULT)
    `uvm_field_int(p_value,UVM_DEFAULT)
    `uvm_field_int(p_result,UVM_DEFAULT)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_portime_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_portime_access(p_write,p_value,p_read_latency,p_polls,p_result,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_portime_cmd) hyperbus_hyperflash_portime_seq;

class hyperbus_hyperflash_suspend_resume_cmd extends hyperbus_service_item;
  logic [15:0] p_flash_status;
  bit p_erase_operation,p_suspend_request=1;
  int unsigned p_read_latency=16,p_polls=1024;
  `uvm_object_utils_begin(hyperbus_hyperflash_suspend_resume_cmd)
    `uvm_field_int(p_flash_status,UVM_DEFAULT)
    `uvm_field_int(p_erase_operation,UVM_DEFAULT)
    `uvm_field_int(p_suspend_request,UVM_DEFAULT)
    `uvm_field_int(p_read_latency,UVM_DEFAULT)
    `uvm_field_int(p_polls,UVM_DEFAULT)
  `uvm_object_utils_end
  function new(string name="hyperbus_hyperflash_suspend_resume_cmd"); super.new(name); endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperflash_suspend_resume(p_erase_operation,p_suspend_request,p_read_latency,p_polls,p_flash_status,status);
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperflash_suspend_resume_cmd) hyperbus_hyperflash_suspend_resume_seq;

class hyperbus_train_read_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_train_read_cmd)
  bit[31:0] p_address; // input
  logic[15:0] p_known[$]; // input
  int unsigned p_latency; // input
  int unsigned p_taps; // input
  int unsigned p_attempts; // input
  int unsigned p_timeout_cycles; // input
  realtime p_step_ns; // input
  int p_selected; // output
  function new(string name="hyperbus_train_read_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_train_read_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_address=src.p_address;
    p_known=src.p_known;
    p_latency=src.p_latency;
    p_taps=src.p_taps;
    p_attempts=src.p_attempts;
    p_timeout_cycles=src.p_timeout_cycles;
    p_step_ns=src.p_step_ns;
    p_selected=src.p_selected;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_train_read_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_address!==other.p_address) return 0;
    if(p_known!==other.p_known) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_taps!==other.p_taps) return 0;
    if(p_attempts!==other.p_attempts) return 0;
    if(p_timeout_cycles!==other.p_timeout_cycles) return 0;
    if(p_step_ns!==other.p_step_ns) return 0;
    if(p_selected!==other.p_selected) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    if(!p_known.size() || !p_taps || !p_attempts) begin status=1; return; end
    bus.train_read(p_address,
      p_known,
      p_latency,
      p_taps,
      p_attempts,
      p_timeout_cycles,
      p_step_ns,
      p_selected);
    if(p_selected<0) status=2;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_train_read_cmd) hyperbus_train_read_seq;

class hyperbus_train_rom_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_train_rom_cmd)
  bit[31:0] p_addresses[$]; // input
  logic[15:0] p_expected[$]; // input
  int unsigned p_latency; // input
  int unsigned p_taps; // input
  int unsigned p_budget; // input
  int p_selected; // output
  function new(string name="hyperbus_train_rom_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_train_rom_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addresses=src.p_addresses;
    p_expected=src.p_expected;
    p_latency=src.p_latency;
    p_taps=src.p_taps;
    p_budget=src.p_budget;
    p_selected=src.p_selected;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_train_rom_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_expected!==other.p_expected) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_taps!==other.p_taps) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_selected!==other.p_selected) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    if(!p_addresses.size() || p_addresses.size()!=p_expected.size() || !p_taps) begin status=1; return; end
    bus.train_rom(p_addresses,
      p_expected,
      p_latency,
      p_taps,
      p_budget,
      p_selected);
    if(p_selected<0) status=2;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_train_rom_cmd) hyperbus_train_rom_seq;

class hyperbus_train_consensus_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_train_consensus_cmd)
  bit[31:0] p_base; // input
  int unsigned p_length; // input
  int unsigned p_latency; // input
  int unsigned p_taps; // input
  int unsigned p_attempts; // input
  int unsigned p_budget; // input
  int p_selected; // output
  logic[31:0] p_learned[$]; // output
  function new(string name="hyperbus_train_consensus_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_train_consensus_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_base=src.p_base;
    p_length=src.p_length;
    p_latency=src.p_latency;
    p_taps=src.p_taps;
    p_attempts=src.p_attempts;
    p_budget=src.p_budget;
    p_selected=src.p_selected;
    p_learned=src.p_learned;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_train_consensus_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_base!==other.p_base) return 0;
    if(p_length!==other.p_length) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_taps!==other.p_taps) return 0;
    if(p_attempts!==other.p_attempts) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_selected!==other.p_selected) return 0;
    if(p_learned!==other.p_learned) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    if(!p_length || !p_attempts || !p_taps) begin status=1; return; end
    bus.train_consensus(p_base,
      p_length,
      p_latency,
      p_taps,
      p_attempts,
      p_budget,
      p_selected,
      p_learned);
    if(p_selected<0) status=2;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_train_consensus_cmd) hyperbus_train_consensus_seq;

// Keep a dependent series on one sequencer. Results are independent copies.
class hyperbus_chain_seq extends uvm_sequence #(hyperbus_item);
  `uvm_object_utils(hyperbus_chain_seq)
  hyperbus_item requests[$],results[$];
  bit stop_on_error=1;
  int first_error;
  function new(string name="hyperbus_chain_seq");
    super.new(name);
  endfunction
  virtual function void prepare_step(int unsigned index_in_chain,hyperbus_item q);
  endfunction
  virtual task body();
    hyperbus_item q;
    first_error=-1;
    results.delete();
    foreach(requests[i]) if(requests[i]==null) `uvm_fatal("CHAIN","Null request")
    if(!requests.size()) return;
    lock();
    foreach(requests[i]) begin
      if(!$cast(q,requests[i].clone()) || q==null)
        `uvm_fatal("CHAIN","Clone failed")
      prepare_step(i,q);
      start_item(q);
      finish_item(q);
      results.push_back(q);
      if(q.completion!=hyperbus_item::OK) begin
        if(first_error<0) first_error=i;
        if(stop_on_error || q.aborted) break;
      end
    end
    unlock();
  endtask
endclass

class hyperbus_train_lanes_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_train_lanes_cmd)
  bit [31:0] p_addresses[$]; // input
  int unsigned p_lengths[$]; // input
  logic [15:0] p_expected[$]; // input
  int unsigned p_latency; // input
  int unsigned p_taps; // input
  int unsigned p_attempts; // input
  int unsigned p_budget; // input
  int unsigned p_min_span; // input
  bit p_variable_latency; // input
  bit [7:0] p_pass_masks[$]; // output
  int p_selected[$]; // output
  int unsigned p_spans[$]; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_train_lanes_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_train_lanes_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addresses=src.p_addresses;
    p_lengths=src.p_lengths;
    p_expected=src.p_expected;
    p_latency=src.p_latency;
    p_taps=src.p_taps;
    p_attempts=src.p_attempts;
    p_budget=src.p_budget;
    p_min_span=src.p_min_span;
    p_variable_latency=src.p_variable_latency;
    p_pass_masks=src.p_pass_masks;
    p_selected=src.p_selected;
    p_spans=src.p_spans;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_train_lanes_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_lengths!==other.p_lengths) return 0;
    if(p_expected!==other.p_expected) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_taps!==other.p_taps) return 0;
    if(p_attempts!==other.p_attempts) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_min_span!==other.p_min_span) return 0;
    if(p_variable_latency!==other.p_variable_latency) return 0;
    if(p_pass_masks!==other.p_pass_masks) return 0;
    if(p_selected!==other.p_selected) return 0;
    if(p_spans!==other.p_spans) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.train_lanes(p_addresses,
      p_lengths,
      p_expected,
      p_latency,
      p_taps,
      p_attempts,
      p_budget,
      p_min_span,
      p_variable_latency,
      p_pass_masks,
      p_selected,
      p_spans,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_train_lanes_cmd) hyperbus_train_lanes_seq;

class hyperbus_byte_burst_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_byte_burst_cmd)
  bit p_rd; // input
  bit [32:0] p_start_byte; // input
  int unsigned p_burst_mode; // input
  int unsigned p_wrap_words; // input
  int unsigned p_latency; // input
  bit p_variable_latency; // input
  int unsigned p_max_ck; // input
  int unsigned p_recovery_ticks; // input
  bit p_high_byte_first; // input
  logic [7:0] p_bytes[$]; // inout
  bit p_enables[$]; // input
  bit [31:0] p_effective[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_byte_burst_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_byte_burst_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_rd=src.p_rd;
    p_start_byte=src.p_start_byte;
    p_burst_mode=src.p_burst_mode;
    p_wrap_words=src.p_wrap_words;
    p_latency=src.p_latency;
    p_variable_latency=src.p_variable_latency;
    p_max_ck=src.p_max_ck;
    p_recovery_ticks=src.p_recovery_ticks;
    p_high_byte_first=src.p_high_byte_first;
    p_bytes=src.p_bytes;
    p_enables=src.p_enables;
    p_effective=src.p_effective;
    p_chunks=src.p_chunks;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_byte_burst_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_start_byte!==other.p_start_byte) return 0;
    if(p_burst_mode!==other.p_burst_mode) return 0;
    if(p_wrap_words!==other.p_wrap_words) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_variable_latency!==other.p_variable_latency) return 0;
    if(p_max_ck!==other.p_max_ck) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks) return 0;
    if(p_high_byte_first!==other.p_high_byte_first) return 0;
    if(p_bytes!==other.p_bytes) return 0;
    if(p_enables!==other.p_enables) return 0;
    if(p_effective!==other.p_effective) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.byte_burst(p_rd,
      p_start_byte,
      p_burst_mode,
      p_wrap_words,
      p_latency,
      p_variable_latency,
      p_max_ck,
      p_recovery_ticks,
      p_high_byte_first,
      p_bytes,
      p_enables,
      p_effective,
      p_chunks,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_byte_burst_cmd) hyperbus_byte_burst_seq;

class hyperbus_hyperram_register_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_hyperram_register_cmd)
  bit p_rd; // input
  bit [31:0] p_word_addr; // input
  logic [15:0] p_value; // input
  int unsigned p_recovery_ticks; // input
  int unsigned p_known_latency;
  bit p_known_variable_latency;
  logic [15:0] p_result; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_hyperram_register_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_hyperram_register_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_rd=src.p_rd;
    p_word_addr=src.p_word_addr;
    p_value=src.p_value;
    p_recovery_ticks=src.p_recovery_ticks;
    p_known_latency=src.p_known_latency;
    p_known_variable_latency=src.p_known_variable_latency;
    p_result=src.p_result;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_hyperram_register_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_word_addr!==other.p_word_addr) return 0;
    if(p_value!==other.p_value) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks || p_known_latency!==other.p_known_latency ||
       p_known_variable_latency!==other.p_known_variable_latency) return 0;
    if(p_result!==other.p_result) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperram_register(p_rd,
      p_word_addr,
      p_value,
      p_recovery_ticks,
      p_result,
      p_status,p_known_latency,p_known_variable_latency);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperram_register_cmd) hyperbus_hyperram_register_seq;

class hyperbus_hyperram_wake_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_hyperram_wake_cmd)
  int unsigned p_status; // output
  function new(string name="hyperbus_hyperram_wake_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_hyperram_wake_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_hyperram_wake_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.hyperram_wake(p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_hyperram_wake_cmd) hyperbus_hyperram_wake_seq;


class hyperbus_configured_burst_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_configured_burst_cmd)
  bit p_rd; // input
  bit [32:0] p_start_byte; // input
  bit p_linear; // input
  int unsigned p_max_ck; // input
  int unsigned p_recovery_ticks; // input
  time p_max_cs; // input
  bit p_high_byte_first; // input
  logic [7:0] p_bytes[$]; // inout
  bit p_enables[$]; // input
  bit [31:0] p_effective[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_configured_burst_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_configured_burst_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_rd=src.p_rd;
    p_start_byte=src.p_start_byte;
    p_linear=src.p_linear;
    p_max_ck=src.p_max_ck;
    p_recovery_ticks=src.p_recovery_ticks;
    p_max_cs=src.p_max_cs;
    p_high_byte_first=src.p_high_byte_first;
    p_bytes=src.p_bytes;
    p_enables=src.p_enables;
    p_effective=src.p_effective;
    p_chunks=src.p_chunks;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_configured_burst_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_start_byte!==other.p_start_byte) return 0;
    if(p_linear!==other.p_linear) return 0;
    if(p_max_ck!==other.p_max_ck) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks) return 0;
    if(p_max_cs!==other.p_max_cs) return 0;
    if(p_high_byte_first!==other.p_high_byte_first) return 0;
    if(p_bytes!==other.p_bytes) return 0;
    if(p_enables!==other.p_enables) return 0;
    if(p_effective!==other.p_effective) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.configured_burst(p_rd,
      p_start_byte,
      p_linear,
      p_max_ck,
      p_recovery_ticks,
      p_max_cs,
      p_high_byte_first,
      p_bytes,
      p_enables,
      p_effective,
      p_chunks,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_configured_burst_cmd) hyperbus_configured_burst_seq;


class hyperbus_planned_burst_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_planned_burst_cmd)
  bit p_rd; // input
  bit [32:0] p_start_byte; // input
  int unsigned p_burst_mode; // input
  int unsigned p_wrap_words; // input
  int unsigned p_latency; // input
  bit p_variable_latency; // input
  int unsigned p_max_ck; // input
  int unsigned p_recovery_ticks; // input
  bit p_high_byte_first; // input
  bit p_adapt; // input
  int unsigned p_region_words; // input
  logic [7:0] p_bytes[$]; // inout
  bit p_enables[$]; // input
  bit [31:0] p_effective[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_initial_cycles[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_planned_burst_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_planned_burst_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_rd=src.p_rd;
    p_start_byte=src.p_start_byte;
    p_burst_mode=src.p_burst_mode;
    p_wrap_words=src.p_wrap_words;
    p_latency=src.p_latency;
    p_variable_latency=src.p_variable_latency;
    p_max_ck=src.p_max_ck;
    p_recovery_ticks=src.p_recovery_ticks;
    p_high_byte_first=src.p_high_byte_first;
    p_adapt=src.p_adapt;
    p_region_words=src.p_region_words;
    p_bytes=src.p_bytes;
    p_enables=src.p_enables;
    p_effective=src.p_effective;
    p_chunks=src.p_chunks;
    p_initial_cycles=src.p_initial_cycles;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_planned_burst_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_start_byte!==other.p_start_byte) return 0;
    if(p_burst_mode!==other.p_burst_mode) return 0;
    if(p_wrap_words!==other.p_wrap_words) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_variable_latency!==other.p_variable_latency) return 0;
    if(p_max_ck!==other.p_max_ck) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks) return 0;
    if(p_high_byte_first!==other.p_high_byte_first) return 0;
    if(p_adapt!==other.p_adapt) return 0;
    if(p_region_words!==other.p_region_words) return 0;
    if(p_bytes!==other.p_bytes) return 0;
    if(p_enables!==other.p_enables) return 0;
    if(p_effective!==other.p_effective) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_initial_cycles!==other.p_initial_cycles) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.planned_burst(p_rd,
      p_start_byte,
      p_burst_mode,
      p_wrap_words,
      p_latency,
      p_variable_latency,
      p_max_ck,
      p_recovery_ticks,
      p_high_byte_first,
      p_adapt,
      p_region_words,
      p_bytes,
      p_enables,
      p_effective,
      p_chunks,
      p_initial_cycles,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_planned_burst_cmd) hyperbus_planned_burst_seq;


class hyperbus_train_lane_consensus_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_train_lane_consensus_cmd)
  bit [31:0] p_addresses[$]; // input
  int unsigned p_lengths[$]; // input
  int unsigned p_latency; // input
  int unsigned p_taps; // input
  int unsigned p_attempts; // input
  int unsigned p_budget; // input
  int unsigned p_min_span; // input
  bit p_variable_latency; // input
  bit [7:0] p_pass_masks[$]; // output
  int p_selected[$]; // output
  int unsigned p_spans[$]; // output
  logic [15:0] p_learned[$]; // output
  int unsigned p_eligible[$]; // output
  int unsigned p_votes[$]; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_train_lane_consensus_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_train_lane_consensus_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_addresses=src.p_addresses;
    p_lengths=src.p_lengths;
    p_latency=src.p_latency;
    p_taps=src.p_taps;
    p_attempts=src.p_attempts;
    p_budget=src.p_budget;
    p_min_span=src.p_min_span;
    p_variable_latency=src.p_variable_latency;
    p_pass_masks=src.p_pass_masks;
    p_selected=src.p_selected;
    p_spans=src.p_spans;
    p_learned=src.p_learned;
    p_eligible=src.p_eligible;
    p_votes=src.p_votes;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_train_lane_consensus_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_addresses!==other.p_addresses) return 0;
    if(p_lengths!==other.p_lengths) return 0;
    if(p_latency!==other.p_latency) return 0;
    if(p_taps!==other.p_taps) return 0;
    if(p_attempts!==other.p_attempts) return 0;
    if(p_budget!==other.p_budget) return 0;
    if(p_min_span!==other.p_min_span) return 0;
    if(p_variable_latency!==other.p_variable_latency) return 0;
    if(p_pass_masks!==other.p_pass_masks) return 0;
    if(p_selected!==other.p_selected) return 0;
    if(p_spans!==other.p_spans) return 0;
    if(p_learned!==other.p_learned) return 0;
    if(p_eligible!==other.p_eligible) return 0;
    if(p_votes!==other.p_votes) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.train_lane_consensus(p_addresses,
      p_lengths,
      p_latency,
      p_taps,
      p_attempts,
      p_budget,
      p_min_span,
      p_variable_latency,
      p_pass_masks,
      p_selected,
      p_spans,
      p_learned,
      p_eligible,
      p_votes,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_train_lane_consensus_cmd) hyperbus_train_lane_consensus_seq;


class hyperbus_strided_burst_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_strided_burst_cmd)
  bit p_rd; // input
  bit [32:0] p_start_byte; // input
  int signed p_pitch; // input
  int unsigned p_row_bytes; // input
  bit p_linear; // input
  int unsigned p_max_ck; // input
  int unsigned p_recovery_ticks; // input
  time p_max_cs; // input
  bit p_high_byte_first; // input
  bit p_adapt; // input
  int unsigned p_region_words; // input
  logic [7:0] p_bytes[$]; // inout
  bit p_enables[$]; // input
  bit [31:0] p_effective[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_initial_cycles[$]; // output
  int unsigned p_row_offsets[$]; // output
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_strided_burst_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_strided_burst_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_rd=src.p_rd;
    p_start_byte=src.p_start_byte;
    p_pitch=src.p_pitch;
    p_row_bytes=src.p_row_bytes;
    p_linear=src.p_linear;
    p_max_ck=src.p_max_ck;
    p_recovery_ticks=src.p_recovery_ticks;
    p_max_cs=src.p_max_cs;
    p_high_byte_first=src.p_high_byte_first;
    p_adapt=src.p_adapt;
    p_region_words=src.p_region_words;
    p_bytes=src.p_bytes;
    p_enables=src.p_enables;
    p_effective=src.p_effective;
    p_chunks=src.p_chunks;
    p_initial_cycles=src.p_initial_cycles;
    p_row_offsets=src.p_row_offsets;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_strided_burst_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_rd!==other.p_rd) return 0;
    if(p_start_byte!==other.p_start_byte) return 0;
    if(p_pitch!==other.p_pitch) return 0;
    if(p_row_bytes!==other.p_row_bytes) return 0;
    if(p_linear!==other.p_linear) return 0;
    if(p_max_ck!==other.p_max_ck) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks) return 0;
    if(p_max_cs!==other.p_max_cs) return 0;
    if(p_high_byte_first!==other.p_high_byte_first) return 0;
    if(p_adapt!==other.p_adapt) return 0;
    if(p_region_words!==other.p_region_words) return 0;
    if(p_bytes!==other.p_bytes) return 0;
    if(p_enables!==other.p_enables) return 0;
    if(p_effective!==other.p_effective) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_initial_cycles!==other.p_initial_cycles) return 0;
    if(p_row_offsets!==other.p_row_offsets) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.strided_burst(p_rd,
      p_start_byte,
      p_pitch,
      p_row_bytes,
      p_linear,
      p_max_ck,
      p_recovery_ticks,
      p_max_cs,
      p_high_byte_first,
      p_adapt,
      p_region_words,
      p_bytes,
      p_enables,
      p_effective,
      p_chunks,
      p_initial_cycles,
      p_row_offsets,
      p_completed,
      p_status);
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_strided_burst_cmd) hyperbus_strided_burst_seq;

class hyperbus_span_list_cmd extends hyperbus_service_item;
  `uvm_object_utils(hyperbus_span_list_cmd)
  bit [32:0] p_starts[$]; // input
  int unsigned p_lengths[$]; // input
  bit p_reads[$]; // input
  bit p_linear[$]; // input
  int unsigned p_max_ck; // input
  int unsigned p_recovery_ticks; // input
  time p_max_cs; // input
  bit p_high_byte_first; // input
  bit p_adapt; // input
  int unsigned p_region_words; // input
  logic [7:0] p_bytes[$]; // inout
  bit p_enables[$]; // input
  bit [31:0] p_effective[$]; // output
  int unsigned p_chunks[$]; // output
  int unsigned p_initial_cycles[$]; // output
  int unsigned p_span_offsets[$]; // output
  int unsigned p_span_completed[$]; // output
  int unsigned p_span_max_ck[$],p_span_region_words[$];
  bit p_continue_on_latency_fault,p_continue_on_read_strobe_loss;
  int unsigned p_span_status[$];
  int unsigned p_completed; // output
  int unsigned p_status; // output
  function new(string name="hyperbus_span_list_cmd");
    super.new(name);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    hyperbus_span_list_cmd src;
    if(!$cast(src,rhs) || src==null) `uvm_fatal("COPY","Unexpected service item")
    super.do_copy(rhs);
    p_starts=src.p_starts;
    p_lengths=src.p_lengths;
    p_reads=src.p_reads;
    p_linear=src.p_linear;
    p_max_ck=src.p_max_ck;
    p_recovery_ticks=src.p_recovery_ticks;
    p_max_cs=src.p_max_cs;
    p_high_byte_first=src.p_high_byte_first;
    p_adapt=src.p_adapt;
    p_region_words=src.p_region_words;
    p_span_max_ck=src.p_span_max_ck; p_span_region_words=src.p_span_region_words;
    p_bytes=src.p_bytes;
    p_enables=src.p_enables;
    p_effective=src.p_effective;
    p_chunks=src.p_chunks;
    p_initial_cycles=src.p_initial_cycles;
    p_span_offsets=src.p_span_offsets;
    p_span_completed=src.p_span_completed;
    p_continue_on_latency_fault=src.p_continue_on_latency_fault;
    p_continue_on_read_strobe_loss=src.p_continue_on_read_strobe_loss;
    p_span_status=src.p_span_status;
    p_completed=src.p_completed;
    p_status=src.p_status;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    hyperbus_span_list_cmd other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(p_starts!==other.p_starts) return 0;
    if(p_lengths!==other.p_lengths) return 0;
    if(p_reads!==other.p_reads) return 0;
    if(p_linear!==other.p_linear) return 0;
    if(p_max_ck!==other.p_max_ck) return 0;
    if(p_recovery_ticks!==other.p_recovery_ticks) return 0;
    if(p_max_cs!==other.p_max_cs) return 0;
    if(p_high_byte_first!==other.p_high_byte_first) return 0;
    if(p_adapt!==other.p_adapt) return 0;
    if(p_region_words!==other.p_region_words || p_span_max_ck!==other.p_span_max_ck ||
       p_span_region_words!==other.p_span_region_words) return 0;
    if(p_bytes!==other.p_bytes) return 0;
    if(p_enables!==other.p_enables) return 0;
    if(p_effective!==other.p_effective) return 0;
    if(p_chunks!==other.p_chunks) return 0;
    if(p_initial_cycles!==other.p_initial_cycles) return 0;
    if(p_span_offsets!==other.p_span_offsets) return 0;
    if(p_span_completed!==other.p_span_completed || p_span_status!==other.p_span_status ||
       p_continue_on_latency_fault!==other.p_continue_on_latency_fault ||
       p_continue_on_read_strobe_loss!==other.p_continue_on_read_strobe_loss) return 0;
    if(p_completed!==other.p_completed) return 0;
    if(p_status!==other.p_status) return 0;
    return super.do_compare(rhs,comparer);
  endfunction
  virtual task execute(virtual hyperbus_if bus);
    bus.span_list(p_starts,
      p_lengths,
      p_reads,
      p_linear,
      p_max_ck,
      p_recovery_ticks,
      p_max_cs,
      p_high_byte_first,
      p_adapt,
      p_region_words,
      p_bytes,
      p_enables,
      p_effective,
      p_chunks,
      p_initial_cycles,
      p_span_offsets,
      p_span_completed,
      p_completed,
      p_status,p_span_max_ck,p_span_region_words,p_continue_on_latency_fault,
      p_continue_on_read_strobe_loss);
    p_span_status=bus.span_status;
    status=p_status;
  endtask
endclass
typedef hyperbus_service_seq #(hyperbus_span_list_cmd) hyperbus_span_list_seq;
