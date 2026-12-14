set TOP riscv_core_dcache_top

set PD_ROOT [file normalize [file dirname [info script]]/..]
set OUTPUT_DIR ${PD_ROOT}/outputs
set REPORT_DIR ${OUTPUT_DIR}/reports
set WORK_LIB ${OUTPUT_DIR}/riscv_pd.nlib

file mkdir ${REPORT_DIR}

open_lib ${WORK_LIB}
open_block ${TOP}_setup

initialize_floorplan \
    -core_utilization 0.60 \
    -shape R \
    -side_ratio 1.0 \
    -core_offset {50 50 50 50}

report_design > ${REPORT_DIR}/floorplan_v3_design.rpt
report_utilization > ${REPORT_DIR}/floorplan_v3_utilization.rpt
report_ports > ${REPORT_DIR}/floorplan_v3_ports.rpt

save_block -as ${TOP}_floorplan_v3
save_lib

puts ""
puts "=============================================="
puts " FLOORPLAN V3 COMPLETED"
puts " Core utilization : 60%"
puts " Core offset      : 50 um"
puts " Checkpoint       : ${TOP}_floorplan_v3"
puts "=============================================="
puts ""
