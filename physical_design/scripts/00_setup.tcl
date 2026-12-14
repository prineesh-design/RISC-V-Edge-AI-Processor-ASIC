# ============================================================================
# RISC-V ASIC PHYSICAL DESIGN
# Stage 0 - ICC2 Library / Design Setup
# ============================================================================

set TOP riscv_core_dcache_top

set PD_ROOT    [file normalize [file dirname [info script]]/..]
set INPUT_DIR  ${PD_ROOT}/inputs
set RISCV_DIR  ${INPUT_DIR}/riscv
set OUTPUT_DIR ${PD_ROOT}/outputs
set REPORT_DIR ${OUTPUT_DIR}/reports

set TECH_NDM ${INPUT_DIR}/saed32_1p9m_tech.ndm
set HVT_NDM  ${INPUT_DIR}/saed32_hvt.ndm
set RVT_NDM  ${INPUT_DIR}/saed32_rvt.ndm
set LVT_NDM  ${INPUT_DIR}/saed32_lvt.ndm
set SRAM_NDM ${INPUT_DIR}/saed32_sram_lp.ndm

set NETLIST ${RISCV_DIR}/riscv_core_dcache_top_syn.v
set SDC     ${RISCV_DIR}/riscv_core_dcache_top_syn.sdc

set WORK_LIB ${OUTPUT_DIR}/riscv_pd.nlib

file mkdir ${OUTPUT_DIR}
file mkdir ${REPORT_DIR}

puts ""
puts "============================================================"
puts " RISC-V ICC2 STAGE 0 - SETUP"
puts "============================================================"

# Check inputs
foreach f [list \
    ${TECH_NDM} \
    ${HVT_NDM} \
    ${RVT_NDM} \
    ${LVT_NDM} \
    ${SRAM_NDM} \
    ${NETLIST} \
    ${SDC} \
] {
    if {![file exists $f]} {
        puts "ERROR: Missing input: $f"
        exit 1
    }
    puts "FOUND: $f"
}

# Remove previous working library only when intentionally restarting setup
if {[file exists ${WORK_LIB}]} {
    puts "Removing previous working library..."
    sh rm -rf ${WORK_LIB}
}

# IMPORTANT:
# This syntax is taken from the already-working preflight flow.
create_lib ${WORK_LIB} \
    -ref_libs [list \
        ${TECH_NDM} \
        ${HVT_NDM} \
        ${RVT_NDM} \
        ${LVT_NDM} \
        ${SRAM_NDM} \
    ]

puts ""
puts "Reading synthesized netlist..."
read_verilog ${NETLIST}

current_design ${TOP}

puts "Linking design..."
link_block

puts ""
puts "Reading SDC..."
source ${SDC}

puts ""
puts "Clock summary:"
report_clocks

puts ""
puts "Saving setup checkpoint..."

save_block -as ${TOP}_setup

puts ""
puts "============================================================"
puts " STAGE 0 SETUP COMPLETED"
puts "============================================================"

save_lib
