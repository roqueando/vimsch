# Geometria: grid, símbolos com rotação/espelhamento, pinos e roteamento. Sem Tk.

namespace eval ::vs {

proc snap {v} { expr {int(round(double($v)/$::G))*$::G} }

# Largura da biblioteca lateral (0 quando fechada ou fora do esquemático).
proc side_w {} {
    if {$::SIDE && $::SCREEN eq "schem"} { return $::SIDEW }
    return 0
}

proc sx {x} { expr {$::OX + $x*$::Z + [side_w]} }
proc sy {y} { expr {$::OY + $y*$::Z} }

proc from_px {px py} {
    list [snap [expr {double($px-$::OX-[side_w])/$::Z}]] [snap [expr {double($py-$::OY)/$::Z}]]
}

# Coordenada local do símbolo -> coordenada absoluta (espelha, gira, depois posiciona).
proc xf {d lx ly} {
    if {[dict get $d mir]} { set lx [expr {-$lx}] }
    for {set i 0} {$i < [dict get $d rot]} {incr i} {
        lassign [list [expr {-$ly}] $lx] lx ly
    }
    list [expr {[dict get $d x] + $lx}] [expr {[dict get $d y] + $ly}]
}

proc sym_pins {d} {
    set out {}
    foreach p [dict get $::DEF [dict get $d type] pins] {
        lassign $p name lx ly
        lappend out {*}[xf $d $lx $ly]
    }
    return $out
}

proc pin_names {d} {
    set out {}
    foreach p [dict get $::DEF [dict get $d type] pins] { lappend out [lindex $p 0] }
    return $out
}

proc pins_of {id} {
    sym_pins [dict get $::DOC syms $id]
}

# Segmentos absolutos {x1 y1 x2 y2} do desenho do símbolo.
proc sym_lines {d} {
    set out {}
    foreach l [dict get $::DEF [dict get $d type] lines] {
        lassign $l a b c e
        lappend out [list {*}[xf $d $a $b] {*}[xf $d $c $e]]
    }
    return $out
}

proc pin_at {x y} {
    dict for {id d} [dict get $::DOC syms] {
        foreach {px py} [sym_pins $d] {
            if {$px == $x && $py == $y} { return [list $id $px $py] }
        }
    }
    return {}
}

# Inverte a transformação para testar se (x,y) cai no corpo do símbolo.
proc sym_at {x y} {
    dict for {id d} [dict get $::DOC syms] {
        set lx [expr {$x - [dict get $d x]}]
        set ly [expr {$y - [dict get $d y]}]
        for {set i 0} {$i < [dict get $d rot]} {incr i} {
            lassign [list $ly [expr {-$lx}]] lx ly
        }
        if {[dict get $d mir]} { set lx [expr {-$lx}] }
        lassign [dict get $::DEF [dict get $d type] bbox] bx1 by1 bx2 by2
        if {$lx >= $bx1 && $lx <= $bx2 && $ly >= $by1 && $ly <= $by2} { return $id }
    }
    return ""
}

proc route {lx ly x y} {
    if {$x != $lx && $y != $ly} { return [list $lx $ly $x $ly $x $y] }
    return [list $lx $ly $x $y]
}

proc segs_of {pts} {
    set out {}
    for {set i 0} {$i < [llength $pts]-2} {incr i 2} {
        lappend out [lrange $pts $i [expr {$i+3}]]
    }
    return $out
}

# Pontos "x,y" de um segmento, do início ao fim, em passos de grid.
proc seg_points {s} {
    lassign $s x1 y1 x2 y2
    if {($x1 != $x2 && $y1 != $y2) || ($x2 - $x1) % $::G != 0 || ($y2 - $y1) % $::G != 0} {
        return [list "$x1,$y1" "$x2,$y2"]
    }
    set dx [expr {$x2 == $x1 ? 0 : ($x2 > $x1 ? $::G : -$::G)}]
    set dy [expr {$y2 == $y1 ? 0 : ($y2 > $y1 ? $::G : -$::G)}]
    set out {}
    set x $x1
    set y $y1
    while {1} {
        lappend out "$x,$y"
        if {$x == $x2 && $y == $y2} break
        incr x $dx
        incr y $dy
    }
    return $out
}

}
