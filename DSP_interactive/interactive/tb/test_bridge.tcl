# Transport mock validates Tcl driver discovery, binary encoding and two-phase
# request sequence. Does NOT model Intel JTAG hardware or CDC/metastability.
set here [file dirname [info script]]
set f [file tempfile path]
puts $f "hello [string repeat 0 63]"
close $f
set quartus(args) [list $path]
set writes 0
set ack 0
proc get_hardware_names {} {return {{USB-Blaster [test]}}}
proc get_device_names {args} {return {{@1: EP4CE22}}}
proc get_insystem_source_probe_instance_info {args} {return {{0 64 64 DSD1}}}
proc start_insystem_source_probe {args} {}
proc end_insystem_source_probe {} {}
proc read_probe_data {args} {
 global ack
 return "${ack}00000101101010111010001[string repeat 0 39]1"
}
proc write_source_data {args} {
 global writes ack
 set value [lindex $args 3]
 if {[string length $value]!=64} {error "bad width"}
 incr writes
 if {$writes==1 && [string index $value 0] ne "$ack"} {error "payload was not staged"}
 if {$writes==2 && [string index $value 0] eq "$ack"} {error "request not toggled"}
 set ack [string index $value 0]
}
source [file join $here ../host/jtag_bridge.tcl]
file delete $path
if {$writes!=2} {error "Wrong write count"}
puts "PASS Tcl bridge mock: discovery and staged request"
