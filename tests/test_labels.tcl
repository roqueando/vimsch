proc th_warn_texts {} {
    ::vs::ensure_nets
    set out {}
    foreach w $::WARNS { lappend out [lindex $w 0] }
    return $out
}

tcltest::test labels-nomeia-net {rótulo dá nome à net do fio} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label VIN 40 50
} -body {
    ::vs::net_at 40 0
} -result VIN

tcltest::test labels-mesmo-nome-une {nets separadas com o mesmo rótulo têm o mesmo nome} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-40 0 -40 100}}
    ::vs::add_label VIN 40 50
    ::vs::add_label VIN -40 50
} -body {
    ::vs::ensure_nets
    list [::vs::net_at 40 0] [::vs::net_at -40 100] [llength [dict get $::NETPTS VIN]]
} -result {VIN VIN 22}

tcltest::test labels-gnd-global {símbolos GND com nets separadas são a mesma net} -setup {
    ::vs::reset
    ::vs::add_sym GND 200 0
    ::vs::add_sym GND 300 0
} -body {
    list [::vs::net_at 200 0] [::vs::net_at 300 0]
} -result {GND GND}

tcltest::test labels-nome-automatico-evita-rotulo {nome automático não reusa nome de rótulo} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label n1 40 0
    th_wire {{-40 0 -40 100}}
} -body {
    expr {[::vs::net_at -40 0] ne "n1"}
} -result 1

tcltest::test labels-aviso-curto {dois rótulos diferentes na mesma net geram aviso de curto} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label VIN 40 0
    ::vs::add_label VOUT 40 100
} -body {
    llength [lsearch -all -glob [th_warn_texts] {curto*}]
} -result 1

tcltest::test labels-aviso-pino-solto {pino sem fio gera aviso de pino não conectado} -setup {
    th_two_resistors
} -body {
    expr {"pino não conectado: S1.1" in [th_warn_texts]}
} -result 1

tcltest::test labels-aviso-rotulo-solto {rótulo fora de fio gera aviso} -setup {
    th_two_resistors
    ::vs::add_label X 500 500
} -body {
    expr {"rótulo fora de fio: X" in [th_warn_texts]}
} -result 1

tcltest::test labels-busca-por-nome {busca pelo nome do rótulo leva ao fio} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label VIN 40 50
} -body {
    ::vs::search VIN
    llength $::HITS
} -result 11

tcltest::test labels-cmd-label {:label NOME rotula a net sob o cursor} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 40 50
} -body {
    th_keys ":label VIN"
    th_ret
    list [::vs::net_at 40 0] [llength [::vs::label_list]]
} -result {VIN 1}

tcltest::test labels-cmd-label-fora-de-fio {:label fora de fio não cria rótulo} -setup {
    th_two_resistors
    th_at 5 5
} -body {
    th_keys ":label VIN"
    th_ret
    list [llength [::vs::label_list]] $::MSG
} -result {0 {cursor fora de fio ou pino}}

tcltest::test labels-cmd-unlabel {:unlabel remove o rótulo sob o cursor} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label VIN 40 50
    th_at 40 50
} -body {
    th_keys ":unlabel"
    th_ret
    llength [::vs::label_list]
} -result 0

tcltest::test labels-cmd-gnd {:gnd adiciona símbolo GND no cursor} -setup {
    ::vs::reset
    th_at 100 100
} -body {
    th_keys ":gnd"
    th_ret
    list [dict get $::DOC syms S1 type] [::vs::sym_pos S1]
} -result {GND {100 100}}

tcltest::test labels-desfaz-rotulo {u desfaz a criação do rótulo} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 40 50
} -body {
    th_keys ":label VIN"
    th_ret
    th_keys u
    llength [::vs::label_list]
} -result 0

tcltest::test labels-busca-gnd {busca por GND encontra os pinos de alimentação} -setup {
    ::vs::reset
    ::vs::add_sym GND 200 0
} -body {
    ::vs::search GND
    set ::HITS
} -result {200,0}

tcltest::test labels-salva-carrega {rótulos sobrevivem a salvar e carregar} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::add_label VIN 40 50
    set path [file join [::tcltest::temporaryDirectory] vimsch_label_test.vsch]
} -body {
    ::vs::save_doc $path
    ::vs::reset
    ::vs::load_doc $path
    list [::vs::net_at 40 0] [llength [::vs::label_list]]
} -cleanup {
    file delete -force $path
} -result {VIN 1}

tcltest::test labels-comando-warn {:warn mostra os avisos na linha de status} -setup {
    th_two_resistors
} -body {
    th_keys ":warn"
    th_ret
    string match "*pino não conectado*" $::MSG
} -result 1

tcltest::test labels-pino-com-rotulo-conectado {pino com rótulo no ponto não gera aviso} -setup {
    th_two_resistors
    ::vs::add_label VIN -40 0
} -body {
    expr {"pino não conectado: S1.1" in [th_warn_texts]}
} -result 0

tcltest::test labels-pino-encostado-conectado {pinos no mesmo ponto (sem fio) não geram aviso} -setup {
    ::vs::reset
    ::vs::add_sym GND 0 0
    ::vs::add_sym R 40 0
} -body {
    expr {"pino não conectado: S2.1" in [th_warn_texts]}
} -result 0

