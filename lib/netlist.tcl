# Exportação de netlist SPICE. Sem Tk.

namespace eval ::vs {

proc sim_lines {} {
    if {[dict exists $::DOC sim]} { return [dict get $::DOC sim] }
    return {}
}

proc prop_value {d} {
    if {[dict exists $d props value]} { return [dict get $d props value] }
    return ""
}

# Valores como 4k7 viram 4.7k, que o SPICE aceita.
proc spice_value {v} {
    if {[regexp {^(\d+)([a-zA-Z]+)(\d+)$} $v -> a u b]} { return "$a.$b$u" }
    return $v
}

# Nó SPICE de um ponto: a net, com GND mapeado para o nó 0.
proc spice_node {x y} {
    set n [net_at $x $y]
    if {$n eq "GND"} { return 0 }
    return $n
}

proc sym_nodes {id} {
    set out {}
    foreach {px py} [pins_of $id] { lappend out [spice_node $px $py] }
    return $out
}

# Linha SPICE de um símbolo. Modelo: @R referência, @V valor, @1..@n nós dos pinos.
proc spice_element {id d} {
    set spec [dict get $::DEF [dict get $d type]]
    if {![dict exists $spec spice]} { return "" }
    # Nome de modelo não passa por spice_value: "1N4148" viraria "1.4148N".
    if {[dict exists $spec gen]} {
        set valor [gen_netlist [prop_value $d]]
        if {$valor eq ""} { set valor "DC 0" }
    } else {
        set valor [expr {[dict exists $spec model] || [dict exists $spec mkind] ? [prop_value $d] : [spice_value [prop_value $d]]}]
    }
    set map [list @R [dict get $d ref] @V $valor]
    set i 1
    foreach n [sym_nodes $id] {
        lappend map @$i $n
        incr i
    }
    return [string map $map [dict get $spec spice]]
}

# Modelos usados por algum símbolo com campo model ou mkind.
proc model_in_use {nome} {
    dict for {id d} [dict get $::DOC syms] {
        set spec [dict get $::DEF [dict get $d type]]
        if {([dict exists $spec model] || [dict exists $spec mkind]) && [prop_value $d] eq $nome} { return 1 }
    }
    return 0
}

proc netlist_text {} {
    ensure_nets
    set out [list "* vimsch"]
    set cards [dict create]
    dict for {id d} [dict get $::DOC syms] {
        set spec [dict get $::DEF [dict get $d type]]
        set line [spice_element $id $d]
        if {$line ne ""} { lappend out $line }
        if {[dict exists $spec mkind]} {
            set m [prop_value $d]
            dict set cards $m ".model $m [dict get $spec mkind] ([dict get $spec mparams])"
        }
    }
    # Modelos do esquemático substituem os fixos dos símbolos de mesmo nome.
    dict for {m mdl} [dict get $::DOC models] {
        if {[model_in_use $m]} { dict set cards $m [model_card $m [dict get $mdl type] [dict get $mdl params]] }
    }
    dict for {m card} $cards { lappend out $card }
    foreach s [sim_lines] { lappend out $s }
    lappend out .end
    return "[join $out \n]\n"
}

proc netlist_warnings {} {
    set out {}
    set hasGnd 0
    dict for {id d} [dict get $::DOC syms] {
        if {[dict get $d type] eq "GND"} { set hasGnd 1 }
    }
    if {!$hasGnd} { lappend out "sem GND: o nó 0 não existe" }
    set refs [dict create]
    dict for {id d} [dict get $::DOC syms] {
        if {![dict exists $d ref] || [dict get $d ref] eq ""} continue
        dict lappend refs [dict get $d ref] $id
    }
    dict for {r ids} $refs {
        if {[llength $ids] > 1} { lappend out "referência $r repetida ([llength $ids] símbolos)" }
    }
    dict for {id d} [dict get $::DOC syms] {
        set spec [dict get $::DEF [dict get $d type]]
        if {![dict exists $spec model]} continue
        set m [prop_value $d]
        if {![dict exists [dict get $::DOC models] $m]} {
            lappend out "modelo $m não definido (use :model $m [dict get $spec model])"
        }
    }
    dict for {id d} [dict get $::DOC syms] {
        set spec [dict get $::DEF [dict get $d type]]
        if {![dict exists $spec gen]} continue
        set g [prop_value $d]
        if {![dict exists [dict get $::DOC gens] $g]} {
            lappend out "gerador $g não definido (use :gen $g)"
        }
    }
    if {![llength [sim_lines]]} { lappend out "sem diretiva de simulação (use :sim)" }
    return $out
}

proc export_netlist {path} {
    if {[catch {open $path w} f]} { return "erro: $f" }
    puts -nonewline $f [netlist_text]
    close $f
    set msg "exportado: $path"
    set w [netlist_warnings]
    if {[llength $w]} { append msg " (aviso: [join $w {; }])" }
    return $msg
}

}
