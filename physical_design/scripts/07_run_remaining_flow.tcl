# ============================================================================
# RISC-V ASIC Physical Design - Resumable Automation Driver
# Synopsys ICC2 U-2022.12-SP3
#
# Resume point: riscv_core_dcache_top_pgnet_fixed
# Earlier setup/floorplan/PG geometry are preserved; this script does NOT
# recreate the library, floorplan, or blindly rerun the expensive compile_pg.
#
# Run from Linux:
#   cd physical_design
#   icc2_shell -f scripts/07_run_remaining_flow.tcl \
#       -output_log_file outputs/logs/remaining_flow.log
#
# IMPORTANT:
#   The last observed place_opt run stopped with OPT-041
#   "Scenario Manager creation failed" and 388108 cells remained unplaced.
#   This script detects that condition and stops before CTS/routing; it never
#   reports success just because a command returned to the shell.
# ============================================================================

set TOP       riscv_core_dcache_top
set PD_ROOT   [file normalize [file dirname [info script]]/..]
set OUT       ${PD_ROOT}/outputs
set RPT       ${OUT}/reports
set LOG       ${OUT}/logs
set NDM       ${OUT}/riscv_pd.nlib

file mkdir ${RPT}
file mkdir ${LOG}

proc logmsg {msg} {
    puts "\n================================================================"
    puts $msg
    puts "================================================================"
}

proc fail_flow {msg} {
    puts stderr "\nFLOW STOPPED: $msg"
    catch {save_lib}
    error $msg
}

proc count_unplaced {} {
    return [sizeof_collection [get_cells -hierarchical -filter "physical_status == unplaced"]]
}

proc count_placed {} {
    return [sizeof_collection [get_cells -hierarchical -filter "physical_status == placed"]]
}

# Preserve all prior checkpoints. Resume from the last known-good checkpoint
# that has VDD/VSS nets and their standard-cell PG-pin connections.
logmsg "STAGE 0: OPEN SAVED PG-NET CHECKPOINT"
if {![file exists ${NDM}]} {
    fail_flow "NDM library not found: ${NDM}"
}
open_lib ${NDM}
open_block ${TOP}_pgnet_fixed
link_block

# Reconfirm the logical and supply nets before doing any expensive operation.
if {[sizeof_collection [get_nets VDD]] == 0} {
    fail_flow "Logical VDD net is missing from ${TOP}_pgnet_fixed."
}
if {[sizeof_collection [get_nets VSS]] == 0} {
    fail_flow "Logical VSS net is missing from ${TOP}_pgnet_fixed."
}
if {[sizeof_collection [get_supply_nets VDD]] == 0} {
    fail_flow "Supply net VDD is missing."
}
if {[sizeof_collection [get_supply_nets VSS]] == 0} {
    fail_flow "Supply net VSS is missing."
}

# Connect PG pins idempotently (last run reported 388108/388108 on each net).
connect_pg_net -automatic -pg
report_scenarios > ${RPT}/stage0_scenarios.rpt
report_clocks    > ${RPT}/stage0_clocks.rpt
report_design   > ${RPT}/stage0_design.rpt

set initial_unplaced [count_unplaced]
set initial_placed   [count_placed]
puts "Initial placed cells   : ${initial_placed}"
puts "Initial unplaced cells : ${initial_unplaced}"

# Save a fresh named checkpoint, without overwriting the previous one.
save_block -as ${TOP}_auto_resume
save_lib
open_block ${TOP}_auto_resume
link_block

# STAGE 1: placement
logmsg "STAGE 1: PLACEMENT"
puts "Running place_opt..."
set place_rc [catch {place_opt} place_msg]
puts "place_opt return code: ${place_rc}"
if {$place_rc != 0} {
    puts stderr "place_opt message: ${place_msg}"
}

set placed_after   [count_placed]
set unplaced_after [count_unplaced]
puts "Placed cells after place_opt   : ${placed_after}"
puts "Unplaced cells after place_opt : ${unplaced_after}"

report_utilization > ${RPT}/stage1_placement_utilization.rpt
report_qor          > ${RPT}/stage1_placement_qor.rpt

if {$unplaced_after > 0} {
    save_block -as ${TOP}_placement_incomplete
    save_lib
    fail_flow "Placement is incomplete (${unplaced_after} cells still unplaced). Check OPT-041 / Scenario Manager setup. CTS and routing were intentionally skipped."
}
if {$placed_after == 0} {
    save_block -as ${TOP}_placement_incomplete
    save_lib
    fail_flow "No placed cells detected. CTS and routing were intentionally skipped."
}

save_block -as ${TOP}_placement
save_lib
open_block ${TOP}_placement
link_block
logmsg "STAGE 1 COMPLETE: PLACEMENT CHECKPOINT SAVED"

# STAGE 2: clock-tree synthesis
logmsg "STAGE 2: CLOCK TREE SYNTHESIS"
set cts_rc [catch {clock_opt} cts_msg]
if {$cts_rc != 0} {
    puts stderr "clock_opt message: ${cts_msg}"
    save_block -as ${TOP}_cts_incomplete
    save_lib
    fail_flow "clock_opt failed; routing was skipped."
}
report_qor > ${RPT}/stage2_cts_qor.rpt
save_block -as ${TOP}_cts
save_lib
open_block ${TOP}_cts
link_block
logmsg "STAGE 2 COMPLETE: CTS CHECKPOINT SAVED"

# STAGE 3: signal routing
logmsg "STAGE 3: ROUTING"
set route_rc [catch {route_auto} route_msg]
if {$route_rc != 0} {
    puts stderr "route_auto message: ${route_msg}"
    save_block -as ${TOP}_routing_incomplete
    save_lib
    fail_flow "route_auto failed; signoff was skipped."
}
report_qor > ${RPT}/stage3_routing_qor.rpt
save_block -as ${TOP}_routed
save_lib
open_block ${TOP}_routed
link_block
logmsg "STAGE 3 COMPLETE: ROUTED CHECKPOINT SAVED"

# STAGE 4: post-route checks. These are reports/checks only; no destructive
# PG rebuild is attempted automatically.
logmsg "STAGE 4: POST-ROUTE CHECKS"
set pg_conn_rc [catch {check_pg_connectivity} pg_conn_msg]
if {$pg_conn_rc != 0} {
    puts stderr "check_pg_connectivity message: ${pg_conn_msg}"
} else {
    redirect -file ${RPT}/stage4_pg_connectivity.rpt {check_pg_connectivity}
}
set pg_drc_rc [catch {check_pg_drc} pg_drc_msg]
if {$pg_drc_rc != 0} {
    puts stderr "check_pg_drc message: ${pg_drc_msg}"
} else {
    redirect -file ${RPT}/stage4_pg_drc.rpt {check_pg_drc}
}
report_timing     > ${RPT}/stage4_timing.rpt
report_utilization > ${RPT}/stage4_utilization.rpt
report_qor         > ${RPT}/stage4_qor.rpt

save_block -as ${TOP}_postroute_checked
save_lib

logmsg "AUTOMATION DRIVER FINISHED"
puts "Final block: ${TOP}_postroute_checked"
puts "Reports: ${RPT}"
puts "NOTE: Review timing, hold, max-cap, PG-connectivity and PG-DRC reports."
exit
