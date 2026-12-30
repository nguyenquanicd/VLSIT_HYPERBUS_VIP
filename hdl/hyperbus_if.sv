// SPDX-License-Identifier: Apache-2.0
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
  modport peer(input cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, output dq_in, rwds_in);
  task automatic tick(); @(negedge clk); endtask
  task automatic sample_edge(); @(posedge clk); endtask

  task automatic idle();
    cs_n='0; ck='0; dq_out='0; dq_oe='0; rwds_out='0; rwds_oe='0; cs_n=1;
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
    input rst_n, cs_n, ck, dq_out, dq_oe, rwds_out, rwds_oe, dq_in, rwds_in;
  endclocking
  hyperbus_checker u_checker (.*);
  `include "hyperbus_block.svh"
endinterface
