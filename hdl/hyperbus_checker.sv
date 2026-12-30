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
 endinterface
