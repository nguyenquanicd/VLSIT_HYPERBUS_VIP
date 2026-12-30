// SPDX-License-Identifier: Apache-2.0

module hyperbus_channel #(parameter realtime DQ_NS=0.2,RWDS_NS=0.1,CK_NS=0.1,
                           parameter real R_OHM=30.0,C_PF=2.0)(
    input wire [7:0] dq,input wire rwds,ck,
    output wire [7:0] delayed_dq,output wire delayed_rwds,delayed_ck);
  timeunit 1ns; timeprecision 1ps;
  localparam realtime RC50=0.000693147*R_OHM*C_PF;
  assign #(DQ_NS+RC50) delayed_dq=dq;
  assign #(RWDS_NS+RC50) delayed_rwds=rwds;
  assign #(CK_NS+RC50) delayed_ck=ck;
endmodule
