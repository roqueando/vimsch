# Editor de símbolos: conversão entre a biblioteca e o documento da tela de símbolo,
# ferramentas de desenho, validação e salvamento. Sem Tk.

namespace eval ::vs {

set ::USERLIB [file join [file home] .vimsch symbols]
set ::SYM_TOOLS {select line rect circle pin}
set ::SYM_META_KEYS {name prefix valor power spice mkind mparams}

proc need_symbol_screen {} {
    if {$::SCREEN eq "symbol"} { return 1 }
    set ::MSG "use :symbol primeiro (tela de símbolo)"
    return 0
}

# Documento da tela de símbolo a partir de uma definição da biblioteca (ou novo).
proc empty_meta {name} {
    dict create name $name prefix "" valor "" power 0 spice "" mkind "" mparams ""
}

proc symbol_doc {name} {
    set doc [new_doc]
    set meta [empty_meta $name]
    if {[dict exists $::DEF $name]} {
        set spec [dict get $::DEF $name]
        dict set doc wires [dict get $spec lines]
        dict set doc pins [dict get $spec pins]
        dict set meta prefix [dict get $spec prefix]
        dict set meta power [dict get $spec power]
        if {[dict exists $spec default value]} { dict set meta valor [dict get $spec default value] }
        foreach k {spice mkind mparams} {
            if {[dict exists $spec $k]} { dict set meta $k [dict get $spec $k] }
        }
    } else {
        dict set doc pins {}
        dict set doc wires {}
    }
    dict set doc meta $meta
    return $doc
}

proc doc_pins {} {
    if {[dict exists $::DOC pins]} { return [dict get $::DOC pins] }
    return {}
}

proc doc_meta {} {
    if {[dict exists $::DOC meta]} { return [dict get $::DOC meta] }
    return [empty_meta NOVO]
}

# Definição no formato da biblioteca, a partir do documento atual.
proc symbol_spec {} {
    set meta [doc_meta]
    set spec [dict create \
        prefix [dict get $meta prefix] \
        power [dict get $meta power] \
        pins [doc_pins] \
        lines [dict get $::DOC wires]]
    if {[dict get $meta valor] ne ""} {
        dict set spec default [dict create value [dict get $meta valor]]
    } else {
        dict set spec default {}
    }
    foreach k {spice mkind mparams} {
        if {[dict exists $meta $k] && [dict get $meta $k] ne ""} { dict set spec $k [dict get $meta $k] }
    }
    return $spec
}

# Problemas que impedem salvar o símbolo. Lista vazia = válido.
proc symbol_problems {} {
    set meta [doc_meta]
    set name [dict get $meta name]
    set out {}
    if {![regexp {^[A-Za-z][A-Za-z0-9_]*$} $name]} {
        lappend out "nome inválido: $name (use letras, números e _)"
    }
    set pins [doc_pins]
    if {[dict get $meta power] eq 1} {
        if {[llength $pins] != 1} { lappend out "símbolo de alimentação deve ter um pino" }
        return $out
    }
    if {![llength $pins]} { lappend out "sem pinos" }
    set seen {}
    foreach p $pins {
        set pn [lindex $p 0]
        if {[lsearch -exact $seen $pn] >= 0} { lappend out "pino repetido: $pn" }
        lappend seen $pn
    }
    if {[dict get $meta prefix] eq ""} { lappend out "falta prefixo de referência" }
    if {[dict get $meta spice] eq "" && ![dict get $meta power]} {
        lappend out "falta template SPICE"
    }
    if {[dict get $meta spice] ne ""} {
        set t [dict get $meta spice]
        set maxpin 0
        foreach {m n} [regexp -all -inline {@(\d+)} $t] { if {$n > $maxpin} { set maxpin $n } }
        if {$maxpin > [llength $pins]} { lappend out "template usa @$maxpin mas há [llength $pins] pinos" }
        set ex [string map [list @R "[dict get $meta prefix]1" @V 1 @1 1 @2 2 @3 3 @4 4] $t]
        set letter [string toupper [string index $ex 0]]
        if {[string first $letter "BCDEFGHIJKLMOQRSUVWXZ"] < 0} {
            lappend out "elemento SPICE \"$ex\" começa com letra inválida"
        }
    }
    if {[dict get $meta mkind] ne "" && [dict get $meta mkind] ni {NMOS PMOS}} {
        lappend out "mkind deve ser NMOS ou PMOS"
    }
    return $out
}

proc save_symbol {} {
    set problems [symbol_problems]
    if {[llength $problems]} { return "erro: [join $problems {; }]" }
    set name [dict get [doc_meta] name]
    if {[catch {file mkdir $::USERLIB} err]} { return "erro: $err" }
    set path [file join $::USERLIB $name.tcl]
    if {[catch {open $path w} f]} { return "erro: $f" }
    puts $f "# símbolo gerado pelo vimsch $::VERSION"
    puts $f "::vs::def_symbol [list $name] [list [symbol_spec]]"
    close $f
    load_user_library
    return "salvo: $path"
}

# Tela de símbolo nova (:symbol sem argumento): documento em branco, sem o último símbolo.
proc symbol_screen_new {} {
    if {$::SCREEN eq "symbol"} { set ::MSG "já está na tela de símbolo"; return }
    switch_screen symbol
    set ::DOC [symbol_doc NOVO]
    set ::UNDO {}
    set ::REDO {}
    set ::SELSYMS {}
    set ::SELWIRES {}
    set ::SEL ""
    set ::MODE N
    set ::MSG "símbolo novo: :symbol NOME abre um símbolo salvo, ou :symbol ARQUIVO.tcl"
}

# :symbol ARQUIVO.tcl abre o arquivo (caminho ou ~/.vimsch/symbols); :symbol NOME abre da biblioteca.
proc symbol_open_arg {arg} {
    if {[string match *.tcl $arg] || [file exists $arg]} { symbol_open_file $arg; return }
    if {![dict exists $::DEF $arg]} { set ::MSG "símbolo desconhecido: $arg (use :symbol ARQUIVO.tcl)"; return }
    open_symbol $arg
}

proc symbol_open_file {arg} {
    set achado ""
    foreach c [list $arg [file join $::USERLIB $arg] [file join $::USERLIB $arg.tcl]] {
        if {[file exists $c] && ![file isdirectory $c]} { set achado $c; break }
    }
    if {$achado eq ""} { set ::MSG "arquivo não encontrado: $arg (procure em ~/.vimsch/symbols)"; return }
    set fh [open $achado r]
    set texto [read $fh]
    close $fh
    if {![regexp {::vs::def_symbol\s+(\S+)} $texto -> nome]} { set ::MSG "arquivo sem def_symbol: $achado"; return }
    if {[catch {source $achado} err]} { set ::MSG "erro ao carregar $achado: $err"; return }
    open_symbol $nome
    set ::MSG "símbolo $nome ($achado)"
}

proc load_user_library {} {
    if {[file isdirectory $::USERLIB]} { load_library $::USERLIB }
}

# Segmentos de uma forma arrastada entre dois pontos.
proc shape_segments {tool x0 y0 x1 y1} {
    switch -- $tool {
        line {
            return [list [list $x0 $y0 $x1 $y1]]
        }
        rect {
            return [list [list $x0 $y0 $x1 $y0] [list $x1 $y0 $x1 $y1] \
                         [list $x1 $y1 $x0 $y1] [list $x0 $y1 $x0 $y0]]
        }
        circle {
            set r [expr {int(round(hypot($x1 - $x0, $y1 - $y0)))}]
            if {$r == 0} { return {} }
            return [circle_lines $x0 $y0 $r 16]
        }
    }
    return {}
}

proc commit_shape {tool x0 y0 x1 y1} {
    set segs {}
    foreach s [shape_segments $tool $x0 $y0 $x1 $y1] {
        lassign $s a b c d
        if {$a != $c || $b != $d} { lappend segs $s }
    }
    if {![llength $segs]} return
    push_undo
    set_wires [concat [dict get $::DOC wires] $segs]
    set ::MSG "[llength $segs] segmento(s)"
}

proc place_pin {name x y} {
    if {$name eq ""} { set name [expr {[llength [doc_pins]] + 1}] }
    push_undo
    dict set ::DOC pins [concat [doc_pins] [list [list $name $x $y]]]
    set ::MSG "pino $name"
}

proc remove_pin_here {} {
    set keep {}
    set removed {}
    foreach p [doc_pins] {
        lassign $p n x y
        if {$x == $::CX && $y == $::CY} { set removed $n } else { lappend keep $p }
    }
    if {$removed eq ""} { set ::MSG "nenhum pino aqui"; return }
    push_undo
    dict set ::DOC pins $keep
    set ::MSG "pino $removed removido"
}

proc set_meta {key value} {
    if {[lsearch -exact $::SYM_META_KEYS $key] < 0} {
        set ::MSG "chave desconhecida: $key (use [join $::SYM_META_KEYS {, }])"
        return
    }
    push_undo
    set meta [doc_meta]
    if {$key eq "power"} { set value [expr {$value ? 1 : 0}] }
    dict set meta $key $value
    dict set ::DOC meta $meta
    set ::MSG "$key = $value"
}

proc set_tool {t} {
    if {[lsearch -exact $::SYM_TOOLS $t] < 0} {
        set ::MSG "ferramentas: [join $::SYM_TOOLS {, }]"
        return
    }
    set ::TOOL $t
    set ::MSG "ferramenta: $t"
}

proc open_symbol {name} {
    switch_screen symbol
    set ::DOC [symbol_doc $name]
    set ::UNDO {}
    set ::REDO {}
    set ::SELSYMS {}
    set ::SELWIRES {}
    set ::MSG "símbolo $name"
}

# Formulário SPICE do símbolo (:spice): os campos de :meta, na ordem da tela, com descrição.
set ::SYM_FORM {
    {name {nome do símbolo (arquivo ~/.vimsch/symbols/NOME.tcl)}}
    {prefix {prefixo da referência: R, C, U, Q, M...}}
    {valor {valor padrão ao colocar (ex.: 1k)}}
    {power {1 = alimentação: um pino e sem linha SPICE}}
    {spice {template SPICE: @R referência, @V valor, @1..@n pinos}}
    {mkind {NMOS ou PMOS: o símbolo traz um modelo fixo}}
    {mparams {parâmetros do modelo fixo (ex.: vto=0.7 kp=100u)}}
}

proc symm_open {} {
    if {![need_symbol_screen]} return
    set ::SYMMOPEN 1
    set ::SYMMSEL 0
    set ::MSG "formulário SPICE: j/k escolhe, Enter edita, x limpa, Esc fecha"
}

proc symm_close {} {
    set ::SYMMOPEN 0
    set ::MSG "formulário SPICE fechado"
}

proc symm_row {} {
    lindex [lindex $::SYM_FORM $::SYMMSEL] 0
}

proc symm_move {d} {
    set n [llength $::SYM_FORM]
    set ::SYMMSEL [expr {max(0, min($n - 1, $::SYMMSEL + $d))}]
}

# Linha SPICE de exemplo, com referência R1 e nós n1, n2... (mesma substituição do netlist).
proc symm_preview {} {
    set meta [doc_meta]
    if {[dict get $meta spice] eq ""} { return "(sem template SPICE)" }
    set valor [dict get $meta valor]
    if {$valor eq ""} { set valor "?" }
    set map [list @R "[dict get $meta prefix]1" @V $valor]
    set n [llength [doc_pins]]
    for {set i $n} {$i >= 1} {incr i -1} { lappend map @$i "n$i" }
    return [string map $map [dict get $meta spice]]
}

proc symm_key {key} {
    switch -- $key {
        j { symm_move 1 }
        k { symm_move -1 }
        Return { set ::MODE C; set ::CMD "meta [symm_row] " }
        x - d { set_meta [symm_row] "" }
        : { set ::MODE C; set ::CMD "" }
        ? { help_toggle }
        Escape { symm_close }
    }
}

}
