# ============================================================
# RISC-V ASIC Physical Design
# Stage 2 : Power Planning
# ICC2 U-2022.12-SP3
# ============================================================

set TOP riscv_core_dcache_top
set PD_ROOT [file normalize [file dirname [info script]]/..]
set OUTPUT_DIR ${PD_ROOT}/outputs
set REPORT_DIR ${OUTPUT_DIR}/reports
set LOG_DIR ${OUTPUT_DIR}/logs
set WORK_LIB ${OUTPUT_DIR}/riscv_pd.nlib

file mkdir ${REPORT_DIR}
file mkdir ${LOG_DIR}

puts ""
puts "============================================================"
puts " RISC-V ICC2 STAGE 2 : POWER PLANNING"
puts "============================================================"
puts "TOP       : ${TOP}"
puts "WORK LIB  : ${WORK_LIB}"
puts "============================================================"

# ------------------------------------------------------------
# Open floorplan V3 checkpoint
# ------------------------------------------------------------

open_lib ${WORK_LIB}
open_block ${TOP}_floorplan_v3

current_block

puts ""
puts "Opened checkpoint:"
puts "  ${TOP}_floorplan_v3"
puts ""

# ------------------------------------------------------------
# Existing supply nets
# ------------------------------------------------------------

puts "Checking supply nets..."

set VDD_NET [get_supply_nets VDD]
set VSS_NET [get_supply_nets VSS]

puts "VDD supply net : ${VDD_NET}"
puts "VSS supply net : ${VSS_NET}"

# ------------------------------------------------------------
# Report baseline
# ------------------------------------------------------------

report_supply_nets \
    > ${REPORT_DIR}/powerplan_supply_nets_before.rpt

report_design \
    > ${REPORT_DIR}/powerplan_design_before.rpt

# ------------------------------------------------------------
# PG RING PATTERN
#
# M9 = horizontal
# M8 = vertical
#
# Initial engineering widths are intentionally wider than
# technology minimum widths.
# ------------------------------------------------------------

puts ""
puts "Creating PG ring pattern..."

create_pg_ring_pattern RING_PATTERN \
    -nets {VDD VSS} \
    -horizontal_layer M9 \
    -vertical_layer M8 \
    -horizontal_width 0.40 \
    -vertical_width 0.40 \
    -horizontal_spacing 0.40 \
    -vertical_spacing 0.40

# ------------------------------------------------------------
# PG RING STRATEGY
# ------------------------------------------------------------

puts "Creating PG ring strategy..."

set_pg_strategy RING_STRATEGY \
    -core \
    -pattern {{name: RING_PATTERN} {nets: {VDD VSS}}}

# ------------------------------------------------------------
# PG MESH PATTERN
#
# M8 = vertical straps
# M9 = horizontal straps
#
# Initial pitch chosen from technology pitch multiples.
# ------------------------------------------------------------

puts ""
puts "Creating PG mesh pattern..."

create_pg_mesh_pattern MESH_PATTERN \
    -layers {
        {vertical_layer: M8}
        {horizontal_layer: M9}
    } \
    -width {
        {vertical_width: 0.40}
        {horizontal_width: 0.40}
    } \
    -pitch {
        {vertical_pitch 19.456}
        {horizontal_pitch 19.456}
    } \
    -offset {
        {vertical_offset 0.608}
        {horizontal_offset 1.216}
    }

# ------------------------------------------------------------
# PG MESH STRATEGY
# ------------------------------------------------------------

puts "Creating PG mesh strategy..."

set_pg_strategy MESH_STRATEGY \
    -core \
    -pattern {{name: MESH_PATTERN} {nets: {VDD VSS}}}

# ------------------------------------------------------------
# STANDARD-CELL POWER RAIL PATTERN
#
# Standard-cell VDD/VSS pins were verified on M1/CO.
# ------------------------------------------------------------

puts ""
puts "Creating standard-cell PG rail pattern..."

create_pg_std_cell_conn_pattern STD_CELL_RAIL_PATTERN \
    -layers M1

set_pg_strategy STD_CELL_RAIL_STRATEGY \
    -core \
    -pattern {{name: STD_CELL_RAIL_PATTERN} {nets: {VDD VSS}}}

# ------------------------------------------------------------
# COMPILE PG
# ------------------------------------------------------------

puts ""
puts "============================================================"
puts " COMPILING POWER GRID"
puts "============================================================"

compile_pg \
    -strategies {
        RING_STRATEGY
        MESH_STRATEGY
        STD_CELL_RAIL_STRATEGY
    }

# ------------------------------------------------------------
# PG CONNECTIVITY
# ------------------------------------------------------------

puts ""
puts "Checking PG connectivity..."

check_pg_connectivity \
    > ${REPORT_DIR}/powerplan_pg_connectivity.rpt

# ------------------------------------------------------------
# PG DRC
# ------------------------------------------------------------

puts "Checking PG DRC..."

check_pg_drc \
    > ${REPORT_DIR}/powerplan_pg_drc.rpt

# ------------------------------------------------------------
# Reports
# ------------------------------------------------------------

report_design \
    > ${REPORT_DIR}/powerplan_design.rpt

report_utilization \
    > ${REPORT_DIR}/powerplan_utilization.rpt

report_supply_nets \
    > ${REPORT_DIR}/powerplan_supply_nets.rpt

# ------------------------------------------------------------
# Save checkpoint
# ------------------------------------------------------------

puts ""
puts "Saving power-plan checkpoint..."

save_block -as ${TOP}_powerplan
save_lib

puts ""
puts "============================================================"
puts " POWER PLANNING COMPLETED"
puts "============================================================"
puts "Checkpoint:"
puts "  ${TOP}_powerplan"
puts ""
puts "Reports:"
puts "  ${REPORT_DIR}/powerplan_pg_connectivity.rpt"
puts "  ${REPORT_DIR}/powerplan_pg_drc.rpt"
puts "  ${REPORT_DIR}/powerplan_design.rpt"
puts "  ${REPORT_DIR}/powerplan_utilization.rpt"
puts "  ${REPORT_DIR}/powerplan_supply_nets.rpt"
puts "============================================================"
puts ""

exit
