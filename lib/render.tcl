# Desenho no canvas Tk e linha de status.

namespace eval ::vs {

proc draw_seg {s col {dash {}}} {
    lassign $s x1 y1 x2 y2
    .c create line [sx $x1] [sy $y1] [sx $x2] [sy $y2] -fill $col -width 2 -dash $dash
}

proc draw_sym {id d} {
    set col [expr {$id in $::SELSYMS ? "#f9e2af" : "#89b4fa"}]
    foreach s [sym_lines $d] { draw_seg $s $col }
    .c create text [sx [dict get $d x]] [sy [expr {[dict get $d y] - 24}]] \
        -text [sym_caption $id $d] -fill #a6adc8
    foreach {px py} [sym_pins $d] {
        set qx [sx $px]
        set qy [sy $py]
        .c create oval [expr {$qx-3}] [expr {$qy-3}] [expr {$qx+3}] [expr {$qy+3}] -fill #f5c2e7 -outline ""
    }
}

proc sym_caption {id d} {
    set type [dict get $d type]
    if {[is_power $type]} { return $type }
    set parts [list [expr {[dict exists $d ref] ? [dict get $d ref] : $id}]]
    if {[dict exists $d props value] && [dict get $d props value] ne ""} {
        lappend parts [dict get $d props value]
    }
    return [join $parts " "]
}

proc draw_grid {} {
    if {!$::GRIDVIS} return
    set step [expr {int($::G*$::Z)}]
    for {set px [expr {int($::OX) % $step}]} {$px < $::CW} {incr px $step} {
        for {set py [expr {int($::OY) % $step}]} {$py < $::CH} {incr py $step} {
            .c create line $px $py [expr {$px+1}] $py -fill #45475a
        }
    }
}

proc draw_junctions {} {
    set cnt [dict create]
    foreach s [dict get $::DOC wires] {
        lassign $s x1 y1 x2 y2
        dict incr cnt "$x1,$y1"
        dict incr cnt "$x2,$y2"
    }
    dict for {l pt} $::PINPT { dict incr cnt $pt }
    dict for {pt c} $cnt {
        if {$c < 3} continue
        lassign [split $pt ,] x y
        .c create oval [expr {[sx $x]-4}] [expr {[sy $y]-4}] [expr {[sx $x]+4}] [expr {[sy $y]+4}] -fill #cdd6f4 -outline ""
    }
}

proc draw_labels {} {
    foreach lb [label_list] {
        lassign $lb name x y
        set cx [sx $x]
        set cy [sy $y]
        .c create oval [expr {$cx-3}] [expr {$cy-3}] [expr {$cx+3}] [expr {$cy+3}] -fill #f9e2af -outline ""
        .c create text [expr {$cx-6}] [expr {$cy-6}] -text $name -fill #f9e2af -anchor se
    }
}

proc draw_warnings {} {
    foreach w $::WARNS {
        lassign $w text x y
        set cx [sx $x]
        set cy [sy $y]
        .c create oval [expr {$cx-6}] [expr {$cy-6}] [expr {$cx+6}] [expr {$cy+6}] -outline #f38ba8 -width 2
    }
}

proc draw_band {x0 y0 x1 y1} {
    .c create rectangle [sx $x0] [sy $y0] [sx $x1] [sy $y1] -outline #f9e2af -dash {4 4}
}

proc status_text {cur} {
    if {$::MODE eq "C"} { return ":$::CMD" }
    if {$::MODE eq "S"} { return "/$::SBUF" }
    set names [dict create N NORMAL W FIO M MOVER V VISUAL Z ZOOM]
    set info {}
    if {[llength $::SELSYMS] || [llength $::SELWIRES]} {
        lappend info "sel:[llength $::SELSYMS] sím, [llength $::SELWIRES] fios"
    }
    if {$cur ne ""} {
        set pl {}
        if {[dict exists $::NETPINS $cur]} { set pl [dict get $::NETPINS $cur] }
        lappend info "net:$cur [join $pl ,]"
    }
    if {[llength $::WARNS]} { lappend info "avisos:[llength $::WARNS]" }
    return [format " %-7s x=%-5d y=%-5d %s | %s" [dict get $names $::MODE] $::CX $::CY [join $info "  "] $::MSG]
}

proc redraw {} {
    .c delete all
    ensure_nets
    set cur [net_here]
    draw_grid
    foreach s [dict get $::DOC wires] {
        lassign $s x1 y1
        if {$s in $::SELWIRES} {
            set col #f9e2af
        } elseif {$cur ne "" && [dict get $::NETAT "$x1,$y1"] eq $cur} {
            set col #94e2d5
        } else {
            set col #a6e3a1
        }
        draw_seg $s $col
    }
    foreach s $::SEGS { draw_seg $s #fab387 }
    if {$::MODE eq "W"} {
        foreach s [segs_of [route {*}$::WPTS $::CX $::CY]] { draw_seg $s #fab387 {4 4} }
    }
    draw_junctions
    dict for {id d} [dict get $::DOC syms] { draw_sym $id $d }
    draw_labels
    draw_warnings

    if {$::MODE eq "V" || $::RBON} { draw_band $::VX $::VY $::CX $::CY }

    set cc [dict get {N #a6e3a1 W #fab387 M #f38ba8 C #cba6f7 S #89b4fa V #f9e2af Z #94e2d5} $::MODE]
    set r 6
    .c create rectangle [expr {[sx $::CX]-$r}] [expr {[sy $::CY]-$r}] [expr {[sx $::CX]+$r}] [expr {[sy $::CY]+$r}] -outline $cc -width 2

    set ::STATUS [status_text $cur]
}

}
