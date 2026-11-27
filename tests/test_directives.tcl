tcltest::test dir-tran-linha {formulário de transitório gera .tran com passo e tempo final} -body {
    ::vs::dir_line [dict create tipo tran params [::vs::dir_defaults tran]]
} -result {.tran 10u 5m}

tcltest::test dir-tran-com-tmax {TMAX preenchido acrescenta TSTART e TMAX} -body {
    set p [::vs::dir_defaults tran]
    dict set p TMAX 1u
    ::vs::dir_line [dict create tipo tran params $p]
} -result {.tran 10u 5m 0 1u}

tcltest::test dir-op-linha {.op não tem campos} -body {
    ::vs::dir_line [dict create tipo op params {}]
} -result .op

tcltest::test dir-ac-linha {varredura AC gera .ac com VAR, pontos e faixa} -body {
    ::vs::dir_line [dict create tipo ac params [::vs::dir_defaults ac]]
} -result {.ac dec 10 10 100k}

tcltest::test dir-dc-linha {varredura DC gera .dc com a fonte e os limites} -body {
    ::vs::dir_line [dict create tipo dc params [::vs::dir_defaults dc]]
} -result {.dc V1 0 5 0.1}

tcltest::test dir-meas-max {medida MAX com janela gera .meas tran com FROM e TO} -body {
    set p [::vs::dir_defaults meas]
    dict set p NOME vmed
    dict set p OP AVG
    dict set p SINAL v(SQR_OUT)
    dict set p FROM 1m
    dict set p TO 5m
    ::vs::dir_line [dict create tipo meas params $p]
} -result {.meas tran vmed AVG v(SQR_OUT) FROM=1m TO=5m}

tcltest::test dir-meas-find {FIND usa AT e não aceita janela} -body {
    set p [::vs::dir_defaults meas]
    dict set p NOME vout
    dict set p OP FIND
    dict set p SINAL v(OUT)
    dict set p AT 2m
    ::vs::dir_line [dict create tipo meas params $p]
} -result {.meas tran vout FIND v(OUT) AT=2m}

tcltest::test dir-meas-find-sem-at {FIND sem AT é apontado como problema e não gera linha} -body {
    set p [::vs::dir_defaults meas]
    dict set p OP FIND
    list [::vs::dir_problem [dict create tipo meas params $p]] [::vs::dir_line [dict create tipo meas params $p]]
} -result {{FIND precisa de AT (instante, ex.: 2m)} {}}

tcltest::test dir-valor-invalido {valor sem número é recusado com o campo indicado} -body {
    set p [::vs::dir_defaults tran]
    dict set p TSTOP abc
    ::vs::dir_problem [dict create tipo tran params $p]
} -result {TSTOP precisa de um valor (ex.: 10u)}

tcltest::test dir-abre-com-sim-vazio {:sim sem texto abre o formulário, com .tran como tipo inicial} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "sim"
    list $::DIRMOPEN [dict get $::DIRM tipo]
} -result {1 tran}

tcltest::test dir-tipo-cicla {t troca o tipo na ordem op, tran, ac, dc, meas (a partir de tran)} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
} -body {
    set out {}
    for {set i 0} {$i < 5} {incr i} {
        ::vs::dir_cycle
        lappend out [dict get $::DIRM tipo]
    }
    set out
} -result {ac dc meas op tran}

tcltest::test dir-set-campo {:set TSTOP 2m troca o campo do formulário} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
} -body {
    ::vs::run_cmd "set TSTOP 2m"
    ::vs::dir_line $::DIRM
} -result {.tran 10u 2m}

tcltest::test dir-esc-grava {Esc grava a linha no esquemático e fecha} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
    ::vs::run_cmd "set TSTOP 2m"
} -body {
    th_esc
    list $::DIRMOPEN [::vs::sim_lines]
} -result {0 {{.tran 10u 2m}}}

tcltest::test dir-esc-incompleta-fica-aberta {Esc com campo inválido não grava e mantém o formulário} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
    ::vs::run_cmd "set TSTOP xx"
} -body {
    th_esc
    list $::DIRMOPEN [llength [::vs::sim_lines]] [string match "não guardada*" $::MSG]
} -result {1 0 1}

tcltest::test dir-q-cancela {q cancela sem gravar} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
} -body {
    th_keys q
    list $::DIRMOPEN [llength [::vs::sim_lines]]
} -result {0 0}

tcltest::test dir-bloqueia-comandos {com o formulário aberto, comandos do esquemático são recusados} -setup {
    ::vs::reset
    ::vs::run_cmd "sim"
} -body {
    ::vs::run_cmd "add R"
    list [dict size [dict get $::DOC syms]] [string match "indisponível*" $::MSG]
} -result {0 1}

tcltest::test dir-sim-texto-continua {:sim com texto ainda acrescenta a linha direto} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "sim .op"
    ::vs::sim_lines
} -result {.op}
