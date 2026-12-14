# 09_master_remaining_flow.tcl
# ICC2 U-2022.12-SP3
# Resume from existing NDM checkpoint. Does NOT recreate/delete the library.
# Run from physical_design directory:
#   # Source your Synopsys ICC2 environment setup before launching
#   icc2_shell -f scripts/09_master_remaining_flow.tcl
#
# IMPORTANT:
# - No stage after placement runs unless the prior stage returns successfully.
# - This script intentionally does not invent operating conditions or layer maps.
# - Review the log and generated reports before claiming signoff.

set TOP "riscv_core_dcache_top"
set LIB_PATH "outputs/riscv_pd.nlib"
set START_BLOCK "${TOP}_pgnet_fixed"
set OUT_DIR "outputs"
set RPT_DIR "${OUT_DIR}/reports"
set LOG_DIR "${OUT_DIR}/logs"
set GDS_DIR "${OUT_DIR}/gds"
set SDC "inputs/riscv/riscv_core_dcache_top_syn.sdc"
set TLU "inputs/saed32nm_1p9m_nominal.tluplus"

file mkdir $RPT_DIR
file mkdir $LOG_DIR
file mkdir $GDS_DIR

set MASTER_LOG "${LOG_DIR}/09_master_remaining_flow.log"
if {[file exists $MASTER_LOG]} {
    set stamp [clock format [clock seconds] -format "%Y%m%d_%H%M%S"]
    set MASTER_LOG "${LOG_DIR}/09_master_remaining_flow_${stamp}.log"
}
redirect -file $MASTER_LOG { echo "MASTER FLOW START" }
redirect -append -file $MASTER_LOG { echo "TOP=$TOP LIB=$LIB_PATH START_BLOCK=$START_BLOCK" }

proc logmsg {msg} {
    puts $msg
    redirect -append -file $::MASTER_LOG { puts $msg }
}
proc report_to {filename command_script} {
    if {[catch {redirect -file $filename $command_script} err]} {
        logmsg "WARNING: report failed: $filename : $err"
    } else {
        logmsg "Report written: $filename"
    }
}
proc save_block_safe {name} {
    if {[catch {save_block -as $name} err]} {
        logmsg "WARNING: save_block $name failed: $err"
        return 0
    }
    logmsg "Saved block: $name"
    return 1
}

logmsg "Checking required paths..."
foreach p [list $LIB_PATH $SDC $TLU] {
    if {![file exists $p]} {
        logmsg "FATAL: required path missing: $p"
        error "Missing required path: $p"
    }
}
if {![file isdirectory $LIB_PATH]} {
    error "NDM library path is not a directory: $LIB_PATH"
}
logmsg "Required paths exist."

logmsg "Opening existing library and checkpoint..."
if {[catch {open_lib $LIB_PATH} err]} {
    logmsg "FATAL: open_lib failed: $err"
    error $err
}
if {[catch {open_block $START_BLOCK} err]} {
    logmsg "FATAL: open_block $START_BLOCK failed: $err"
    error $err
}
if {[catch {link_block} err]} {
    logmsg "FATAL: link_block failed: $err"
    error $err
}
logmsg "Opened and linked $START_BLOCK"

report_to "${RPT_DIR}/09_master_scenarios.rpt" {report_scenarios}
report_to "${RPT_DIR}/09_master_clocks.rpt" {report_clocks}
report_to "${RPT_DIR}/09_master_qor_before_place.rpt" {report_qor}
report_to "${RPT_DIR}/09_master_parasitics.rpt" {report_parasitic_parameters}

logmsg "Reading TLU+ model..."
if {[catch {
    read_parasitic_tech -tlup $TLU -name SAED32_NOMINAL -sanity_check basic
} err]} {
    logmsg "FATAL: read_parasitic_tech failed: $err"
    error $err
}
if {[catch {
    set_parasitic_parameters -corners {default} \
        -early_spec SAED32_NOMINAL -late_spec SAED32_NOMINAL \
        -early_temperature -40 -late_temperature -40
} err]} {
    logmsg "FATAL: set_parasitic_parameters failed: $err"
    error $err
}
report_to "${RPT_DIR}/09_master_parasitics_after_setup.rpt" {report_parasitic_parameters}

set parasitic_report "${RPT_DIR}/09_master_parasitics_after_setup.rpt"
set pf [open $parasitic_report r]
set parasitic_text [read $pf]
close $pf
if {[regexp -line {^[ \t]*mapping[ \t]*=[ \t]*$} $parasitic_text]} {
    logmsg "STOP: parasitic mapping is blank in report. Placement not attempted."
    logmsg "Existing library preserved; see parasitic report and master log."
    save_block_safe "${TOP}_preplace_diagnostics"
    error "Parasitic layer mapping unresolved; refusing to run place_opt."
}

report_to "${RPT_DIR}/09_master_constraints.rpt" {
    report_clocks
    report_scenarios
    report_qor
}
logmsg "Starting placement..."
if {[catch {place_opt} err]} {
    logmsg "FAIL: place_opt returned error: $err"
    save_block_safe "${TOP}_place_failed"
    error "Placement failed; CTS and routing intentionally skipped. See $MASTER_LOG"
}
save_block_safe "${TOP}_placed_master"

set unplaced_count -1
if {![catch {set unplaced_count [sizeof_collection [get_cells -hierarchical -filter "is_placed == false"]]} err]} {
    logmsg "Unplaced cell count after place_opt: $unplaced_count"
} else {
    logmsg "WARNING: Could not query unplaced cells: $err"
}
if {$unplaced_count > 0} {
    logmsg "STOP: unplaced cells remain; CTS/routing skipped."
    save_block_safe "${TOP}_placement_incomplete_master"
    error "Placement incomplete; CTS/routing intentionally skipped."
}

report_to "${RPT_DIR}/09_master_qor_after_place.rpt" {report_qor}
report_to "${RPT_DIR}/09_master_timing_after_place.rpt" {report_timing}

logmsg "Starting clock-tree synthesis / optimization..."
if {[catch {clock_opt} err]} {
    logmsg "FAIL: clock_opt returned error: $err"
    save_block_safe "${TOP}_cts_failed_master"
    error "CTS failed; routing skipped. See $MASTER_LOG"
}
save_block_safe "${TOP}_cts_master"

report_to "${RPT_DIR}/09_master_qor_after_cts.rpt" {report_qor}
report_to "${RPT_DIR}/09_master_timing_after_cts.rpt" {report_timing}

logmsg "Starting routing..."
if {[catch {route_auto} err]} {
    logmsg "FAIL: route_auto returned error: $err"
    save_block_safe "${TOP}_route_failed_master"
    error "Routing failed; no signoff claim. See $MASTER_LOG"
}
save_block_safe "${TOP}_routed_master"

report_to "${RPT_DIR}/09_master_qor_after_route.rpt" {report_qor}
report_to "${RPT_DIR}/09_master_timing_after_route.rpt" {report_timing}
report_to "${RPT_DIR}/09_master_route_drc.rpt" {report_drc}
report_to "${RPT_DIR}/09_master_pg_connectivity.rpt" {check_pg_connectivity}
report_to "${RPT_DIR}/09_master_pg_drc.rpt" {check_pg_drc}

logmsg "ROUTING STAGE COMPLETED. GDSII stream-out is intentionally not guessed; use the verified project stream-out map/deck."
logmsg "MASTER FLOW END"
