if {[llength $argv] != 1} {
    error "usage: synth_pipelined_pool_checkpoint.tcl <run-directory>"
}
set out_dir [file normalize [lindex $argv 0]]
set exp_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $exp_dir .. .. .. .. ..]]
set part xczu7ev-ffvc1156-2-e
set top tiny_mean_pool_pipelined
set channels 64
set max_events 16384
set count_width 15
set sum_width 22
set channel_width 6
set rtl_pool [file join $exp_dir tiny_mean_pool_pipelined.sv]
set rtl_divider [file join $exp_dir tiny_bounded_divider_pipelined.sv]
set xdc [file join $root HW synthesis tiny_absolute_ooc clock_10ns.xdc]
foreach path [list $rtl_pool $rtl_divider $xdc] {
    if {![file exists $path]} {error "missing synthesis input: $path"}
}
file mkdir $out_dir
cd $out_dir
set_param general.maxThreads 1
puts "TOOL_VERSION=[version -short]"
puts "TOP=$top"
puts "PART=$part"
puts "THREADS=1"
puts "CLOCK_XDC=$xdc"
puts "PARAMETERS CHANNELS=$channels MAX_EVENTS=$max_events COUNT_WIDTH=$count_width SUM_WIDTH=$sum_width CHANNEL_WIDTH=$channel_width"
puts "SOURCE_ALLOWLIST=$rtl_divider $rtl_pool"

create_project -in_memory -part $part
read_verilog -sv $rtl_divider
read_verilog -sv $rtl_pool
read_xdc $xdc
set synth_args [list synth_design -top $top -part $part -mode out_of_context -flatten_hierarchy rebuilt]
foreach {name value} [list CHANNELS $channels MAX_EVENTS $max_events COUNT_WIDTH $count_width SUM_WIDTH $sum_width CHANNEL_WIDTH $channel_width] {
    lappend synth_args -generic "$name=$value"
}
puts "SYNTHESIS_COMMAND=$synth_args"
set start_ms [clock milliseconds]
if {[catch {{*}$synth_args} message options]} {
    puts stderr "SYNTHESIS_FAILED: $message"
    puts stderr $options
    exit 1
}
puts "SYNTH_DESIGN_ELAPSED_SECONDS=[expr {([clock milliseconds]-$start_ms)/1000.0}]"

# Persist the synthesized design before doing any reporting work.
set dcp [file join $out_dir tiny_mean_pool_pipelined_synth.dcp]
write_checkpoint -force $dcp
puts "CHECKPOINT=$dcp"
puts "CHECKPOINT_BYTES=[file size $dcp]"
puts "SYNTHESIS_COMPLETE top=$top part=$part"
exit 0
