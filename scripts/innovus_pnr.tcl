#============================================================
# Cadence Innovus Script: QRS CORDIC Detector (GPDK 90nm)
# Flow: Netlist -> Floorplan -> Power -> Place -> CTS -> Route -> GDSII
#============================================================

# --- 1. Setup Environment ---
setMultiCpuUsage -localCpu 8
setDesignMode -process 90
setLibraryUnit -cap 1pf -time 1ns

# --- 2. Read Libraries and Design ---
# NOTE: Update these paths to match your actual file locations!
read_mmmc mmmc.tcl
read_physical -lef { \
    /path/to/gpdk090/tech.lef \
    /path/to/gpdk090/cells.lef \
}
read_netlist qrs_cordic_detector_synth.v
read_sdc qrs_cordic_detector.sdc
init_design

# --- 3. Global Net Connections ---
globalNetConnect VDD -type pgpin -pin VDD -all -override
globalNetConnect VSS -type pgpin -pin VSS -all -override
globalNetConnect VDD -type tiehi
globalNetConnect VSS -type tielo

# --- 4. Floorplanning ---
# Your original command with proper aspect ratio and utilization
floorPlan -site gpdk090site -r 1.0 0.7 8 8 8 8
checkFPlan

# --- 5. Power Planning (PDN) ---
# 5a. Create Power Rings
addRing -nets {VDD VSS} -type core_rings -follow core \
    -layer {top M8 bottom M8 left M7 right M7} \
    -width 1.5 -spacing 1.5 -offset 2.0

# 5b. Create Power Stripes (Mesh)
addStripe -nets {VDD VSS} -layer M5 -direction vertical \
    -width 1.0 -spacing 1.5 -set_to_set_distance 30 -start_from left
addStripe -nets {VDD VSS} -layer M6 -direction horizontal \
    -width 1.0 -spacing 1.5 -set_to_set_distance 30 -start_from bottom

# 5c. Route standard cell rails to the grid
sroute -connect { blockPin corePin floatingStripe } \
    -layerChangeRange { M1 M8 } \
    -blockPinTarget { nearestTarget } \
    -corePinTarget { firstAfterRowEnd } \
    -allowJogging 1 -crossoverViaLayerRange { M1 M8 } \
    -nets { VDD VSS } -allowLayerChange 1 -targetViaLayerRange { M1 M8 }

# --- 6. Endcaps and Pin Placement ---
# NOTE: Replace 'FILL1' with your library's actual endcap/boundary cell name
addEndCap -prefix ENDCAP -preCap FILL1 -postCap FILL1

# Place pins along the edges (Adjust pin names based on your Verilog module)
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise \
    -side Top -layer M4 -spreadType center -spacing 10.0 \
    -pin { clk reset_n }
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise \
    -side Bottom -layer M4 -spreadType center -spacing 10.0 \
    -pin { ecg_sample[15:0] sample_valid }

legalizePin
checkPinAssignment

# --- 7. Placement ---
place_opt_design
checkDesign -place
saveDesign place.enc

# Pre-CTS Optimization
optDesign -preCTS
timeDesign -preCTS -outDir timingReports_preCTS
saveDesign placeopt.enc

# --- 8. Clock Tree Synthesis (CTS) ---
# 8a. Create Non-Default Rules (NDR) for clock nets (2x width, 2x spacing)
add_ndr -name 2w2s -spacing {M5 0.2 M6 0.2} -width {M5 0.2 M6 0.2}
create_route_type -name clk_route -non_default_rule 2w2s \
    -top_preferred_layer M6 -bottom_preferred_layer M5
set_ccopt_property route_type clk_route -net_type trunk
set_ccopt_property route_type clk_route -net_type leaf

# 8b. Configure CTS Buffers/Inverters (Update with your library names)
set_ccopt_property buffer_cells {CLKBUFX8 CLKBUFX12}
set_ccopt_property inverter_cells {CLKINVX8 CLKINVX12}

# 8c. Build and Optimize Clock Tree
create_ccopt_clock_tree_spec
ccopt_design -cts
optDesign -postCTS
timeDesign -postCTS -outDir timingReports_postCTS
report_ccopt_skew_groups
saveDesign cts.enc

# --- 9. Routing ---
routeDesign -globalDetail
optDesign -postRoute
timeDesign -postRoute -outDir timingReports_postRoute
checkDesign -all
saveDesign route.enc

# --- 10. Physical Verification & Sign-Off ---
verify_drc
verify_connectivity

# --- 11. Export Final Outputs ---
# Export GDSII for fabrication
streamOut qrs_cordic_detector.gds \
    -mapFile streamOut.map \
    -libName DesignLib \
    -units 1000 \
    -mode ALL

# Export final timing and netlist
write_sdf qrs_cordic_detector.sdf
saveNetlist qrs_cordic_detector_final.v
saveDesign final.enc

# Generate Reports
report_area > final_area.rpt
report_power > final_power.rpt
report_timing > final_timing.rpt

puts "=========================================="
puts "Flow Complete! GDSII generated."
puts "=========================================="