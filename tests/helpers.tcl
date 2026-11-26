# Auxiliares para simular teclas e cliques nos testes.

proc th_keys {s} {
    foreach c [split $s ""] { ::vs::key_event $c $c }
}

proc th_ret {} { ::vs::key_event Return "\r" }
proc th_esc {} { ::vs::key_event Escape "\x1b" }

proc th_at {x y} {
    set ::CX $x
    set ::CY $y
}

proc th_px {x y} { list [::vs::sx $x] [::vs::sy $y] }

# Documento com dois resistores: R1 em (0,0) e R2 em (0,100).
proc th_two_resistors {} {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::add_sym R 0 100
}

proc th_wire {segs} {
    ::vs::add_wire_segs $segs
    ::vs::normalize_wires
}

proc th_place_r {} {
    ::vs::add_sym R 0 0
}

proc th_raw_binary {vals} {
    set head "Title: t\nPlotname: Transient Analysis\nFlags: real\nNo. Variables: 2\nNo. Points: [expr {[llength $vals]/2}]\nVariables:\n\t0\ttime\ttime\n\t1\tv(out)\tvoltage\nBinary:\n"
    return $head[binary format d* $vals]
}

proc th_meas {out name} {
    if {![regexp -line "^$name\\s*=\\s*(\\S+)" $out -> v]} { return "sem medida: $name" }
    return $v
}
proc th_close {a b tol} {
    expr {abs($a - $b) <= $tol}
}

proc th_meas_last {name} {
    if {[dict exists $::SIMRES $name]} { return [dict get $::SIMRES $name] }
    return 0
}
