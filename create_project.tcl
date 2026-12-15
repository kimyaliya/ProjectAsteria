# Run from Vivado Tcl Console: source {D:/path/ProjectAsteria/create_project.tcl}
# Set ::env(DIGILENT_IP_REPO) to the Digilent vivado-library directory first.
set root [file dirname [file normalize [info script]]]
set build_dir [file join $root build asteria]
if {[file exists [file join $build_dir asteria.xpr]]} {
    error "Project already exists: open it or move the build/asteria folder before recreating."
}
set ip_repo ""
if {[info exists ::env(DIGILENT_IP_REPO)]} {
    set ip_repo [file normalize $::env(DIGILENT_IP_REPO)]
    if {![file isdirectory $ip_repo]} {error "DIGILENT_IP_REPO does not point to a directory"}
}
file mkdir $build_dir
create_project asteria $build_dir -part xc7z010clg400-1
set_property target_language VHDL [current_project]
set_property simulator_language Mixed [current_project]
if {$ip_repo ne ""} {
    set_property ip_repo_paths [list $ip_repo] [current_project]
}
update_ip_catalog
if {[llength [get_ipdefs -all digilentinc.com:ip:rgb2dvi:1.4]] == 0} {
    error "Digilent rgb2dvi:1.4 missing. Install/register vivado-library, then close the project and remove or move build/asteria before retrying."
}
set design_files [concat \
    [glob -directory [file join $root rtl person1_hud] *.vhd] \
    [glob -directory [file join $root rtl person2_dsp] *.vhd] \
    [glob -directory [file join $root src] *.vhd]]
add_files -norecurse -fileset sources_1 $design_files
add_files -norecurse -fileset constrs_1 [file join $root constraints project_asteria.xdc]
add_files -norecurse -fileset sim_1 [glob -directory [file join $root tb] *.vhd]
# Copy XCI definitions into the ignored build directory to keep generated files out of Git.
foreach name {clk_wiz_0 rgb2dvi_0} {
    set ip_dir [file join $build_dir Finpro_Person1.srcs sources_1 ip $name]
    file mkdir $ip_dir
    set xci [file join $ip_dir $name.xci]
    file copy -force [file join $root ip $name $name.xci] $xci
    read_ip $xci
}
generate_target all [get_ips {clk_wiz_0 rgb2dvi_0}]
set_property top stardeck_top [get_filesets sources_1]
set_property top tb_signal_pipeline [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Created Asteria combined project. Design top: stardeck_top. Simulation top: tb_signal_pipeline."
