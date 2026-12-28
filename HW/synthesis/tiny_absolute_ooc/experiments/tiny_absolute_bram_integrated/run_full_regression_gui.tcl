set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir setup_integrated_gui.tcl]
set result_dir [file join $script_dir logs]
set capture_dir [file join $script_dir actual_pooled]
file mkdir $result_dir $capture_dir

proc tiny_bram_run_fixture {dataset event_count sample_count capture_name} {
    global script_dir result_dir capture_dir
    set capture ""
    if {$capture_name ne ""} {set capture [file join $capture_dir $capture_name]}
    tiny_bram_configure_fixture $dataset $event_count $sample_count $capture
    launch_simulation -mode behavioral
    run all
    close_sim

    set project_name [get_property NAME [current_project]]
    set project_dir [get_property DIRECTORY [current_project]]
    set sim_log [file join $project_dir "${project_name}.sim" sim_1 behav xsim simulate.log]
    if {![file exists $sim_log]} {error "No XSim log for $dataset: $sim_log"}
    set fd [open $sim_log r]
    set contents [read $fd]
    close $fd
    set saved_log [file join $result_dir "${dataset}.simulate.log"]
    file copy -force $sim_log $saved_log
    if {![regexp "BRAM_INTEGRATION dataset=$dataset .*errors=0" $contents] ||
        ![regexp {\$finish called at time} $contents]} {
        error "Fixture $dataset did not report zero errors and normal completion; preserved $saved_log"
    }
    puts "FIXTURE_PASS dataset=$dataset events=$event_count samples=$sample_count log=$saved_log"
}

# Required order: randomized first; only a clean finish advances to each SHD sample.
tiny_bram_run_fixture random 4671 20 ""
tiny_bram_run_fixture sample_0 11273 1 sample_0_bram_rtl.mem
tiny_bram_run_fixture sample_1 9386 1 sample_1_bram_rtl.mem
tiny_bram_run_fixture sample_2 10424 1 sample_2_bram_rtl.mem

puts {Randomized and three SHD integration fixtures completed normally.}
exit
