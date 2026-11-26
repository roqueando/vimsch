tcltest::test editor-adiciona-e-desfaz {r adiciona um resistor e u desfaz} -setup {
    ::vs::reset
} -body {
    th_keys r
    set added [dict size [dict get $::DOC syms]]
    th_keys u
    list $added [dict size [dict get $::DOC syms]]
} -result {1 0}

tcltest::test editor-movimento-hjkl {hjkl move o cursor em passos de grid} -setup {
    ::vs::reset
} -body {
    th_keys lj
    list $::CX $::CY
} -result {10 10}

tcltest::test editor-fio-teclado {fio pelo teclado com Enter conclui no pino} -setup {
    th_two_resistors
    th_at 40 0
    th_keys i
} -body {
    th_at 40 100
    th_ret
    list $::MODE [::vs::net_at 40 0] [::vs::net_at 40 100] [llength [dict get $::DOC wires]]
} -result {N n1 n1 1}

tcltest::test editor-fio-esc-termina {Esc encerra o fio em andamento e mantém os segmentos} -setup {
    th_two_resistors
    th_at 40 0
    th_keys i
} -body {
    th_at 40 -30
    th_ret
    th_esc
    list $::MODE [llength [dict get $::DOC wires]]
} -result {N 1}

tcltest::test editor-fio-pino-invalido {i fora de pino não inicia fio} -setup {
    th_two_resistors
    th_at 5 5
} -body {
    th_keys i
    list $::MODE $::MSG
} -result {N {cursor não está em um pino}}

tcltest::test editor-fio-mouse {cliques em pinos conectam dois resistores} -setup {
    th_two_resistors
} -body {
    lassign [th_px 40 0] px py
    ::vs::mouse_press $px $py
    set mode_after_start $::MODE
    lassign [th_px 40 100] px py
    ::vs::mouse_press $px $py
    list $mode_after_start $::MODE [::vs::net_at 40 0] [::vs::net_at 40 100]
} -result {W N n1 n1}

tcltest::test editor-mover-enter {m move o símbolo e Enter confirma} -setup {
    th_two_resistors
    th_at 0 0
} -body {
    th_keys m
    th_keys l
    th_ret
    list $::MODE [::vs::sym_pos S1]
} -result {N {10 0}}

tcltest::test editor-mover-esc-desfaz {Esc cancela o movimento e volta à posição original} -setup {
    th_two_resistors
    th_at 0 0
} -body {
    th_keys m
    th_keys ll
    th_esc
    list $::MODE [::vs::sym_pos S1]
} -result {N {0 0}}

tcltest::test editor-mover-normaliza {confirmar movimento divide fios onde pinos caem} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 0 0
} -body {
    th_keys m
    th_keys j
    th_at 0 50
    ::vs::move_sym S1 0 50
    th_ret
    llength [dict get $::DOC wires]
} -result 2

tcltest::test editor-comando-q {:q marca o programa para sair} -setup {
    ::vs::reset
} -body {
    th_keys :q
    th_ret
    set ::QUIT
} -result 1

tcltest::test editor-comando-desconhecido {comando inexistente mostra mensagem} -setup {
    ::vs::reset
} -body {
    th_keys :zz
    th_ret
    set ::MSG
} -result {comando desconhecido: zz}

tcltest::test editor-busca-teclado {/ busca por nome de pino e leva o cursor até ele} -setup {
    th_two_resistors
} -body {
    th_keys /S2.1
    th_ret
    list $::MODE $::CX $::CY
} -result {N -40 100}

tcltest::test editor-busca-net-asterisco {* procura a net sob o cursor} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 40 0
} -body {
    th_keys *
    llength $::HITS
} -result 11

tcltest::test editor-n-percorre {n avança entre os resultados da busca} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 40 0
    th_keys *
} -body {
    th_keys n
    list $::HIDX $::CX $::CY
} -result {1 40 10}

tcltest::test editor-undo-fio {desfazer reverte o fio concluído} -setup {
    th_two_resistors
    th_at 40 0
    th_keys i
} -body {
    th_at 40 100
    th_ret
    th_keys u
    llength [dict get $::DOC wires]
} -result 0
