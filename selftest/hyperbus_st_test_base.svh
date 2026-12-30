class hyperbus_st_test_base;
  static function void check_defaults();
    hyperbus_item item=new();
    if (!hyperbus_counterpart::matches(item)) $fatal(1,"Default request changed");
  endfunction
endclass
