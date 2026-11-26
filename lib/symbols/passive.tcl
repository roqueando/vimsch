# Componentes passivos.

::vs::def_symbol R {
    desc {resistor linear} key r
    prefix R
    default {value 1k}
    spice {@R @1 @2 @V}
    pins {{1 -40 0} {2 40 0}}
    lines {{-40 0 -20 0} {20 0 40 0} {-20 -8 20 -8} {20 -8 20 8} {20 8 -20 8} {-20 8 -20 -8}}
}

::vs::def_symbol C {
    desc {capacitor} key c
    prefix C
    default {value 1u}
    spice {@R @1 @2 @V}
    pins {{1 -40 0} {2 40 0}}
    lines {{-40 0 -4 0} {4 0 40 0} {-4 -8 -4 8} {4 -8 4 8}}
}

set coil {}
set pts {-24 0 -20 -6 -16 0 -12 -6 -8 0 -4 -6 0 0 4 -6 8 0 12 -6 16 0 20 -6 24 0}
for {set i 0} {$i < [llength $pts]-2} {incr i 2} {
    lappend coil [list {*}[lrange $pts $i [expr {$i+3}]]]
}
::vs::def_symbol L [list desc {indutor} key l prefix L default {value 1m} spice {@R @1 @2 @V} \
    pins {{1 -40 0} {2 40 0}} \
    lines [concat {{-40 0 -24 0}} $coil {{24 0 40 0}}]]
