# Operações de edição: mover, girar, apagar, seleção, clipboard e zoom. Sem Tk.

namespace eval ::vs {

# Aplica novas definições de símbolos. Fios ligados a pinos que mudam de lugar
# são refeitos até o novo pino. Fios em `skip` (selecionados) não são refeitos:
# são apenas transladados por (dx,dy), junto com o movimento.
proc change_syms {changes skip dx dy} {
    set pmap [dict create]
    dict for {id nd} $changes {
        foreach {ox oy} [pins_of $id] {nx ny} [sym_pins $nd] {
            if {$ox != $nx || $oy != $ny} { dict set pmap "$ox,$oy" "$nx,$ny" }
        }
    }
    retarget_wires $pmap $skip
    if {[llength $skip] && ($dx != 0 || $dy != 0)} {
        set wires {}
        set moved {}
        foreach s [dict get $::DOC wires] {
            if {[lsearch -exact $skip $s] >= 0} {
                lassign $s x1 y1 x2 y2
                set s [list [expr {$x1+$dx}] [expr {$y1+$dy}] [expr {$x2+$dx}] [expr {$y2+$dy}]]
                lappend moved $s
            }
            lappend wires $s
        }
        set_wires $wires
        set ::SELWIRES $moved
    }
    dict for {id nd} $changes { dict set ::DOC syms $id $nd }
}

# Refaz fios cujas pontas estão em pinos que mudaram de lugar.
proc retarget_wires {pmap skip} {
    if {[dict size $pmap] == 0} return
    set out {}
    foreach s [dict get $::DOC wires] {
        lassign $s x1 y1 x2 y2
        set a "$x1,$y1"
        set b "$x2,$y2"
        if {[lsearch -exact $skip $s] >= 0 || (![dict exists $pmap $a] && ![dict exists $pmap $b])} {
            lappend out $s
            continue
        }
        set a2 [expr {[dict exists $pmap $a] ? [dict get $pmap $a] : $a}]
        set b2 [expr {[dict exists $pmap $b] ? [dict get $pmap $b] : $b}]
        lassign [split $a2 ,] ax ay
        lassign [split $b2 ,] bx by
        if {$ax == $bx && $ay == $by} continue
        foreach r [segs_of [route $ax $ay $bx $by]] { lappend out $r }
    }
    set_wires $out
}

# Remove fios que ficaram soltos em pontos liberados por um símbolo apagado,
# encurtando até encontrar um pino, um junção ou outra conexão.
proc prune_dangling {freed} {
    set pinset [dict create]
    dict for {id d} [dict get $::DOC syms] {
        foreach {px py} [sym_pins $d] { dict set pinset "$px,$py" 1 }
    }
    set queue $freed
    while {[llength $queue]} {
        set p [lindex $queue 0]
        set queue [lrange $queue 1 end]
        if {[dict exists $pinset $p]} continue
        set wires [dict get $::DOC wires]
        set hits {}
        for {set i 0} {$i < [llength $wires]} {incr i} {
            lassign [lindex $wires $i] x1 y1 x2 y2
            if {"$x1,$y1" eq $p || "$x2,$y2" eq $p} { lappend hits $i }
        }
        if {[llength $hits] != 1} continue
        set i [lindex $hits 0]
        lassign [lindex $wires $i] x1 y1 x2 y2
        if {"$x1,$y1" eq $p} { set other "$x2,$y2" } else { set other "$x1,$y1" }
        set_wires [lreplace $wires $i $i]
        lappend queue $other
    }
}

proc sel_empty {} {
    expr {![llength $::SELSYMS] && ![llength $::SELWIRES]}
}

# Seleciona o símbolo sob o cursor se nada estiver selecionado.
proc ensure_selection_at_cursor {} {
    if {![sel_empty]} return
    set id [sym_at $::CX $::CY]
    if {$id ne ""} { set ::SELSYMS [list $id] }
}

proc delete_selection {} {
    ensure_selection_at_cursor
    if {[sel_empty]} { set ::MSG "nada selecionado"; return }
    push_undo
    set freed {}
    foreach id $::SELSYMS {
        foreach {px py} [pins_of $id] { lappend freed "$px,$py" }
        dict unset ::DOC syms $id
    }
    set keep {}
    foreach s [dict get $::DOC wires] {
        if {[lsearch -exact $::SELWIRES $s] < 0} { lappend keep $s }
    }
    set_wires $keep
    prune_dangling $freed
    set n [llength $::SELSYMS]
    set ::SELSYMS {}
    set ::SELWIRES {}
    set ::MSG "removido: $n símbolo(s)"
}

# Move a seleção por (dx,dy) em unidades de schematic. Usado pelo teclado e pelo mouse.
proc move_step {dx dy} {
    if {![llength $::SELSYMS]} return
    set changes [dict create]
    foreach id $::SELSYMS {
        set d [dict get $::DOC syms $id]
        dict set changes $id [dict replace $d x [expr {[dict get $d x]+$dx}] y [expr {[dict get $d y]+$dy}]]
    }
    change_syms $changes $::SELWIRES $dx $dy
}

# Gira (ou espelha) a seleção; sem seleção, age sobre o símbolo sob o cursor.
proc transform_selection {mirror} {
    ensure_selection_at_cursor
    if {![llength $::SELSYMS]} { set ::MSG "nenhum símbolo aqui"; return }
    push_undo
    set changes [dict create]
    foreach id $::SELSYMS {
        set d [dict get $::DOC syms $id]
        if {$mirror} {
            dict set d mir [expr {1 - [dict get $d mir]}]
        } else {
            dict set d rot [expr {([dict get $d rot] + 1) % 4}]
        }
        dict set changes $id $d
    }
    change_syms $changes {} 0 0
    set ::MSG [expr {$mirror ? "espelhado" : "girado"}]
}

proc in_rect {x y ax ay bx by} {
    expr {$x >= $ax && $x <= $bx && $y >= $ay && $y <= $by}
}

# Seleciona símbolos com centro e fios com as duas pontas dentro do retângulo.
proc select_rect {x0 y0 x1 y1} {
    set ax [expr {min($x0,$x1)}]
    set ay [expr {min($y0,$y1)}]
    set bx [expr {max($x0,$x1)}]
    set by [expr {max($y0,$y1)}]
    set ::SELSYMS {}
    dict for {id d} [dict get $::DOC syms] {
        if {[in_rect [dict get $d x] [dict get $d y] $ax $ay $bx $by]} { lappend ::SELSYMS $id }
    }
    set ::SELWIRES {}
    foreach s [dict get $::DOC wires] {
        lassign $s wx1 wy1 wx2 wy2
        if {[in_rect $wx1 $wy1 $ax $ay $bx $by] && [in_rect $wx2 $wy2 $ax $ay $bx $by]} { lappend ::SELWIRES $s }
    }
}

proc copy_selection {} {
    ensure_selection_at_cursor
    if {[sel_empty]} { set ::MSG "nada para copiar"; return }
    set xs {}
    set ys {}
    foreach id $::SELSYMS {
        lassign [sym_pos $id] x y
        lappend xs $x
        lappend ys $y
    }
    foreach s $::SELWIRES {
        lassign $s x1 y1 x2 y2
        lappend xs $x1 $x2
        lappend ys $y1 $y2
    }
    set ax [lindex [lsort -integer $xs] 0]
    set ay [lindex [lsort -integer $ys] 0]
    set syms {}
    foreach id $::SELSYMS {
        set d [dict get $::DOC syms $id]
        lappend syms [dict replace $d x [expr {[dict get $d x]-$ax}] y [expr {[dict get $d y]-$ay}]]
    }
    set wires {}
    foreach s $::SELWIRES {
        lassign $s x1 y1 x2 y2
        lappend wires [list [expr {$x1-$ax}] [expr {$y1-$ay}] [expr {$x2-$ax}] [expr {$y2-$ay}]]
    }
    set ::CLIP [dict create syms $syms wires $wires]
    set ::MSG "copiado: [llength $syms] símbolo(s), [llength $wires] fio(s)"
}

proc paste_clip {} {
    set syms [dict get $::CLIP syms]
    set wires [dict get $::CLIP wires]
    if {![llength $syms] && ![llength $wires]} { set ::MSG "clipboard vazio"; return }
    push_undo
    set ids {}
    foreach d $syms {
        set id S[incr ::NEXT]
        dict set ::DOC syms $id [dict replace $d x [expr {$::CX + [dict get $d x]}] y [expr {$::CY + [dict get $d y]}]]
        lappend ids $id
    }
    set segs {}
    foreach s $wires {
        lassign $s x1 y1 x2 y2
        lappend segs [list [expr {$::CX+$x1}] [expr {$::CY+$y1}] [expr {$::CX+$x2}] [expr {$::CY+$y2}]]
    }
    add_wire_segs $segs
    normalize_wires
    set ::SELSYMS $ids
    set ::SELWIRES {}
    set ::MSG "colado: [llength $ids] símbolo(s)"
}

# Define o valor (propriedade `value`) dos símbolos selecionados ou do sob o cursor.
# Valor vai para a seleção. Se o símbolo sob o cursor não estiver nela (por exemplo, o recém-colocado
# logo após uma seleção antiga), ele é o único alvo.
proc set_value {v} {
    if {$v eq ""} { set ::MSG "uso: :val VALOR"; return }
    set alvos $::SELSYMS
    set id [sym_at $::CX $::CY]
    if {$id ne "" && $id ni $alvos} { set alvos [list $id] }
    if {![llength $alvos]} { set ::MSG "nenhum símbolo aqui"; return }
    push_undo
    foreach id $alvos {
        dict set ::DOC syms $id props value $v
    }
    set ::MSG "valor: $v"
}

proc zoom_by {dir} {
    set n [llength $::ZOOMS]
    set ::ZI [expr {max(0, min($n-1, $::ZI + $dir))}]
    set ::Z [lindex $::ZOOMS $::ZI]
    center_on_cursor
}

proc zoom_reset {} {
    set ::ZI $::ZDEFAULT
    set ::Z [lindex $::ZOOMS $::ZI]
    center_on_cursor
}

proc center_on_cursor {} {
    set ::OX [expr {int(($::CW - [side_w])/2 - $::CX*$::Z)}]
    set ::OY [expr {int($::CH/2 - $::CY*$::Z)}]
}

# Caixa do conteúdo do esquemático {x0 y0 x1 y1}: símbolos (com margem), fios, rótulos e gráficos.
proc doc_bounds {} {
    set xs {}
    set ys {}
    dict for {id d} [dict get $::DOC syms] {
        set x [dict get $d x]
        set y [dict get $d y]
        lappend xs [expr {$x - 60}] [expr {$x + 60}]
        lappend ys [expr {$y - 60}] [expr {$y + 60}]
    }
    foreach s [dict get $::DOC wires] {
        lassign $s x1 y1 x2 y2
        lappend xs $x1 $x2
        lappend ys $y1 $y2
    }
    foreach lb [label_list] {
        lassign $lb n lx ly
        lappend xs $lx
        lappend ys $ly
    }
    foreach p [plot_list] {
        lappend xs [dict get $p x] [expr {[dict get $p x] + [dict get $p w]}]
        lappend ys [dict get $p y] [expr {[dict get $p y] + [dict get $p h]}]
    }
    if {![llength $xs]} { return {} }
    return [list [lindex [lsort -integer $xs] 0] [lindex [lsort -integer $ys] 0] \
        [lindex [lsort -integer $xs] end] [lindex [lsort -integer $ys] end]]
}

# Zoom: o maior da lista que mostra toda a caixa, com a caixa centralizada na área do esquemático.
proc fit_view {} {
    set b [doc_bounds]
    set aw [expr {$::CW - [side_w] - 40}]
    set ah [expr {$::CH - 40}]
    if {$b eq ""} {
        set ::ZI $::ZDEFAULT
        set ::Z [lindex $::ZOOMS $::ZI]
        set ::CX 0
        set ::CY 0
        center_on_cursor
        set ::MSG "esquemático vazio: vista no centro"
        return
    }
    lassign $b x0 y0 x1 y1
    set ws [expr {max(1, $x1 - $x0)}]
    set hs [expr {max(1, $y1 - $y0)}]
    set zi -1
    for {set i [expr {[llength $::ZOOMS] - 1}]} {$i >= 0} {incr i -1} {
        set z [lindex $::ZOOMS $i]
        if {$ws * $z <= $aw && $hs * $z <= $ah} { set zi $i; break }
    }
    if {$zi >= 0} {
        set ::ZI $zi
        set ::Z [lindex $::ZOOMS $zi]
    } else {
        # Conteúdo maior que o menor zoom da lista: zoom fora da lista, arredondado para baixo.
        set zc [expr {floor(min(double($aw) / $ws, double($ah) / $hs) * 20) / 20.0}]
        set ::ZI 0
        set ::Z [expr {max(0.05, $zc)}]
    }
    set ::CX [expr {($x0 + $x1) / 2}]
    set ::CY [expr {($y0 + $y1) / 2}]
    center_on_cursor
    set ::MSG "vista ajustada ao conteúdo"
}

proc pan {dx dy} {
    set ::OX [expr {$::OX + $dx}]
    set ::OY [expr {$::OY + $dy}]
}

}
