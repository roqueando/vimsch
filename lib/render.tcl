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

proc draw_symbol_screen {} {
    .c create line [sx -6] [sy 0] [sx 6] [sy 0] -fill #6c7086
    .c create line [sx 0] [sy -6] [sx 0] [sy 6] -fill #6c7086
    foreach p [doc_pins] {
        lassign $p n x y
        .c create oval [expr {[sx $x]-4}] [expr {[sy $y]-4}] [expr {[sx $x]+4}] [expr {[sy $y]+4}] -fill #f5c2e7 -outline ""
        .c create text [sx $x] [expr {[sy $y]-10}] -text $n -fill #f5c2e7
    }
    if {$::DRAWING} {
        foreach s [shape_segments $::TOOL $::DX0 $::DY0 $::CX $::CY] { draw_seg $s #fab387 {4 4} }
    }
}

proc draw_sim_log {} {
    foreach e $::SIMLOG {
        lassign $e level msg x y
        if {$x eq ""} continue
        set cx [sx $x]
        set cy [sy $y]
        set col [expr {$level eq "erro" ? "#f38ba8" : "#f9e2af"}]
        .c create line [expr {$cx-7}] [expr {$cy-7}] [expr {$cx+7}] [expr {$cy+7}] -fill $col -width 2
        .c create line [expr {$cx-7}] [expr {$cy+7}] [expr {$cx+7}] [expr {$cy-7}] -fill $col -width 2
    }
}

proc draw_plot {i p} {
    set x0 [dict get $p x]
    set y0 [dict get $p y]
    set w [dict get $p w]
    set h [dict get $p h]
    .c create rectangle [sx $x0] [sy $y0] [sx [expr {$x0 + $w}]] [sy [expr {$y0 + $h}]] -outline #585b70
    set title "plot [expr {$i + 1}]"
    set vars [plot_vars $p]
    if {![llength $vars]} {
        .c create text [sx [expr {$x0 + $w/2}]] [sy [expr {$y0 + $h/2}]] -text "sem dados: rode :run" -fill #6c7086
        .c create text [sx [expr {$x0 + 4}]] [sy [expr {$y0 + 2}]] -text $title -fill #a6adc8 -anchor nw
        return
    }
    if {[llength [dict get $p traces]]} { append title " " [join [dict get $p traces] {, }] }
    if {[plot_outdated $p]} { append title " (desatualizado)" }
    if {[dict get $p mode] ne "lin"} { append title " [dict get $p mode]" }
    .c create text [sx [expr {$x0 + 4}]] [sy [expr {$y0 + 2}]] -text $title -fill #a6adc8 -anchor nw

    set ax0 [expr {$x0 + $::PLOT_ML}]
    set ax1 [expr {$x0 + $w - $::PLOT_MR}]
    set ay0 [expr {$y0 + $::PLOT_MT}]
    set ay1 [expr {$y0 + $h - $::PLOT_MB}]
    .c create rectangle [sx $ax0] [sy $ay0] [sx $ax1] [sy $ay1] -outline #45475a
    set nb [expr {max(20, int(($ax1 - $ax0) * $::Z))}]
    set series {}
    set lo ""
    set hi ""
    foreach t [dict get $p traces] {
        set b [plot_buckets $p $t $nb]
        lappend series $b
        foreach e $b {
            lassign $e bx mn mx
            if {$lo eq "" || $mn < $lo} { set lo $mn }
            if {$hi eq "" || $mx > $hi} { set hi $mx }
        }
    }
    if {$lo eq ""} {
        set lo 0
        set hi 1
    }
    if {$hi == $lo} { set lo [expr {$lo - 1}]; set hi [expr {$hi + 1}] }
    lassign [plot_xrange $p] xa xb
    .c create text [sx [expr {$ax0 - 2}]] [sy $ay0] -text [format %.3g $hi] -anchor ne -fill #6c7086
    .c create text [sx [expr {$ax0 - 2}]] [sy $ay1] -text [format %.3g $lo] -anchor se -fill #6c7086
    .c create text [sx $ax0] [sy [expr {$ay1 + 1}]] -text [format %.3g $xa] -anchor nw -fill #6c7086
    .c create text [sx $ax1] [sy [expr {$ay1 + 1}]] -text [format %.3g $xb] -anchor ne -fill #6c7086

    set k 0
    foreach t [dict get $p traces] {
        set col [lindex $::PLOT_COLORS [expr {$k % [llength $::PLOT_COLORS]}]]
        set pts {}
        foreach e [lindex $series $k] {
            lassign $e bx mn mx
            set px [plot_sx_of $p $bx]
            set ymn [expr {$ay1 - ($mn - $lo) / ($hi - $lo) * ($ay1 - $ay0)}]
            set ymx [expr {$ay1 - ($mx - $lo) / ($hi - $lo) * ($ay1 - $ay0)}]
            .c create line [sx $px] [sy $ymn] [sx $px] [sy $ymx] -fill $col
            lappend pts [sx $px] [sy [expr {($ymn + $ymx) / 2.0}]]
        }
        if {[llength $pts] >= 4} { .c create line {*}$pts -fill $col }
        .c create text [sx [expr {$x0 + $w - 4}]] [sy [expr {$y0 + 2 + 10 * $k}]] -text $t -fill $col -anchor ne
        incr k
    }
    foreach which {A B} {
        set cx [get_cursor $i $which]
        if {$cx eq ""} continue
        set px [plot_sx_of $p $cx]
        .c create line [sx $px] [sy $ay0] [sx $px] [sy $ay1] -fill #f9e2af -dash {2 2}
    }
    if {[get_cursor $i A] ne "" || [get_cursor $i B] ne ""} {
        .c create text [sx [expr {$x0 + 4}]] [sy [expr {$y0 + $h - 2}]] -text [plot_readout $i] -fill #f9e2af -anchor sw
    }
}

proc draw_plots {} {
    set i 0
    foreach p [plot_list] {
        draw_plot $i $p
        incr i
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
    if {$::SIMBUSY} { lappend info "simulando" }
    if {$::SCREEN eq "symbol"} { lappend info "ferramenta:$::TOOL" }
    return [format " %-7s x=%-5d y=%-5d %s | %s" [dict get $names $::MODE] $::CX $::CY [join $info "  "] $::MSG]
}

proc help_entry_draw {e x y bw} {
    lassign $e nome aliases uso desc
    set a [.c create text $x $y -text $uso -anchor nw -fill #f9e2af -font TkFixedFont]
    set b [.c create text $x [expr {$y + 16}] -text $desc -anchor nw -fill #a6adc8 -width $bw -font TkFixedFont]
    return [list [list $a $b] [lindex [.c bbox $b] 3]]
}

proc draw_help {} {
    set x0 $::HX
    set y0 $::HY
    set x1 [expr {$x0 + $::HW}]
    set y1 [expr {$y0 + $::HH}]
    set bg #181825
    set top [expr {$y0 + $::HDR + $::HNOWH + 6}]
    set bottom [expr {$y1 - 8}]
    set bw [expr {$::HW - 24}]
    set x [expr {$x0 + 12}]
    set entries [help_entries]

    set heights {}
    set total 0
    foreach e $entries {
        lassign [help_entry_draw $e 0 0 $bw] ids h
        .c delete {*}$ids
        lappend heights $h
        incr total [expr {$h + 8}]
    }
    set maxScroll [expr {max(0, $total - ($bottom - $top))}]
    if {$::HSCROLL > $maxScroll} { set ::HSCROLL $maxScroll }

    .c create rectangle $x0 $y0 $x1 $y1 -fill $bg -outline ""
    set cy 0
    foreach e $entries h $heights {
        set sy [expr {$top + $cy - $::HSCROLL}]
        if {$sy >= $top && $sy + $h <= $bottom} { help_entry_draw $e $x $sy $bw }
        incr cy [expr {$h + 8}]
    }
    .c create rectangle $x0 $y0 $x1 $top -fill $bg -outline ""
    .c create rectangle $x0 $bottom $x1 $y1 -fill $bg -outline ""
    .c create rectangle $x0 $y0 $x1 [expr {$y0 + $::HDR}] -fill #313244 -outline ""
    set sep [expr {$y0 + $::HDR + $::HNOWH}]
    .c create text $x $sep -text [help_now_text] -width $bw -anchor sw -fill #cdd6f4 -font TkFixedFont
    .c create line $x0 $sep $x1 $sep -fill #45475a
    set titulo "Ajuda: [llength $entries] comando(s)"
    if {$::HFILTER ne ""} { append titulo "  filtro: $::HFILTER" }
    append titulo [expr {$::HFOCUS ? "  j/k rolam  / busca  Esc volta" : "  ? fecha  Tab foca  roda rola"}]
    .c create text [expr {$x0 + 8}] [expr {$y0 + 5}] -text $titulo -anchor nw -fill #f9e2af -font TkFixedFont
    .c create rectangle $x0 $y0 $x1 $y1 -outline [expr {$::HFOCUS ? "#f9e2af" : "#89b4fa"}] -width 2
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
    draw_sim_log
    if {$::SCREEN eq "schem"} { draw_plots }
    if {$::SCREEN eq "symbol"} { draw_symbol_screen }

    if {$::MODE eq "V" || $::RBON} { draw_band $::VX $::VY $::CX $::CY }

    set cc [dict get {N #a6e3a1 W #fab387 M #f38ba8 C #cba6f7 S #89b4fa V #f9e2af Z #94e2d5} $::MODE]
    set r 6
    .c create rectangle [expr {[sx $::CX]-$r}] [expr {[sy $::CY]-$r}] [expr {[sx $::CX]+$r}] [expr {[sy $::CY]+$r}] -outline $cc -width 2

    if {$::HELPOPEN} { draw_help }

    set ::STATUS [status_text $cur]
}

}
