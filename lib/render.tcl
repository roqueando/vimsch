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
    for {set px [expr {int($::OX + [side_w]) % $step}]} {$px < $::CW} {incr px $step} {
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
    set bx0 [sx $x0]
    set by0 [sy $y0]
    set bx1 [sx [expr {$x0 + $w}]]
    set by1 [sy [expr {$y0 + $h}]]
    .c create rectangle $bx0 $by0 $bx1 $by1 -outline #585b70
    .c create rectangle [expr {$bx1 - $::PLOT_GRIP}] [expr {$by1 - $::PLOT_GRIP}] $bx1 $by1 -fill #585b70 -outline ""
    set title "plot [expr {$i + 1}]"
    set vars [plot_vars $p]
    if {![llength $vars]} {
        .c create text [expr {($bx0 + $bx1) / 2}] [expr {($by0 + $by1) / 2}] -text "sem dados: rode :run" -fill #6c7086
        .c create text [expr {$bx0 + 6}] [expr {$by0 + 4}] -text $title -fill #a6adc8 -anchor nw
        return
    }
    if {[plot_outdated $p]} { append title " (desatualizado)" }
    if {[dict get $p mode] ne "lin"} { append title " [dict get $p mode]" }
    .c create text [expr {$bx0 + 6}] [expr {$by0 + 4}] -text $title -fill #a6adc8 -anchor nw
    set lx [expr {$bx0 + 6}]
    set k 0
    foreach t [dict get $p traces] {
        set col [lindex $::PLOT_COLORS [expr {$k % [llength $::PLOT_COLORS]}]]
        set id [.c create text $lx [expr {$by0 + 20}] -text $t -fill $col -anchor nw]
        set lx [expr {[lindex [.c bbox $id] 2] + 14}]
        incr k
    }

    lassign [plot_inner $p] ax0 ay0 ax1 ay1
    set pax0 [sx $ax0]
    set pay0 [sy $ay0]
    set pax1 [sx $ax1]
    set pay1 [sy $ay1]
    .c create rectangle $pax0 $pay0 $pax1 $pay1 -outline #45475a
    set nb [expr {max(20, int($pax1 - $pax0))}]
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
    .c create text [expr {$pax0 - 6}] $pay0 -text [format %.3g $hi] -anchor ne -fill #6c7086
    .c create text [expr {$pax0 - 6}] $pay1 -text [format %.3g $lo] -anchor se -fill #6c7086
    .c create text $pax0 [expr {$pay1 + 4}] -text [format %.3g $xa] -anchor nw -fill #6c7086
    .c create text $pax1 [expr {$pay1 + 4}] -text [format %.3g $xb] -anchor ne -fill #6c7086

    set k 0
    foreach t [dict get $p traces] {
        set col [lindex $::PLOT_COLORS [expr {$k % [llength $::PLOT_COLORS]}]]
        set pts {}
        foreach e [lindex $series $k] {
            lassign $e bx mn mx
            set px [sx [plot_sx_of $p $bx]]
            set ymn [expr {$pay1 - ($mn - $lo) / ($hi - $lo) * ($pay1 - $pay0)}]
            set ymx [expr {$pay1 - ($mx - $lo) / ($hi - $lo) * ($pay1 - $pay0)}]
            .c create line $px $ymn $px $ymx -fill $col
            lappend pts $px [expr {($ymn + $ymx) / 2.0}]
        }
        if {[llength $pts] >= 4} { .c create line {*}$pts -fill $col }
        incr k
    }
    foreach which {A B} {
        set cx [get_cursor $i $which]
        if {$cx eq ""} continue
        set px [sx [plot_sx_of $p $cx]]
        .c create line $px $pay0 $px $pay1 -fill #f9e2af -dash {2 2}
    }
    if {[get_cursor $i A] ne "" || [get_cursor $i B] ne ""} {
        .c create text [expr {$bx0 + 6}] [expr {$by1 - 6}] -text [plot_readout $i] -fill #f9e2af -anchor sw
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
    if {$::MODE eq "B"} { return "s$::LBUF" }
    if {$::MODE eq "S"} { return "/$::SBUF" }
    set names [dict create N NORMAL W FIO M MOVER V VISUAL Z ZOOM B BIBLIO]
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
    if {$::MODELOPEN} { lappend info "modelo:[dict get $::MODEL nome]" }
    if {$::GENOPEN} { lappend info "gerador:[dict get $::GEN nome]" }
    if {$::PICK ne ""} { lappend info "colocando:$::PICK" }
    if {$::SIMBUSY} { lappend info "simulando" }
    if {$::SCREEN eq "symbol"} { lappend info "ferramenta:$::TOOL" }
    return [format " %-7s x=%-5d y=%-5d %s | %s" [dict get $names $::MODE] $::CX $::CY [join $info "  "] $::MSG]
}

proc help_entry_draw {e x y bw} {
    lassign $e nome aliases uso desc tipo
    set cor [expr {$tipo eq "sym" ? "#a6e3a1" : "#f9e2af"}]
    set a [.c create text $x $y -text $uso -anchor nw -fill $cor -font TkFixedFont]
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
    set titulo "Ajuda: [llength $entries] item(ns)"
    if {$::HFILTER ne ""} { append titulo "  filtro: $::HFILTER" }
    append titulo [expr {$::HFOCUS ? "  j/k rolam  / busca  Esc volta" : "  ? fecha  Tab foca  roda rola"}]
    .c create text [expr {$x0 + 8}] [expr {$y0 + 5}] -text $titulo -anchor nw -fill #f9e2af -font TkFixedFont
    .c create rectangle $x0 $y0 $x1 $y1 -outline [expr {$::HFOCUS ? "#f9e2af" : "#89b4fa"}] -width 2
}

# Formulário de modelo: caixa centralizada sobre o esquemático. Modal: não se move.
proc draw_model_modal {} {
    set m $::MODEL
    set t [dict get $m type]
    set n [llength [dict get $::MTYPES $t params]]
    set w 880
    set h [expr {64 + $n * 20 + 60}]
    set x0 [expr {($::CW - $w) / 2}]
    set y0 [expr {($::CH - $h) / 2}]
    .c create rectangle 0 0 $::CW $::CH -fill #11111b -stipple gray50 -outline ""
    .c create rectangle $x0 $y0 [expr {$x0 + $w}] [expr {$y0 + $h}] -fill #181825 -outline #cba6f7 -width 2
    set x [expr {$x0 + 16}]
    .c create text $x [expr {$y0 + 14}] -text "modelo [dict get $m nome] ($t): [dict get $::MTYPES $t label]" \
        -anchor nw -fill #cba6f7 -font TkFixedFont
    .c create text $x [expr {$y0 + 40}] -text [format "%-10s %-14s %-14s %-8s %s" parâmetro valor padrão unidade descrição] \
        -anchor nw -fill #6c7086 -font TkFixedFont
    set i 0
    foreach p [dict get $::MTYPES $t params] {
        lassign $p pn pdef pun pdesc
        set y [expr {$y0 + 64 + $i * 20}]
        if {$i == [dict get $m linha]} {
            .c create rectangle [expr {$x0 + 8}] [expr {$y - 2}] [expr {$x0 + $w - 8}] [expr {$y + 16}] -fill #313244 -outline ""
        }
        set valor [expr {[dict exists $m params $pn] ? [dict get $m params $pn] : "-"}]
        set padrao [expr {$pdef eq "" ? "∞" : $pdef}]
        .c create text $x $y -text [format "%-10s %-14s %-14s %-8s %s" $pn $valor $padrao $pun $pdesc] \
            -anchor nw -fill [expr {[dict exists $m params $pn] ? "#a6e3a1" : "#cdd6f4"}] -font TkFixedFont
        incr i
    }
    .c create text $x [expr {$y0 + 64 + $i * 20 + 8}] -text [model_card [dict get $m nome] $t [dict get $m params]] \
        -anchor nw -fill #94e2d5 -font TkFixedFont -width [expr {$w - 32}]
    .c create text $x [expr {$y0 + $h - 22}] \
        -text {j/k escolhe  Enter edita  x volta ao padrão  :w grava na biblioteca  Esc guarda e fecha} \
        -anchor nw -fill #6c7086 -font TkFixedFont
}

# Gráfico do teste de modelo: caixa centralizada por cima do modal. Diodo em escala log.
# Fantasma do símbolo escolhido na biblioteca, seguindo o cursor.
proc draw_pick_ghost {} {
    set d [dict create type $::PICK x $::CX y $::CY rot 0 mir 0]
    foreach s [sym_lines $d] { draw_seg $s #6c7086 {4 4} }
}

# Barra lateral da biblioteca: atalho e nome; abaixo, a descrição.
proc draw_sidebar {} {
    .c create rectangle 0 0 $::SIDEW $::CH -fill #181825 -outline #45475a
    .c create text 10 10 -text "biblioteca (B fecha)" -anchor nw -fill #f9e2af -font TkFixedFont
    if {$::MODE eq "B"} {
        set linha "s$::LBUF"
    } else {
        set linha "s: atalho ou clique"
    }
    .c create text 10 32 -text $linha -anchor nw -fill #cdd6f4 -font TkFixedFont
    set i 0
    foreach nome [side_names] {
        set y [expr {$::SIDE_TOP + $i * $::SIDE_ROW}]
        if {$y + $::SIDE_ROW > $::CH} break
        if {$nome eq $::PICK} {
            .c create rectangle 2 [expr {$y - 2}] [expr {$::SIDEW - 2}] [expr {$y + $::SIDE_ROW - 4}] -fill #313244 -outline ""
        }
        set k [side_key_of $nome]
        .c create text 10 $y -text [format "%-2s %s" [expr {$k eq "" ? "-" : $k}] $nome] \
            -anchor nw -fill #cdd6f4 -font TkFixedFont
        set spec [dict get $::DEF $nome]
        set desc [expr {[dict exists $spec desc] ? [dict get $spec desc] : ""}]
        .c create text 10 [expr {$y + 16}] -text [string range $desc 0 26] -anchor nw -fill #6c7086 -font TkFixedFont
        incr i
    }
}

proc draw_model_test {} {
    set g $::MTEST
    set w 720
    set h 420
    set x0 [expr {($::CW - $w) / 2}]
    set y0 [expr {($::CH - $h) / 2}]
    .c create rectangle $x0 $y0 [expr {$x0 + $w}] [expr {$y0 + $h}] -fill #181825 -outline #94e2d5 -width 2
    .c create text [expr {$x0 + 16}] [expr {$y0 + 12}] -text [dict get $g titulo] -anchor nw -fill #94e2d5 -font TkFixedFont
    .c create text [expr {$x0 + 16}] [expr {$y0 + 34}] -text [dict get $g msg] -anchor nw -fill #f9e2af -font TkFixedFont
    set ax0 [expr {$x0 + 90}]
    set ax1 [expr {$x0 + $w - 30}]
    set ay0 [expr {$y0 + 88}]
    set ay1 [expr {$y0 + $h - 60}]
    .c create rectangle $ax0 $ay0 $ax1 $ay1 -outline #45475a
    set log [dict get $g log]
    set xs {}
    set ys {}
    foreach {x y} [dict get $g pontos] {
        set v [expr {abs($y)}]
        if {$log} {
            if {$v < 1e-15} continue
            set v [expr {log10($v)}]
        }
        lappend xs $x
        lappend ys $v
    }
    if {[llength $xs] < 2} {
        .c create text $ax0 $ay0 -text "sem pontos para plotar" -anchor nw -fill #6c7086 -font TkFixedFont
        return
    }
    set xa [lindex [lsort -real $xs] 0]
    set xb [lindex [lsort -real $xs] end]
    set ya [lindex [lsort -real $ys] 0]
    set yb [lindex [lsort -real $ys] end]
    if {$xb == $xa} { set xb [expr {$xa + 1}] }
    if {$yb == $ya} { set yb [expr {$ya + 1}] }
    set pts {}
    foreach x $xs y $ys {
        lappend pts [expr {$ax0 + ($x - $xa) / ($xb - $xa) * ($ax1 - $ax0)}] \
            [expr {$ay1 - ($y - $ya) / ($yb - $ya) * ($ay1 - $ay0)}]
    }
    .c create line {*}$pts -fill #a6e3a1 -width 2
    if {$log} {
        set rotY [format {%.0e} [expr {pow(10, $yb)}]]
        set rotB [format {%.0e} [expr {pow(10, $ya)}]]
        set eixoY "log10 |I| (A)"
    } else {
        set rotY [format %.3g $yb]
        set rotB [format %.3g $ya]
        set eixoY "|I| (A)"
    }
    .c create text [expr {$ax0 - 6}] $ay0 -text $rotY -anchor ne -fill #6c7086 -font TkFixedFont
    .c create text [expr {$ax0 - 6}] $ay1 -text $rotB -anchor se -fill #6c7086 -font TkFixedFont
    .c create text $ax0 [expr {$ay1 + 6}] -text [format %.3g $xa] -anchor nw -fill #6c7086 -font TkFixedFont
    .c create text $ax1 [expr {$ay1 + 6}] -text [format %.3g $xb] -anchor ne -fill #6c7086 -font TkFixedFont
    .c create text [expr {($ax0 + $ax1) / 2}] [expr {$ay1 + 26}] -text [dict get $g xl] -anchor n -fill #a6adc8 -font TkFixedFont
    .c create text $ax0 [expr {$ay0 - 16}] -text $eixoY -anchor sw -fill #a6adc8 -font TkFixedFont
    .c create text [expr {$x0 + 16}] [expr {$y0 + $h - 22}] -text {Esc ou q fecha o gráfico} -anchor nw -fill #6c7086 -font TkFixedFont
}

# Gerador de sinal: modal centralizado com a forma em formulário e a prévia de 2 períodos.
proc draw_gen_modal {} {
    set g $::GEN
    set tipo [dict get $g tipo]
    set params [dict get $::GTYPES $tipo params]
    set rows [expr {1 + [llength $params]}]
    set w 880
    set topo [expr {64 + $rows * 20 + 34}]
    set h [expr {$topo + 110 + 40}]
    set x0 [expr {($::CW - $w) / 2}]
    set y0 [expr {($::CH - $h) / 2}]
    .c create rectangle 0 0 $::CW $::CH -fill #11111b -stipple gray50 -outline ""
    .c create rectangle $x0 $y0 [expr {$x0 + $w}] [expr {$y0 + $h}] -fill #181825 -outline #fab387 -width 2
    set x [expr {$x0 + 16}]
    .c create text $x [expr {$y0 + 14}] -text "gerador [dict get $g nome] ($tipo): [dict get $::GTYPES $tipo label]" \
        -anchor nw -fill #fab387 -font TkFixedFont
    .c create text $x [expr {$y0 + 40}] -text [format "%-10s %-14s %-14s %-8s %s" parâmetro valor padrão unidade descrição] \
        -anchor nw -fill #6c7086 -font TkFixedFont
    set defs [gen_defaults $tipo]
    for {set i 0} {$i < $rows} {incr i} {
        set y [expr {$y0 + 64 + $i * 20}]
        if {$i == [dict get $g linha]} {
            .c create rectangle [expr {$x0 + 8}] [expr {$y - 2}] [expr {$x0 + $w - 8}] [expr {$y + 16}] -fill #313244 -outline ""
        }
        if {$i == 0} {
            set pn forma
            set valor $tipo
            set padrao SIN
            set pun -
            set pdesc {senoide, pulso ou triângulo (t troca)}
        } else {
            lassign [lindex $params [expr {$i - 1}]] pn pdef pun pdesc
            set valor [dict get $g params $pn]
            set padrao $pdef
        }
        set cor [expr {$valor eq $padrao ? "#cdd6f4" : "#a6e3a1"}]
        .c create text $x $y -text [format "%-10s %-14s %-14s %-8s %s" $pn $valor $padrao $pun $pdesc] \
            -anchor nw -fill $cor -font TkFixedFont
    }
    .c create text $x [expr {$y0 + 64 + $rows * 20 + 6}] -text "cartão: [gen_card $g]" \
        -anchor nw -fill #94e2d5 -font TkFixedFont -width [expr {$w - 32}]

    set top [expr {$y0 + $topo}]
    set bx0 [expr {$x0 + 90}]
    set bx1 [expr {$x0 + $w - 30}]
    .c create rectangle $bx0 $top $bx1 [expr {$top + 110}] -outline #45475a
    set pts [gen_preview $g]
    if {[llength $pts] < 4} {
        .c create text $bx0 $top -text "período inválido: confira FREQ ou PER" -anchor nw -fill #f38ba8 -font TkFixedFont
    } else {
        set ys {}
        foreach {t y} $pts { lappend ys $y }
        set ymin [lindex [lsort -real $ys] 0]
        set ymax [lindex [lsort -real $ys] end]
        if {$ymax == $ymin} { set ymax [expr {$ymin + 1}] }
        set tmax [lindex $pts end-1]
        set coords {}
        foreach {t y} $pts {
            lappend coords [expr {$bx0 + $t / $tmax * ($bx1 - $bx0)}] [expr {$top + 110 - ($y - $ymin) / ($ymax - $ymin) * 110}]
        }
        .c create line {*}$coords -fill #a6e3a1 -width 2
        .c create text [expr {$bx0 - 6}] $top -text [format %.3g $ymax] -anchor ne -fill #6c7086 -font TkFixedFont
        .c create text [expr {$bx0 - 6}] [expr {$top + 110}] -text [format %.3g $ymin] -anchor se -fill #6c7086 -font TkFixedFont
        .c create text $bx1 [expr {$top + 114}] -text "2 períodos" -anchor ne -fill #a6adc8 -font TkFixedFont
    }
    .c create text $x [expr {$y0 + $h - 22}] \
        -text {j/k escolhe  Enter edita  t troca a forma  x volta ao padrão  Esc guarda e fecha} \
        -anchor nw -fill #6c7086 -font TkFixedFont
}

# Linhas do log com nível: erro, aviso ou info (mesma regra de log_entries em spice.tcl).
proc log_lines {} {
    set out {}
    foreach line [split $::SIMOUT \n] {
        set trim [string trim $line]
        if {$trim eq ""} continue
        if {[regexp -nocase {error|singular|timestep too small|no such} $trim]} {
            lappend out [list erro $trim]
        } elseif {[regexp -nocase {warning} $trim]} {
            lappend out [list aviso $trim]
        } else {
            lappend out [list info $trim]
        }
    }
    return $out
}

# Desenha uma linha do log com quebra de texto; devolve a altura ocupada.
proc log_line_draw {nivel texto x y bw} {
    set cor [dict get {erro #f38ba8 aviso #f9e2af info #a6adc8} $nivel]
    set id [.c create text $x $y -text $texto -width $bw -anchor nw -fill $cor -font TkFixedFont]
    set b [.c bbox $id]
    return [list $id [expr {[lindex $b 3] - [lindex $b 1] + 2}]]
}

proc draw_log {} {
    set x0 $::LX
    set y0 $::LY
    set x1 [expr {$x0 + $::LW}]
    set y1 [expr {$y0 + $::LH}]
    set bg #181825
    set top [expr {$y0 + $::LHDR + 8}]
    set bottom [expr {$y1 - 8}]
    set bw [expr {$::LW - 24}]
    set x [expr {$x0 + 12}]
    set linhas [log_lines]
    .c create rectangle $x0 $y0 $x1 $y1 -fill $bg -outline ""

    # Primeira passagem: mede tudo para limitar a rolagem.
    set total 0
    foreach l $linhas {
        lassign $l nivel texto
        lassign [log_line_draw $nivel $texto $x 0 $bw] id h
        .c delete $id
        incr total $h
    }
    set maxScroll [expr {max(0, $total - ($bottom - $top))}]
    if {$::LSCROLL > $maxScroll} { set ::LSCROLL $maxScroll }

    # Segunda passagem: só o que cai na área de texto.
    set cy 0
    foreach l $linhas {
        lassign $l nivel texto
        set py [expr {$top + $cy - $::LSCROLL}]
        lassign [log_line_draw $nivel $texto $x $py $bw] id h
        if {$py < $top || $py + $h > $bottom} { .c delete $id }
        incr cy $h
    }
    if {![llength $linhas]} {
        .c create text $x $top -text "sem saída ainda: rode :run" -anchor nw -fill #6c7086 -font TkFixedFont
    }
    .c create rectangle $x0 $y0 $x1 $top -fill $bg -outline ""
    .c create rectangle $x0 $bottom $x1 $y1 -fill $bg -outline ""
    .c create rectangle $x0 $y0 $x1 [expr {$y0 + $::LHDR}] -fill #313244 -outline ""
    set erros 0
    foreach l $linhas { if {[lindex $l 0] eq "erro"} { incr erros } }
    .c create text [expr {$x0 + 8}] [expr {$y0 + 5}] \
        -text "log do ngspice: [llength $linhas] linha(s), $erros erro(s)  roda rola  arraste o cabeçalho" \
        -anchor nw -fill #94e2d5 -font TkFixedFont
    .c create rectangle $x0 $y0 $x1 $y1 -outline #94e2d5 -width 2
}

# Janela de diretivas (:sims). Mostra uma linha por diretiva; a escolhida fica destacada.
proc draw_sims {} {
    set x0 $::SEX
    set y0 $::SEY
    set x1 [expr {$x0 + $::SEW}]
    set y1 [expr {$y0 + $::SEH}]
    .c create rectangle $x0 $y0 $x1 $y1 -fill #181825 -outline #f9e2af -width 2
    .c create rectangle $x0 $y0 $x1 [expr {$y0 + 24}] -fill #313244 -outline ""
    set lista [sim_lines]
    .c create text [expr {$x0 + 8}] [expr {$y0 + 5}] \
        -text "diretivas: [llength $lista]  j/k  Enter edita  x apaga  a nova  Esc" \
        -anchor nw -fill #f9e2af -font TkFixedFont
    if {![llength $lista]} {
        .c create text [expr {$x0 + 16}] [expr {$y0 + 40}] -text "nenhuma diretiva: a acrescenta uma" \
            -anchor nw -fill #6c7086 -font TkFixedFont
        return
    }
    set linhas [expr {($::SEH - 40) / 20}]
    set ini [expr {max(0, $::SIMSEL - $linhas + 1)}]
    for {set i $ini} {$i < [llength $lista] && $i < $ini + $linhas} {incr i} {
        set y [expr {$y0 + 36 + ($i - $ini) * 20}]
        if {$i == $::SIMSEL} {
            .c create rectangle [expr {$x0 + 6}] [expr {$y - 2}] [expr {$x1 - 6}] [expr {$y + 16}] -fill #313244 -outline ""
        }
        .c create text [expr {$x0 + 16}] $y -text [format "%2d  %s" $i [lindex $lista $i]] \
            -anchor nw -fill [expr {$i == $::SIMSEL ? "#cdd6f4" : "#a6adc8"}] -font TkFixedFont -width [expr {$::SEW - 40}]
    }
}

# Formulário SPICE do símbolo (:spice): campos de :meta, prévia da linha SPICE e problemas.
proc draw_symm_modal {} {
    set meta [doc_meta]
    set n [llength $::SYM_FORM]
    set w 880
    set h [expr {64 + $n * 20 + 80}]
    set x0 [expr {($::CW - $w) / 2}]
    set y0 [expr {($::CH - $h) / 2}]
    .c create rectangle 0 0 $::CW $::CH -fill #11111b -stipple gray50 -outline ""
    .c create rectangle $x0 $y0 [expr {$x0 + $w}] [expr {$y0 + $h}] -fill #181825 -outline #94e2d5 -width 2
    set x [expr {$x0 + 16}]
    .c create text $x [expr {$y0 + 14}] -text "formulário SPICE do símbolo [dict get $meta name]" \
        -anchor nw -fill #94e2d5 -font TkFixedFont
    .c create text $x [expr {$y0 + 40}] -text [format "%-9s %-32s %s" campo valor descrição] \
        -anchor nw -fill #6c7086 -font TkFixedFont
    set i 0
    foreach p $::SYM_FORM {
        lassign $p chave desc
        set y [expr {$y0 + 64 + $i * 20}]
        if {$i == $::SYMMSEL} {
            .c create rectangle [expr {$x0 + 8}] [expr {$y - 2}] [expr {$x0 + $w - 8}] [expr {$y + 16}] -fill #313244 -outline ""
        }
        set valor [dict get $meta $chave]
        if {$valor eq ""} { set valor "-" }
        .c create text $x $y -text [format "%-9s %-32s %s" $chave [string range $valor 0 31] $desc] \
            -anchor nw -fill [expr {$i == $::SYMMSEL ? "#cdd6f4" : "#a6adc8"}] -font TkFixedFont
        incr i
    }
    set probs [symbol_problems]
    .c create text $x [expr {$y0 + 64 + $n * 20 + 8}] -text "elemento: [symm_preview]" \
        -anchor nw -fill #a6e3a1 -font TkFixedFont -width [expr {$w - 32}]
    set tot [expr {[llength $probs] ? "problemas: [llength $probs] (use :check)" : "símbolo ok para salvar"}]
    .c create text $x [expr {$y0 + 64 + $n * 20 + 30}] -text $tot \
        -anchor nw -fill [expr {[llength $probs] ? "#f9e2af" : "#6c7086"}] -font TkFixedFont
    .c create text $x [expr {$y0 + $h - 22}] \
        -text {j/k escolhe  Enter edita  x limpa  : comando  Esc fecha} \
        -anchor nw -fill #6c7086 -font TkFixedFont
}

# Formulário de diretiva (:sim): tipo, campos, explicação do tipo e a linha que será gravada.
proc draw_dir_modal {} {
    set d $::DIRM
    set tipo [dict get $d tipo]
    set params [dtype_params $tipo]
    set rows [expr {1 + [llength $params]}]
    set w 880
    set h [expr {64 + $rows * 20 + 100}]
    set x0 [expr {($::CW - $w) / 2}]
    set y0 [expr {($::CH - $h) / 2}]
    .c create rectangle 0 0 $::CW $::CH -fill #11111b -stipple gray50 -outline ""
    .c create rectangle $x0 $y0 [expr {$x0 + $w}] [expr {$y0 + $h}] -fill #181825 -outline #f9e2af -width 2
    set x [expr {$x0 + 16}]
    .c create text $x [expr {$y0 + 14}] -text "nova diretiva SPICE: [dict get [dict get $::DTYPES $tipo] label]" \
        -anchor nw -fill #f9e2af -font TkFixedFont
    .c create text $x [expr {$y0 + 40}] -text [format "%-8s %-14s %-14s %-6s %s" campo valor padrão unidade descrição] \
        -anchor nw -fill #6c7086 -font TkFixedFont
    for {set i 0} {$i < $rows} {incr i} {
        set y [expr {$y0 + 64 + $i * 20}]
        if {$i == [dict get $d linha]} {
            .c create rectangle [expr {$x0 + 8}] [expr {$y - 2}] [expr {$x0 + $w - 8}] [expr {$y + 16}] -fill #313244 -outline ""
        }
        if {$i == 0} {
            set pn tipo
            set valor $tipo
            set padrao tran
            set pun -
            set pdesc {op, tran, ac, dc ou meas (t troca)}
        } else {
            lassign [lindex $params [expr {$i - 1}]] pn pdef pun pdesc
            set valor [dict get $d params $pn]
            set padrao $pdef
        }
        if {$padrao eq ""} { set padrao "-" }
        set cor [expr {$valor eq $padrao ? "#cdd6f4" : "#a6e3a1"}]
        .c create text $x $y -text [format "%-8s %-14s %-14s %-6s %s" $pn $valor $padrao $pun $pdesc] \
            -anchor nw -fill $cor -font TkFixedFont
    }
    set ym [expr {$y0 + 64 + $rows * 20 + 6}]
    .c create text $x $ym -text [dict get [dict get $::DTYPES $tipo] help] \
        -anchor nw -fill #a6adc8 -font TkFixedFont -width [expr {$w - 32}]
    set linha [dir_line $d]
    if {$linha eq ""} {
        .c create text $x [expr {$ym + 22}] -text "faltando: [dir_problem $d]" -anchor nw -fill #f38ba8 -font TkFixedFont
    } else {
        .c create text $x [expr {$ym + 22}] -text "linha: $linha" -anchor nw -fill #a6e3a1 -font TkFixedFont
    }
    .c create text $x [expr {$y0 + $h - 22}] \
        -text {j/k campo  t tipo  Enter edita  x padrão  Esc guarda  q cancela  ? ajuda} \
        -anchor nw -fill #6c7086 -font TkFixedFont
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

    set cc [dict get {N #a6e3a1 W #fab387 M #f38ba8 C #cba6f7 S #89b4fa V #f9e2af Z #94e2d5 B #f5c2e7} $::MODE]
    set r 6
    .c create rectangle [expr {[sx $::CX]-$r}] [expr {[sy $::CY]-$r}] [expr {[sx $::CX]+$r}] [expr {[sy $::CY]+$r}] -outline $cc -width 2

    if {$::PICK ne "" && $::MODE eq "N" && $::SCREEN eq "schem" && $::MPX >= [side_w]} { draw_pick_ghost }
    if {[side_w] > 0} { draw_sidebar }
    if {$::MODELOPEN} { draw_model_modal }
    if {$::GENOPEN} { draw_gen_modal }
    if {$::SYMMOPEN} { draw_symm_modal }
    if {$::MTEST ne ""} { draw_model_test }
    if {$::LOGOPEN} { draw_log }
    if {$::SIMEDITOPEN} { draw_sims }
    if {$::DIRMOPEN} { draw_dir_modal }
    if {$::HELPOPEN} { draw_help }

    set ::STATUS [status_text $cur]
}

}
