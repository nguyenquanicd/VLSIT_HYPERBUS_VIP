class hyperbus_seq extends uvm_sequence #(hyperbus_item);
  `uvm_object_utils(hyperbus_seq)
  hyperbus_item transaction;
  function new(string name="hyperbus_seq"); super.new(name); endfunction
  task body();
    if(transaction==null) transaction=hyperbus_item::type_id::create("transaction");
    start_item(transaction); finish_item(transaction);
  endtask
endclass
