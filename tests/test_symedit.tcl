tcltest::test sym-novo {abrir um símbolo novo cria documento vazio com nome} -setup {
    ::vs::reset
} -body {
    ::vs::open_symbol NOVO
    list $::SCREEN [dict get [::vs::doc_meta] name] [::vs::doc_pins] [llength [dict get $::DOC wires]]
} -result {symbol NOVO {} 0}

tcltest::test sym-abrir-existente {abrir R da biblioteca traz linhas, pinos e metadados} -setup {
    ::vs::reset
} -body {
    ::vs::open_symbol R
    set m [::vs::doc_meta]
    list [dict get $m prefix] [dict get $m valor] [llength [::vs::doc_pins]] [llength [dict get $::DOC wires]]
} -result {R 1k 2 6}

tcltest::test sym-desenha-linha {ferramenta linha cria um segmento} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::commit_shape line 0 0 40 0
    dict get $::DOC wires
} -result {{0 0 40 0}}

tcltest::test sym-desenha-retangulo {ferramenta retângulo cria quatro segmentos} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::commit_shape rect 0 0 20 10
    llength [dict get $::DOC wires]
} -result 4

tcltest::test sym-desenha-circulo {ferramenta círculo cria um polígono fechado} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::commit_shape circle 0 0 10 0
    set segs [dict get $::DOC wires]
    list [llength $segs] [lindex $segs 0 0] [lindex $segs 0 1]
} -result {16 10 0}

tcltest::test sym-forma-vazia {forma de tamanho zero não é criada} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::commit_shape line 5 5 5 5
    llength [dict get $::DOC wires]
} -result 0

tcltest::test sym-pino-automatico {pinos sem nome são numerados pela ordem} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::place_pin "" 0 0
    ::vs::place_pin "" 0 40
    lmap p [::vs::doc_pins] { lindex $p 0 }
} -result {1 2}

tcltest::test sym-pino-nome {pino com nome explícito} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::place_pin VIN 10 0
    ::vs::doc_pins
} -result {{VIN 10 0}}

tcltest::test sym-remove-pino {unpin remove o pino sob o cursor} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::place_pin VIN 10 0
    th_at 10 0
} -body {
    ::vs::remove_pin_here
    ::vs::doc_pins
} -result {}

tcltest::test sym-meta-chave-invalida {chave de metadado desconhecida é recusada} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::set_meta foo bar
    string match "chave desconhecida*" $::MSG
} -result 1

tcltest::test sym-problemas-sem-pinos {símbolo sem pinos não pode ser salvo} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_meta prefix U
    ::vs::set_meta spice {E@R @3 0 @1 @2 100000}
} -body {
    expr {"sem pinos" in [::vs::symbol_problems]}
} -result 1

tcltest::test sym-problemas-indice-spice {template que usa pino inexistente é apontado} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_meta prefix R
    ::vs::set_meta spice {@R @1 @3 @V}
    ::vs::place_pin 1 0 0
    ::vs::place_pin 2 0 40
} -body {
    llength [lsearch -all -glob [::vs::symbol_problems] "*usa @3*"]
} -result 1

tcltest::test sym-problemas-letra-spice {elemento SPICE com letra inválida é recusado} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_meta prefix A
    ::vs::set_meta spice {@R @1 @2}
    ::vs::place_pin 1 0 0
    ::vs::place_pin 2 0 40
} -body {
    expr {[llength [lsearch -all -glob [::vs::symbol_problems] "*letra inválida*"]] == 1}
} -result 1

tcltest::test sym-problemas-ok {símbolo completo não tem problemas} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_meta prefix R
    ::vs::set_meta spice {@R @1 @2 @V}
    ::vs::set_meta valor 1k
    ::vs::place_pin 1 0 0
    ::vs::place_pin 2 0 40
} -body {
    ::vs::symbol_problems
} -result {}

tcltest::test sym-ferramenta {ferramentas válidas são aceitas e inválidas recusadas} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    ::vs::set_tool line
    set a $::TOOL
    ::vs::set_tool xpto
    list $a $::TOOL
} -result {line line}

tcltest::test sym-mouse-linha {arrastar com a ferramenta linha desenha um segmento} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_tool line
} -body {
    lassign [th_px 0 0] p1x p1y
    lassign [th_px 40 0] p2x p2y
    ::vs::mouse_press $p1x $p1y
    ::vs::mouse_drag $p2x $p2y
    ::vs::mouse_release
    dict get $::DOC wires
} -result {{0 0 40 0}}

tcltest::test sym-mouse-pino {clique com a ferramenta pino coloca um pino} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
    ::vs::set_tool pin
} -body {
    lassign [th_px 20 40] px py
    ::vs::mouse_press $px $py
    ::vs::mouse_release
    ::vs::doc_pins
} -result {{1 20 40}}

tcltest::test sym-comando-meta {:meta funciona na tela de símbolo} -setup {
    ::vs::reset
    ::vs::open_symbol NOVO
} -body {
    th_keys ":meta prefix U"
    th_ret
    dict get [::vs::doc_meta] prefix
} -result U

tcltest::test sym-comando-bloqueado {comandos de símbolo são recusados no esquemático} -setup {
    ::vs::reset
} -body {
    th_keys ":meta prefix U"
    th_ret
    set ::MSG
} -result {use :symbol primeiro (tela de símbolo)}

tcltest::test sym-salvar-e-usar {símbolo salvo vira componente, com SPICE gerado no netlist} -setup {
    ::vs::reset
    set ::USERLIB [file join [::tcltest::temporaryDirectory] vimsch_userlib]
    file delete -force $::USERLIB
    ::vs::open_symbol NOVO
    ::vs::set_meta name MEUOP
    ::vs::set_meta prefix U
    ::vs::set_meta spice {E@R @3 0 @1 @2 100000}
    ::vs::place_pin 1 -40 -10
    ::vs::place_pin 2 -40 10
    ::vs::place_pin 3 40 0
} -body {
    set msg [::vs::save_symbol]
    ::vs::switch_screen schem
    ::vs::add_sym MEUOP 0 0
    list [string match "salvo:*" $msg] [expr {[lsearch -glob [split [::vs::netlist_text] \n] {EU1 *}] >= 0}]
} -cleanup {
    file delete -force $::USERLIB
    set ::USERLIB [file join [file home] .vimsch symbols]
} -result {1 1}

tcltest::test sym-salvar-invalido {salvar símbolo inválido não grava arquivo} -setup {
    ::vs::reset
    set ::USERLIB [file join [::tcltest::temporaryDirectory] vimsch_userlib_bad]
    ::vs::open_symbol NOVO
    ::vs::set_meta name 1abc
} -body {
    string match "erro:*" [::vs::save_symbol]
} -cleanup {
    file delete -force $::USERLIB
    set ::USERLIB [file join [file home] .vimsch symbols]
} -result 1

tcltest::test symedit-open-symbol-redraw-nets {abrir símbolo com linhas fora do grid (R, C, GND) não trava ensure_nets} -setup {
    ::vs::reset
} -body {
    ::vs::open_symbol R
    ::vs::ensure_nets
    list $::SCREEN [llength [dict get $::DOC wires]]
} -result {symbol 6}
