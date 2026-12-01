set ici [file normalize [file dirname [info script]]]
read_vhdl [file join $ici bouclage.vhd]
read_xdc [file join $ici bouclage.xdc]
synth_design -top bouclage -part xc7a100tcsg324-1
opt_design; place_design; route_design
write_bitstream -force [file normalize [file join $ici .. .. bitstream projet_bouclage.bit]]
