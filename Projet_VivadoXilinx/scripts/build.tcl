# Compile le controleur de feux deboguable du projet (UART + feux) jusqu'au bitstream (mode non-projet).
# Utilisation : vivado -mode batch -source <chemin>/Projet_VivadoXilinx/scripts/build.tcl
# Resultats : Projet_VivadoXilinx/build/ (rapports) et bitstream/projet_feux_uart.bit
set racine [file normalize [file join [file dirname [info script]] ..]]
set sortie [file join $racine build]
file mkdir $sortie

foreach f [glob -directory [file join $racine src] *.vhd] { read_vhdl $f }
read_xdc [file join $racine constraints pin_map.xdc]

synth_design -top top_level -part xc7a100tcsg324-1
report_utilization -file [file join $sortie utilisation_synth.rpt]
opt_design
place_design
route_design
report_utilization -file [file join $sortie utilisation_impl.rpt]
report_timing_summary -file [file join $sortie timing.rpt]
report_drc -file [file join $sortie drc.rpt]

set bit [file normalize [file join $racine .. bitstream projet_feux_uart.bit]]
write_bitstream -force $bit
puts "Bitstream : $bit"
