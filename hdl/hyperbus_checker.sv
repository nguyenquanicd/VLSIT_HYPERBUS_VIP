interface hyperbus_checker(
  input logic clk,
  input logic rst_n,
  input logic cs_n,
  input logic ck,
  input logic [7:0] dq_out,
  input logic dq_oe,
  input logic rwds_out,
  input logic rwds_oe,
  input logic [7:0] dq_in,
  input logic rwds_in
);
  timeunit 1ns; timeprecision 1ps;
  a_hyperbus_001: assert property (@(posedge clk) disable iff (rst_n!==1'b1)
    !cs_n && dq_oe |-> !$isunknown(dq_out)) else $error(hyperbus_chk_pkg::CHECK_ID);
  c_hyperbus_activity: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
    !cs_n && $changed(ck));
  c_hyperbus_fault_condition: cover property (@(posedge clk) disable iff (rst_n!==1'b1)
     (!cs_n && dq_oe));

  // Opt in before releasing reset. These checks assume connected pins.
  bit strict_pins=0;
  a_hyperbus_select: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1) |-> (!$isunknown(cs_n))) else $error("HYPERBUS_PIN_SELECT");
  c_hyperbus_select_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (1));
  a_hyperbus_controls: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n) |-> (!$isunknown({ck,dq_oe,rwds_oe}))) else $error("HYPERBUS_PIN_CONTROLS");
  c_hyperbus_controls_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n));
  a_hyperbus_strobe: assert property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n && rwds_oe) |-> (!$isunknown(rwds_out))) else $error("HYPERBUS_PIN_STROBE");
  c_hyperbus_strobe_trigger: cover property (@(posedge clk) disable iff (rst_n!==1'b1 || !strict_pins)
    (!cs_n && rwds_oe));
endinterface
