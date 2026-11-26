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
