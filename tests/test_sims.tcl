tcltest::test sims-unsim-remove {:unsim remove a diretiva com o texto exato} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
    ::vs::run_cmd "sim .meas tran vmax MAX v(OUT)"
} -body {
    ::vs::run_cmd "unsim .tran 1u 1m"
    list [::vs::sim_lines] $::MSG
} -result {{{.meas tran vmax MAX v(OUT)}} {diretiva removida: .tran 1u 1m}}

tcltest::test sims-unsim-nao-achou {:unsim com texto que não existe deixa tudo como está} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
} -body {
    ::vs::run_cmd "unsim .tran 9u 9m"
    list [llength [::vs::sim_lines]] [string match "diretiva não encontrada*" $::MSG]
} -result {1 1}

tcltest::test sims-simset-troca {:simset N TEXTO troca a diretiva N} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
} -body {
    ::vs::run_cmd "simset 0 .tran 2u 2m"
    ::vs::sim_lines
} -result {{.tran 2u 2m}}

tcltest::test sims-popup-apaga {na janela, x apaga a diretiva escolhida} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
    ::vs::run_cmd "sim .op"
    ::vs::run_cmd "sims"
} -body {
    th_keys j
    th_keys x
    ::vs::sim_lines
} -result {{.tran 1u 1m}}

tcltest::test sims-popup-edita {na janela, Enter prepara :simset com a linha escolhida} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
    ::vs::run_cmd "sims"
} -body {
    th_ret
    list $::MODE $::CMD
} -result {C {simset 0 .tran 1u 1m}}

tcltest::test sims-popup-acrescenta {na janela, a abre a linha de comando para acrescentar} -setup {
    ::vs::reset
    ::vs::run_cmd "sims"
} -body {
    th_keys a
    list $::DIRMOPEN $::MODE
} -result {1 N}

tcltest::test sims-popup-esc-fecha {Esc fecha a janela e não limpa o esquemático} -setup {
    ::vs::reset
    ::vs::run_cmd "sim .tran 1u 1m"
    ::vs::run_cmd "sims"
} -body {
    th_esc
    list $::SIMEDITOPEN [llength [::vs::sim_lines]]
} -result {0 1}

tcltest::test sims-arrasta-cabecalho {arrastar o cabeçalho move a janela de diretivas} -setup {
    ::vs::reset
    ::vs::run_cmd "sims"
    set x0 $::SEX
} -body {
    ::vs::mouse_press [expr {$::SEX + 40}] [expr {$::SEY + 5}]
    ::vs::mouse_drag [expr {$::SEX + 80}] [expr {$::SEY + 25}]
    ::vs::mouse_release
    expr {$::SEX - $x0}
} -result 40
