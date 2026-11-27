# Estado do documento, configuração e operações básicas. Sem Tk.

namespace eval ::vs {

set ::CW 960
set ::CH 640
set ::GRIDVIS 0
set ::ZOOMS {1 1.5 2 3 4 6}
set ::ZDEFAULT 3

# Biblioteca de símbolos: um arquivo .tcl por grupo em lib/symbols/.
# Cada símbolo define pinos {nome x y} e linhas {x1 y1 x2 y2} em coordenadas locais.
set ::DEF [dict create]
set ::LIBDIR [file join [file dirname [info script]] symbols]

proc def_symbol {name spec} {
    if {![dict exists $spec prefix]} { dict set spec prefix "" }
    if {![dict exists $spec power]} { dict set spec power 0 }
    if {![dict exists $spec default]} { dict set spec default {} }
    set xs {}
    set ys {}
    foreach l [dict get $spec lines] {
        lassign $l a b c e
        lappend xs $a $c
        lappend ys $b $e
    }
    foreach p [dict get $spec pins] {
        lassign $p n px py
        lappend xs $px
        lappend ys $py
    }
    set xs [lsort -integer $xs]
    set ys [lsort -integer $ys]
    dict set spec bbox [list [lindex $xs 0] [lindex $ys 0] [lindex $xs end] [lindex $ys end]]
    dict set ::DEF $name $spec
}

# Pontos de um círculo como segmentos de reta (aproximação poligonal).
proc circle_lines {cx cy r n} {
    set out {}
    for {set i 0} {$i < $n} {incr i} {
        set a1 [expr {2*acos(-1)*$i/$n}]
        set a2 [expr {2*acos(-1)*($i+1)/$n}]
        lappend out [list [expr {round($cx + $r*cos($a1))}] [expr {round($cy + $r*sin($a1))}] \
                          [expr {round($cx + $r*cos($a2))}] [expr {round($cy + $r*sin($a2))}]]
    }
    return $out
}

proc load_library {dir} {
    foreach f [lsort [glob -nocomplain -directory $dir *.tcl]] {
        source $f
    }
}

# Símbolos de alimentação criam nets globais pelo nome.
proc is_power {type} {
    expr {[dict exists $::DEF $type] && [dict get $::DEF $type power]}
}

proc next_ref {type} {
    if {[is_power $type]} { return "" }
    set prefix [dict get $::DEF $type prefix]
    set max 0
    dict for {id d} [dict get $::DOC syms] {
        if {![dict exists $d ref] || [dict get $::DEF [dict get $d type] prefix] ne $prefix} continue
        set r [dict get $d ref]
        if {[string match "$prefix*" $r]} {
            set n [string range $r [string length $prefix] end]
            if {[string is integer -strict $n] && $n > $max} { set max $n }
        }
    }
    return "$prefix[expr {$max + 1}]"
}

set ::MOVES [dict create h {-1 0} j {0 1} k {0 -1} l {1 0} H {-5 0} J {0 5} K {0 -5} L {5 0}]

set ::VERSION "0.3.0-dev"
set ::FORMAT 4

# Variáveis que pertencem a cada tela (esquemático ou símbolo).
set ::SCREEN_VARS {DOC UNDO REDO NEXT SELSYMS SELWIRES SEL CX CY OX OY ZI Z FILE MODE TOOL}

proc init_state {} {
    set ::G 10
    set ::ZI $::ZDEFAULT
    set ::Z [lindex $::ZOOMS $::ZI]
    set ::OX 480
    set ::OY 320
    set ::DOC [new_doc]
    set ::WARNS {}
    set ::UNDO {}
    set ::REDO {}
    set ::NEXT 0
    set ::MODE N
    set ::CX 0
    set ::CY 0
    set ::SEL ""
    set ::SELSYMS {}
    set ::SELWIRES {}
    set ::CLIP [dict create syms {} wires {}]
    set ::DRAG 0
    set ::DRAWING 0
    set ::DX0 0
    set ::DY0 0
    set ::TOOL select
    set ::LASTX 0
    set ::LASTY 0
    set ::RBON 0
    set ::VX 0
    set ::VY 0
    set ::WPTS {}
    set ::SEGS {}
    set ::CMD ""
    set ::SBUF ""
    set ::SQ ""
    set ::HITS {}
    set ::HIDX 0
    set ::HELPOPEN 0
    set ::HFILTER ""
    set ::HSCROLL 0
    set ::HNOW ""
    set ::HNOWH 50
    set ::HFOCUS 0
    set ::MODELOPEN 0
    set ::MTEST ""
    set ::GENOPEN 0
    set ::SYMMOPEN 0
    set ::DIRMOPEN 0
    set ::DIRM ""
    set ::SYMMSEL 0
    set ::LOGOPEN 0
    set ::SIMEDITOPEN 0
    set ::SIMSEL 0
    set ::SEX 60
    set ::SEY 60
    set ::SEW 640
    set ::SEH 320
    set ::SEDRAG 0
    set ::SEDX 0
    set ::SEDY 0
    set ::LX 40
    set ::LY 40
    set ::LW 680
    set ::LH 380
    set ::LHDR 24
    set ::LDRAG 0
    set ::LDX 0
    set ::LDY 0
    set ::LSCROLL 0
    set ::GEN ""
    set ::PDRAG ""
    set ::PANNING 0
    set ::SIDE 0
    set ::SIDEW 240
    set ::SIDE_TOP 60
    set ::SIDE_ROW 36
    set ::PICK ""
    set ::LBUF ""
    set ::PANX 0
    set ::PANY 0
    set ::HDRAG 0
    set ::HDX 0
    set ::HDY 0
    set ::HDR 24
    set ::HW 640
    set ::HH 420
    set ::HX 300
    set ::HY 20
    set ::MPX 0
    set ::MPY 0
    set ::MSG "? para ajuda"
    set ::FILE "esquema.vsch"
    set ::QUIT 0
    set ::NETS_DOC ""
    set ::NETAT [dict create]
    set ::NETPTS [dict create]
    set ::NETPINS [dict create]
    set ::PINPT [dict create]
    set ::PARENT [dict create]
}

proc new_doc {} {
    dict create version $::FORMAT syms [dict create] wires {} labels {} sim {} models [dict create] gens [dict create]
}

proc reset {} {
    set ::SCREEN schem
    set ::SCREENDATA [dict create]
    init_state
}

# Troca de tela: guarda o estado da tela atual e restaura (ou cria) a outra.
proc switch_screen {name} {
    if {$name eq $::SCREEN} return
    set saved [dict create]
    foreach v $::SCREEN_VARS { dict set saved $v [set ::$v] }
    dict set ::SCREENDATA $::SCREEN $saved
    set ::SCREEN $name
    if {[dict exists $::SCREENDATA $name]} {
        dict for {v val} [dict get $::SCREENDATA $name] { set ::$v $val }
    } else {
        init_state
        set ::SCREEN $name
    }
    set ::MSG "tela: [screen_title]"
}

proc screen_title {} {
    switch -- $::SCREEN {
        schem { return "esquemático" }
        symbol { return "símbolo" }
    }
}

# Retorna "" se o documento está bem formado, ou a descrição do problema.
proc validate_doc {doc} {
    foreach k {syms wires labels} {
        if {![dict exists $doc $k]} { return "falta $k" }
    }
    dict for {id d} [dict get $doc syms] {
        foreach k {type x y} {
            if {![dict exists $d $k]} { return "símbolo $id sem $k" }
        }
    }
    foreach s [dict get $doc wires] {
        if {[llength $s] != 4} { return "fio malformado: $s" }
    }
    foreach lb [dict get $doc labels] {
        if {[llength $lb] != 3} { return "rótulo malformado: $lb" }
    }
    return ""
}

# Completa arquivos antigos (sem versão) com os campos do formato atual.
proc migrate_doc {doc} {
    if {[dict exists $doc version] && [dict get $doc version] >= $::FORMAT} { return $doc }
    foreach {k def} {labels {} sim {} models {} gens {}} {
        if {![dict exists $doc $k]} { dict set doc $k $def }
    }
    set counter [dict create]
    set syms [dict get $doc syms]
    dict for {id d} $syms {
        if {![dict exists $::DEF [dict get $d type]]} continue
        set spec [dict get $::DEF [dict get $d type]]
        foreach {k def} {rot 0 mir 0} {
            if {![dict exists $d $k]} { dict set d $k $def }
        }
        if {![dict exists $d props]} { dict set d props [dict get $spec default] }
        if {![dict exists $d ref] && ![is_power [dict get $d type]]} {
            set prefix [dict get $spec prefix]
            set n [expr {[dict exists $counter $prefix] ? [dict get $counter $prefix] + 1 : 1}]
            dict set counter $prefix $n
            dict set d ref "$prefix$n"
        }
        dict set syms $id $d
    }
    dict set doc syms $syms
    dict set doc version $::FORMAT
    return $doc
}

proc push_undo {} {
    lappend ::UNDO $::DOC
    if {[llength $::UNDO] > 200} { set ::UNDO [lrange $::UNDO 1 end] }
    set ::REDO {}
}

proc sanitize_selection {} {
    set syms {}
    foreach id $::SELSYMS {
        if {[dict exists $::DOC syms $id]} { lappend syms $id }
    }
    set ::SELSYMS $syms
    sync_selection
}

proc sync_selection {} {
    set wires [dict get $::DOC wires]
    set out {}
    foreach s $::SELWIRES {
        if {[lsearch -exact $wires $s] >= 0} { lappend out $s }
    }
    set ::SELWIRES $out
}

proc undo {} {
    if {![llength $::UNDO]} { set ::MSG "nada para desfazer"; return }
    lappend ::REDO $::DOC
    set ::DOC [lindex $::UNDO end]
    set ::UNDO [lrange $::UNDO 0 end-1]
    sanitize_selection
    set ::MSG "desfeito"
}

proc redo {} {
    if {![llength $::REDO]} { set ::MSG "nada para refazer"; return }
    lappend ::UNDO $::DOC
    set ::DOC [lindex $::REDO end]
    set ::REDO [lrange $::REDO 0 end-1]
    sanitize_selection
    set ::MSG "refeito"
}

proc add_sym {type x y} {
    push_undo
    set id S[incr ::NEXT]
    dict set ::DOC syms $id [dict create type $type x $x y $y rot 0 mir 0 \
        ref [next_ref $type] props [dict get $::DEF $type default]]
    set ::SEL $id
    return $id
}

proc sym_pos {id} {
    list [dict get $::DOC syms $id x] [dict get $::DOC syms $id y]
}

proc move_sym {id x y} {
    dict set ::DOC syms $id x $x
    dict set ::DOC syms $id y $y
}

proc label_list {} {
    if {[dict exists $::DOC labels]} { return [dict get $::DOC labels] }
    return {}
}

proc add_label {name x y} {
    set keep {}
    foreach lb [label_list] {
        lassign $lb n lx ly
        if {!($lx == $x && $ly == $y)} { lappend keep $lb }
    }
    dict set ::DOC labels [concat $keep [list [list $name $x $y]]]
}

proc add_wire_segs {segs} {
    dict set ::DOC wires [concat [dict get $::DOC wires] $segs]
}

proc set_wires {wires} {
    dict set ::DOC wires $wires
}

proc save_doc {path} {
    if {[catch {open $path w} f]} { return "erro: $f" }
    puts -nonewline $f $::DOC
    close $f
    set ::FILE $path
    return "salvo: $path"
}

proc load_doc {path} {
    if {[catch {open $path r} f]} { return "erro: $f" }
    set text [read $f]
    close $f
    if {[catch {set doc [migrate_doc $text]} err]} {
        return "erro: arquivo inválido ($err)"
    }
    set problem [validate_doc $doc]
    if {$problem ne ""} { return "erro: arquivo inválido ($problem)" }
    set ::DOC $doc
    set ::UNDO {}
    set ::REDO {}
    set ::SELSYMS {}
    set ::SELWIRES {}
    set ::NEXT 0
    dict for {id d} [dict get $::DOC syms] {
        set n [string range $id 1 end]
        if {[string is integer -strict $n] && $n > $::NEXT} { set ::NEXT $n }
    }
    set ::FILE $path
    return "carregado: $path"
}

load_library $::LIBDIR
reset

}
