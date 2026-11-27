# Executa a suíte: tclsh tests/all.tcl
package require tcltest
namespace import ::tcltest::*

set here [file dirname [file normalize [info script]]]
# render.tcl só define procs (o Tk é usado apenas ao desenhar)
foreach f {model geom nets ops editor netlist symedit devmodels gen directives spice plot render} {
    source [file join $here .. lib $f.tcl]
}
source [file join $here helpers.tcl]
foreach f [lsort [glob -directory $here test_*.tcl]] {
    source $f
}

cleanupTests
