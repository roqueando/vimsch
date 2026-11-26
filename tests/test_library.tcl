tcltest::test lib-carrega-tipos {a biblioteca define os tipos de componente} -body {
    set missing {}
    foreach t {R C L V I GND VDD OPAMP NMOS PMOS} {
        if {![dict exists $::DEF $t]} { lappend missing $t }
    }
    set missing
} -result {}

tcltest::test lib-pinos-nomeados {pinos têm nome na definição} -body {
    ::vs::pin_names [dict create type OPAMP]
} -result {+ - OUT}

tcltest::test lib-alimentacao {só GND e VDD são símbolos de alimentação} -body {
    list [::vs::is_power GND] [::vs::is_power VDD] [::vs::is_power R] [::vs::is_power OPAMP]
} -result {1 1 0 0}

tcltest::test lib-referencia-automatica {símbolos recebem referência com prefixo do tipo} -setup {
    ::vs::reset
} -body {
    ::vs::add_sym R 0 0
    ::vs::add_sym R 0 100
    ::vs::add_sym C 0 200
    list [dict get $::DOC syms S1 ref] [dict get $::DOC syms S2 ref] [dict get $::DOC syms S3 ref]
} -result {R1 R2 C1}

tcltest::test lib-referencia-nao-reusa {após apagar, a próxima referência continua a sequência} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::add_sym R 0 100
    dict unset ::DOC syms S1
} -body {
    ::vs::add_sym R 0 200
    dict get $::DOC syms S3 ref
} -result R3

tcltest::test lib-valor-padrao {símbolos nascem com o valor padrão do tipo} -setup {
    ::vs::reset
} -body {
    ::vs::add_sym C 0 0
    dict get $::DOC syms S1 props value
} -result 1u

tcltest::test lib-cmd-add {:add TIPO coloca o símbolo no cursor} -setup {
    ::vs::reset
    th_at 100 0
} -body {
    th_keys ":add opamp"
    th_ret
    list [dict get $::DOC syms S1 type] [::vs::sym_pos S1] [llength [::vs::pins_of S1]]
} -result {OPAMP {100 0} 6}

tcltest::test lib-cmd-add-desconhecido {:add com tipo inexistente mostra aviso} -setup {
    ::vs::reset
} -body {
    th_keys ":add xyz"
    th_ret
    list [dict size [dict get $::DOC syms]] $::MSG
} -result {0 {tipo desconhecido: xyz}}

tcltest::test lib-cmd-val {:val define o valor do símbolo sob o cursor} -setup {
    th_two_resistors
    th_at 0 0
} -body {
    th_keys ":val 10k"
    th_ret
    dict get $::DOC syms S1 props value
} -result 10k

tcltest::test lib-val-desfaz {u desfaz a alteração de valor} -setup {
    th_two_resistors
    th_at 0 0
    th_keys ":val 10k"
    th_ret
} -body {
    th_keys u
    dict get $::DOC syms S1 props value
} -result 1k

tcltest::test lib-legenda {a legenda mostra referência e valor} -setup {
    th_two_resistors
    th_at 0 0
    th_keys ":val 10k"
    th_ret
} -body {
    ::vs::sym_caption S1 [dict get $::DOC syms S1]
} -result {R1 10k}

tcltest::test lib-legenda-alimentacao {símbolos de alimentação mostram só o tipo} -setup {
    ::vs::reset
    ::vs::add_sym GND 0 0
} -body {
    ::vs::sym_caption S1 [dict get $::DOC syms S1]
} -result GND

tcltest::test lib-indutor-conecta {pinos do indutor entram no cálculo de nets} -setup {
    ::vs::reset
    ::vs::add_sym L 0 0
    ::vs::add_wire_segs {{40 0 80 0}}
} -body {
    expr {[::vs::net_at 40 0] eq [::vs::net_at 80 0]}
} -result 1

tcltest::test lib-cmd-val-undo-selecao {:val com seleção altera todos os símbolos selecionados} -setup {
    th_two_resistors
    ::vs::select_rect -10 -10 10 110
} -body {
    th_keys ":val 4k7"
    th_ret
    list [dict get $::DOC syms S1 props value] [dict get $::DOC syms S2 props value]
} -result {4k7 4k7}
