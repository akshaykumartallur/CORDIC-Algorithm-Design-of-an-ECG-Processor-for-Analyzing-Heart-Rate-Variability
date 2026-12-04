#============================================================
# Cadence Genus TCL for QRS CORDIC Detector
#============================================================

# Read RTL
read_hdl /home/vlsi24/qrs_cordic_detector.v

# Read standard cell library
read_libs /home/install/FOUNDRY/digital/90nm/dig/lib/slow.lib

# Elaborate top module
elaborate qrs_cordic_detector

# Read constraints
read_sdc /home/vlsi24/qrs_cordic_detector.sdc

# Synthesis flow
syn_generic
syn_map
syn_opt

# Optional GUI
# gui_show
# gui_hide

# Design checks
check_design
check_timing_intent

# Reports
report_qor > qrs_qor.rep
report_timing > qrs_timing.rep
report_power > qrs_power.rep
report_area > qrs_area.rep

# Write synthesized netlist
write_hdl > qrs_cordic_detector_synth.v

# Write final SDC
write_sdc > qrs_cordic_detector_genus.sdc