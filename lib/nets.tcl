# Nets, nomes, avisos, junções automáticas e busca. Sem Tk.

namespace eval ::vs {

proc uf_find {p} {
    while {[dict get $::PARENT $p] ne $p} { set p [dict get $::PARENT $p] }
    return $p
}

proc uf_union {a b} {
    set ra [uf_find $a]
    set rb [uf_find $b]
    if {$ra ne $rb} { dict set ::PARENT $ra $rb }
}

# Recalcula as nets apenas quando o documento mudou desde o último cálculo.
proc ensure_nets {} {
    if {$::DOC eq $::NETS_DOC} return
    compute_nets
    set ::NETS_DOC $::DOC
}

# Nome de uma net: rótulo ou símbolo de alimentação, senão nN automático.
# Nets com o mesmo nome são a mesma net (rótulos e GND/VDD são globais).
proc compute_nets {} {
    set segs [dict get $::DOC wires]
    set pins {}
    dict for {id d} [dict get $::DOC syms] {
        set k 0
        foreach {px py} [sym_pins $d] {
            lappend pins [list "${id}.[incr k]" "$px,$py" [dict get $d type]]
        }
    }
    set ::PARENT [dict create]
    set at [dict create]
    set special [dict create]
    set pinpt [dict create]
    set i 0
    foreach s $segs {
        lassign $s x1 y1 x2 y2
        dict set ::PARENT s$i s$i
        foreach p [seg_points $s] { dict lappend at $p s$i }
        dict set special "$x1,$y1" 1
        dict set special "$x2,$y2" 1
        incr i
    }
    set j 0
    foreach p $pins {
        dict set ::PARENT p$j p$j
        set pt [lindex $p 1]
        dict lappend at $pt p$j
        dict set special $pt 1
        dict set pinpt [lindex $p 0] $pt
        incr j
    }
    dict for {pt nodes} $at {
        if {![dict exists $special $pt]} continue
        set first [lindex $nodes 0]
        foreach n [lrange $nodes 1 end] { uf_union $first $n }
    }

    set named [dict create]
    set loc [dict create]
    set warns {}
    for {set j 0} {$j < [llength $pins]} {incr j} {
        set p [lindex $pins $j]
        if {[is_power [lindex $p 2]]} {
            set r [uf_find p$j]
            dict lappend named $r [lindex $p 2]
            if {![dict exists $loc $r]} { dict set loc $r [lindex $p 1] }
        }
    }
    set dangling {}
    foreach lb [label_list] {
        lassign $lb name x y
        set pt "$x,$y"
        if {![dict exists $at $pt]} {
            lappend warns [list "rótulo fora de fio: $name" $x $y]
            continue
        }
        set r [uf_find [lindex [dict get $at $pt] 0]]
        dict lappend named $r $name
        if {![dict exists $loc $r]} { dict set loc $r $pt }
    }

    set nodes {}
    for {set i 0} {$i < [llength $segs]} {incr i} { lappend nodes s$i }
    for {set j 0} {$j < [llength $pins]} {incr j} { lappend nodes p$j }
    set used [dict create]
    dict for {r ns} $named { foreach n $ns { dict set used $n 1 } }
    set rootname [dict create]
    set counter 0
    foreach node $nodes {
        set r [uf_find $node]
        if {[dict exists $rootname $r]} continue
        if {[dict exists $named $r]} {
            set ns [lsort -unique [dict get $named $r]]
            dict set rootname $r [lindex $ns 0]
            if {[llength $ns] > 1} {
                lassign [split [dict get $loc $r] ,] x y
                lappend warns [list "curto entre: [join $ns {, }]" $x $y]
            }
        } else {
            incr counter
            while {[dict exists $used "n$counter"]} { incr counter }
            dict set rootname $r "n$counter"
        }
    }

    set ::NETAT [dict create]
    set ::NETPTS [dict create]
    set ::NETPINS [dict create]
    set ::PINPT $pinpt
    dict for {pt nodes} $at {
        set names {}
        foreach node $nodes { lappend names [dict get $rootname [uf_find $node]] }
        set names [lsort -unique $names]
        dict set ::NETAT $pt [lindex $names 0]
        foreach nm $names { dict lappend ::NETPTS $nm $pt }
    }
    for {set j 0} {$j < [llength $pins]} {incr j} {
        set pl [lindex $pins $j]
        lassign [split [lindex $pl 1] ,] px py
        # Conectado: tem fio, rótulo no ponto ou outro pino encostado nele.
        set connected 0
        set nodesHere [dict get $at [lindex $pl 1]]
        foreach n $nodesHere {
            if {[string index $n 0] eq "s"} { set connected 1 }
        }
        if {[llength $nodesHere] > 1} { set connected 1 }
        foreach lb [label_list] {
            lassign $lb lname lx ly
            if {"$lx,$ly" eq [lindex $pl 1]} { set connected 1 }
        }
        if {!$connected} { lappend warns [list "pino não conectado: [lindex $pl 0]" $px $py] }
        dict lappend ::NETPINS [dict get $rootname [uf_find p$j]] [lindex $pl 0]
    }
    set ::WARNS $warns
}

proc net_at {x y} {
    ensure_nets
    set k "$x,$y"
    if {[dict exists $::NETAT $k]} { return [dict get $::NETAT $k] }
    return ""
}

proc net_here {} {
    net_at $::CX $::CY
}

# Divide fios nos pontos onde outra ponta de fio ou pino cai sobre eles,
# e remove segmentos nulos e duplicados.
proc normalize_wires {} {
    set ends [dict create]
    foreach s [dict get $::DOC wires] {
        lassign $s x1 y1 x2 y2
        dict set ends "$x1,$y1" 1
        dict set ends "$x2,$y2" 1
    }
    dict for {id d} [dict get $::DOC syms] {
        foreach {px py} [sym_pins $d] { dict set ends "$px,$py" 1 }
    }
    set cut {}
    foreach s [dict get $::DOC wires] {
        set pts [seg_points $s]
        set pieces [list [lindex $pts 0]]
        foreach p [lrange $pts 1 end-1] {
            if {[dict exists $ends $p]} { lappend pieces $p }
        }
        lappend pieces [lindex $pts end]
        for {set i 0} {$i < [llength $pieces]-1} {incr i} {
            lappend cut [concat [split [lindex $pieces $i] ,] [split [lindex $pieces [expr {$i+1}]] ,]]
        }
    }
    set seen [dict create]
    set res {}
    foreach s $cut {
        lassign $s x1 y1 x2 y2
        if {$x1 == $x2 && $y1 == $y2} continue
        set k [join [lsort [list "$x1,$y1" "$x2,$y2"]] "|"]
        if {![dict exists $seen $k]} {
            dict set seen $k 1
            lappend res $s
        }
    }
    set_wires $res
}

proc search {q} {
    if {$q eq ""} return
    ensure_nets
    if {[dict exists $::NETPTS $q]} {
        set ::HITS [dict get $::NETPTS $q]
    } elseif {[dict exists $::PINPT $q]} {
        set ::HITS [list [dict get $::PINPT $q]]
    } else {
        set ::MSG "não encontrado: $q"
        return
    }
    set ::SQ $q
    set ::HIDX 0
    goto_hit
}

proc goto_hit {} {
    lassign [split [lindex $::HITS $::HIDX] ,] ::CX ::CY
    set ::MSG "$::SQ: [llength $::HITS] ponto(s), [expr {$::HIDX+1}]/[llength $::HITS]"
}

proc next_hit {dir} {
    set n [llength $::HITS]
    if {!$n} { set ::MSG "nenhuma busca ativa"; return }
    set ::HIDX [expr {($::HIDX + $dir + $n) % $n}]
    goto_hit
}

}
