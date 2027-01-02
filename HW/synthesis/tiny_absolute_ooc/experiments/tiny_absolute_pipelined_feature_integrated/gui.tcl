set here [file dirname [file normalize [info script]]]
set root [file normalize [file join $here ../../../../..]]
set mode $env(C5_MODE)
set run $env(C5_RUN)
if {[catch {
    create_project c5 [file join $run p] -part xczu7ev-ffvc1156-2-e
    foreach listfile {graph full} {
        if {$mode eq "graph" && $listfile eq "full"} {break}
        set fd [open [file join $here $listfile.list]]
        while {[gets $fd src] >= 0} {add_files -fileset sources_1 -norecurse [file join $root $src]}
        close $fd
    }
    add_files -fileset sim_1 -norecurse [file join $here tb_$mode.sv]
    set fs [get_filesets sim_1]
    set_property top tb_$mode $fs
    set_property xsim.elaborate.mt_level off $fs
    set_property xsim.simulate.log_all_signals false $fs
    set_property xsim.simulate.custom_tcl [file join $here no_wave.tcl] $fs
    set_property xsim.simulate.runtime all $fs
    if {$mode ne "graph"} {
        set weights {}
        foreach i {1 2 3 4} {lappend weights "W$i=$root/HW/mem_tiny/conv_${i}_weights.mem"}
        set_property generic $weights $fs
    }
    set opts {}
    foreach k {BASE REFS POOL N S OUT} {lappend opts -testplusarg "$k=$env(C5_$k)"}
    set_property -name xsim.simulate.xsim.more_options -value [join $opts " "] -objects $fs
    update_compile_order -fileset sources_1
    update_compile_order -fileset sim_1
    launch_simulation -mode behavioral
    run all
    set log [file join $run p c5.sim sim_1 behav xsim simulate.log]
    file copy $log [file join $run kernel.log]
    close_sim
} msg]} {puts stderr "C5_FAILURE $msg"; exit 1}
exit
