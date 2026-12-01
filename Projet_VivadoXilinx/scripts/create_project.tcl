# Cree le projet Vivado du projet (projet.xpr) dans Projet_VivadoXilinx/.
# Sources referencees sans copie, chemins relatifs au projet : le .xpr
# fonctionne sur n'importe quel PC apres un git clone.
# Utilisation (une seule fois, le .xpr est ensuite versionne) :
#   vivado -mode batch -source <chemin>/Projet_VivadoXilinx/scripts/create_project.tcl
set racine [file normalize [file join [file dirname [info script]] ..]]
if {[file exists [file join $racine projet.xpr]]} {
    error "projet.xpr existe deja : ouvrez-le avec File > Open Project."
}
create_project projet $racine -part xc7a100tcsg324-1
set_property target_language VHDL [current_project]
set_property simulator_language VHDL [current_project]

# Design : tous les .vhd de src/, top = controleurClavier
add_files -norecurse [glob -directory [file join $racine src] *.vhd]
set_property top top_level [get_filesets sources_1]

# Contraintes de la Nexys A7-100T
add_files -fileset constrs_1 -norecurse [file join $racine constraints pin_map.xdc]

# Une configuration de simulation par banc d'essai, avec sa vue et sa duree.
# sim_1 (active par defaut) = systeme complet ; les autres se choisissent par
# clic droit > Make Active dans Simulation Sources.
set simsets {
    sim_1         tb_top_level     26300us
    sim_emetteur  tb_emetteur      3000us
    sim_recepteur tb_recepteur     2900us
    sim_uart      tb_uart          1850us
    sim_fsm_uart  tb_fsm_uart      13800us
    sim_feux      tb_systeme_feux  21us
    sim_affichage tb_affichage     1950ns
}
foreach {fs tb duree} $simsets {
    if {[llength [get_filesets -quiet $fs]] == 0} { create_fileset -simset $fs }
    set vue [file join $racine sim ${tb}_behav.wcfg]
    add_files -fileset $fs -norecurse [list [file join $racine sim $tb.vhd] $vue]
    set_property top $tb [get_filesets $fs]
    set_property top_lib xil_defaultlib [get_filesets $fs]
    set_property -name {xsim.simulate.runtime} -value $duree -objects [get_filesets $fs]
}
current_fileset -simset [get_filesets sim_1]
update_compile_order -fileset sources_1
puts "Projet cree : [file join $racine projet.xpr]"
close_project
