# Run via quartus_stp -t jtag_bridge.tcl transactions.txt
# File lines: tag followed by a 63-bit binary payload (without request toggle).
proc sample {} {
 global idx
 set p [string trim [read_probe_data -instance_index $idx]]
 if {![regexp {^[01]{64}$} $p]} {error "Expected a 64-bit probe; received $p"}
 if {[string range $p 8 23] ne "1101010111010001"} {error "Wrong image/protocol ID; program board_interactive.sof"}
 if {[string index $p 6] ne "1"} {error "FPGA is in reset; release KEY0 and retry"}
 return $p
}
proc main {} {
 global quartus idx
 if {[llength $quartus(args)] != 1} {error "Expected transaction filename"}
 set hardware [get_hardware_names]
 if {[llength $hardware]!=1} {error "Connect exactly one programming cable. Found: $hardware"}
 set hw [lindex $hardware 0]
 set matches {}
 foreach dev [get_device_names -hardware_name $hw] {
  if {[catch {get_insystem_source_probe_instance_info -hardware_name $hw -device_name $dev} info]} {continue}
  foreach inst $info {
   if {[lindex $inst 3] eq "DSD1" && [lindex $inst 1]==64 && [lindex $inst 2]==64} {
    lappend matches [list $dev [lindex $inst 0]]
   }
  }
 }
 if {[llength $matches]!=1} {error "Expected one DSD1 mailbox. Program board_interactive.sof first. Found: $matches"}
 lassign [lindex $matches 0] dev idx
 start_insystem_source_probe -hardware_name $hw -device_name $dev
 set p [sample]
 if {[string index $p 1] eq "1"} {error "Mailbox busy. Wait, or press/release KEY0 and retry."}
 set seq [string index $p 0]
 set f [open [lindex $quartus(args) 0] r]
 set lines [split [read $f] "\n"]
 close $f
 foreach line $lines {
  if {[string trim $line] eq ""} {continue}
  lassign $line tag payload
  if {![regexp {^[01]{63}$} $payload]} {error "Bad payload for $tag"}
  # Separate payload preparation and request commit. Do not combine them.
  write_source_data -instance_index $idx -value "$seq$payload"
  after 1
  set seq [expr {1-$seq}]
  write_source_data -instance_index $idx -value "$seq$payload"
  set deadline [expr {[clock milliseconds]+5000}]
  while {1} {
   set p [sample]
   if {[string index $p 0] eq "$seq" && [string index $p 1] eq "0"} {
    # Take a second stable sample, after ack has traversed JTAG.
    after 1
    set p [sample]
    if {[string index $p 0] eq "$seq" && [string index $p 1] eq "0"} {break}
   }
   if {[clock milliseconds]>$deadline} {error "Timeout at $tag. Do not retry blindly; press/release KEY0."}
   after 1
  }
  puts "DSD_RESPONSE $tag $p"
  if {[string index $p 2] eq "1"} {error "FPGA rejected command $tag"}
 }
}
set rc [catch {main} msg]
catch {end_insystem_source_probe}
if {$rc} {puts stderr "DSD_ERROR $msg";exit 1}
