set TOP riscv_core_dcache_top
set PD_ROOT [file normalize [file dirname [info script]]/..]
set OUT ${PD_ROOT}/outputs
set RPT ${OUT}/reports
file mkdir ${RPT}

open_lib ${OUT}/riscv_pd.nlib
open_block ${TOP}_auto_resume
link_block

redirect -file ${RPT}/diag_scenarios.rpt {
    report_scenarios
}
redirect -file ${RPT}/diag_clocks.rpt {
    report_clocks
}
redirect -file ${RPT}/diag_qor.rpt {
    report_qor
}
redirect -file ${RPT}/diag_timing.rpt {
    report_timing
}
redirect -file ${RPT}/diag_rc_commands.rpt {
    help set_parasitic_parameters
    help set_tlu_plus_files
    help set_max_transition
}

puts "Diagnostic reports written to ${RPT}"
exit
