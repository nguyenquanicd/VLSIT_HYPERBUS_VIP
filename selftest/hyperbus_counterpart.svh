// Expected constructor values only. No DUT behavior.
class hyperbus_counterpart;
  static function bit matches(input hyperbus_item item);
    return {item.ca, item.data, item.mask, item.latency} === 72'd31494;
  endfunction
endclass
