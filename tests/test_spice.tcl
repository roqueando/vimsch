tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]
set ::SIMDIR /tmp/opencode/vimsch_sim_test

proc th_place_v_r_c {} {
    ::vs::reset
    th_place_simple V 0 0 5
    th_place_simple R 100 -40 1k
    th_place_simple C 100 40 1u
    th_place_simple GND 0 40
    th_place_simple GND 60 40
    ::vs::add_label IN 0 -40
    ::vs::add_label IN 60 -40
    ::vs::add_label OUT 140 -40
    ::vs::add_label OUT 140 40
}

proc th_place_simple {type x y {value ""}} {
    set id [::vs::add_sym $type $x $y]
    if {$value ne ""} { dict set ::DOC syms $id props value $value }
}

proc th_raw_ascii {} {
    return "Title: t\nPlotname: Transient Analysis\nFlags: real\nNo. Variables: 2\nNo. Points: 3\nVariables:\n\t0\ttime\ttime\n\t1\tv(out)\tvoltage\nValues:\n0\t0.0\n\t0.0\n1\t1.0e-3\n\t1.0\n2\t2.0e-3\n\t2.0\n"
}


# Executa a simulação atual e espera o fim (o vwait processa o pipe).
proc th_sim {} {
    ::vs::sim_start
    if {$::SIMBUSY} { vwait ::SIMBUSY }
}

tcltest::test raw-ascii {leitura de raw ASCII: variáveis e valores} -body {
    set d [::vs::raw_parse [th_raw_ascii]]
    list [dict get $d vars] [dict get $d npoints] [lindex [dict get [dict get $d cols] v(out)] 2]
} -result {{time v(out)} 3 2.0}

tcltest::test raw-binary-sintetico {leitura de raw binário com doubles} -body {
    set d [::vs::raw_parse [th_raw_binary {0.0 0.0 1e-3 1.5 2e-3 3.0}]]
    list [dict get $d npoints] [dict get [dict get $d cols] v(out)]
} -result {3 {0.0 1.5 3.0}}

tcltest::test raw-binario-ngspice {raw binário real do ngspice: RC em t=1 ms ≈ 3,16 V} -constraints ngspice -setup {
    ::vs::reset
    th_place_v_r_c
    dict set ::DOC sim [list {.tran 10u 5m uic} {.ic v(OUT)=0} {.meas tran vt find v(OUT) at=1m}]
} -body {
    th_sim
    set times [::vs::sim_wave time]
    set volts [::vs::sim_wave v(OUT)]
    set best 0
    set bestd 1e9
    foreach t $times {
        set d [expr {abs($t - 1e-3)}]
        if {$d < $bestd} { set bestd $d; set best [lsearch -exact $times $t] }
    }
    expr {abs([lindex $volts $best] - 3.16) < 0.05 && [dict exists $::SIMRES vt]}
} -result 1

tcltest::test meas-parse {medidas .meas viram pares nome/valor} -body {
    set r [::vs::meas_parse "Some text\nvo               =  2.50000e+00\nvt = 3.1e0\nTotal time = 1.2\n"]
    list [dict get $r vo] [dict get $r vt] [dict exists $r Total]
} -result {2.50000e+00 3.1e0 0}

tcltest::test log-classifica {erros e avisos são classificados; linhas normais são ignoradas} -body {
    set e [::vs::log_entries "Warning: deprecated\nError: no such node\nlinha normal\nsingular matrix"]
    lmap x $e { lindex $x 0 }
} -result {aviso erro erro}

tcltest::test log-liga-net {mensagem que cita uma net aponta para a posição dela} -setup {
    th_two_resistors
    ::vs::add_label VIN 40 0
} -body {
    lindex [::vs::log_entries "Error: no such node VIN"] 0 2
} -result 40

tcltest::test log-liga-componente {mensagem que cita um componente aponta para o símbolo} -setup {
    th_two_resistors
} -body {
    lrange [lindex [::vs::log_entries "Error: problem with R2"] 0] 2 3
} -result {0 100}

tcltest::test log-sem-ligacao {mensagem sem net ou componente fica sem posição} -setup {
    th_two_resistors
} -body {
    lrange [lindex [::vs::log_entries "Error: something else"] 0] 2 3
} -result {{} {}}

tcltest::test sim-sem-diretiva {rodar sem diretiva de simulação é recusado} -setup {
    ::vs::reset
    th_place_r
} -body {
    ::vs::sim_start
    list $::SIMBUSY $::MSG
} -result {0 {defina uma diretiva de simulação com :sim}}

tcltest::test sim-comando-run {:run executa e mostra o resumo} -constraints ngspice -setup {
    ::vs::reset
    th_place_v_r_c
    dict set ::DOC sim [list {.tran 10u 5m uic} {.ic v(OUT)=0} {.meas tran vt find v(OUT) at=1m}]
} -body {
    th_keys ":run"
    th_ret
    vwait ::SIMBUSY
    string match "simulação: 1 medida(s)*, 0 erro(s)" $::MSG
} -result 1

tcltest::test sim-cancela-tempo {simulação longa é cancelada pelo tempo limite} -constraints ngspice -setup {
    ::vs::reset
    th_place_v_r_c
    dict set ::DOC sim [list {.tran 1n 1000s}]
    set ::SIMTIMEOUT 800
} -body {
    th_sim
    list $::SIMCANCEL $::MSG
} -cleanup {
    set ::SIMTIMEOUT 30000
} -result {1 {simulação cancelada}}

tcltest::test sim-cancela-esc {Esc cancela uma simulação em andamento} -constraints ngspice -setup {
    ::vs::reset
    th_place_v_r_c
    dict set ::DOC sim [list {.tran 1n 1000s}]
    ::vs::sim_start
} -body {
    th_esc
    vwait ::SIMBUSY
    list $::SIMCANCEL $::SIMBUSY
} -result {1 0}

file delete -force /tmp/opencode/vimsch_sim_test
