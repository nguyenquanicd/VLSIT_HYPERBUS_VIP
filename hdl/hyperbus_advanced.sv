// SPDX-License-Identifier: Apache-2.0

module hyperbus_channel #(parameter realtime DQ_NS=0.2,RWDS_NS=0.1,CK_NS=0.1,
                           parameter real R_OHM=30.0,C_PF=2.0,
                           parameter realtime DQ_OFFSET_NS[8]='{default:0.0})(
    input wire [7:0] dq,input wire rwds,ck,
    output wire [7:0] delayed_dq,output wire delayed_rwds,delayed_ck);
  timeunit 1ns; timeprecision 1ps;
  localparam realtime RC50=0.000693147*R_OHM*C_PF;
  for(genvar k=0;k<8;k++) begin : dq_path
    localparam realtime PATH_NS=DQ_NS+DQ_OFFSET_NS[k]+RC50;
    initial if(PATH_NS<0) $fatal(1,"Negative DQ path delay");
    assign #(PATH_NS) delayed_dq[k]=dq[k];
  end
  assign #(RWDS_NS+RC50) delayed_rwds=rwds;
  assign #(CK_NS+RC50) delayed_ck=ck;
endmodule
