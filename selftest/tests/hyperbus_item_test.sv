module hyperbus_item_test;
  timeunit 1ns; timeprecision 1ps;
  import hyperbus_vip_pkg::*;
  initial begin
    hyperbus_item item;
    item=new();
    if ({item.ca, item.data, item.mask, item.latency} !== 72'd31494)
      $fatal(1,"Default request changed");
  end
endmodule
