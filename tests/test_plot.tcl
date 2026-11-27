tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]
set ::PLOTTMP /tmp/opencode/plot_test
set ::SIMDIR /tmp/opencode/vimsch_sim_test

# Grava um .raw binário (tempo, valor) e devolve o caminho.
proc th_write_raw {name vals} {
    file mkdir $::PLOTTMP
    set path [file join $::PLOTTMP $name]
    set fh [open $path wb]
    puts -nonewline $fh [th_raw_binary $vals]
    close $fh
    return $path
}

# Gráfico com dados já carregados de um .raw sintético de 1000 pontos (v = índice).
proc th_plot_with_data {} {
    set vals {}
    for {set i 0} {$i < 1000} {incr i} { lappend vals $i $i }
    set path [th_write_raw ramp.raw $vals]
    ::vs::reset
    set ::FILE [file join $::PLOTTMP plot.vsch]
    ::vs::plot_add 0 0
    set p [lindex [::vs::plot_list] 0]
    dict set p data $path
    ::vs::plot_set_at 0 $p
    return $path
}

tcltest::test plot-adiciona {:plot cria um gráfico no cursor} -setup {
    ::vs::reset
    th_at 100 100
} -body {
    th_keys ":plot"
    th_ret
    set p [lindex [::vs::plot_list] 0]
    list [llength [::vs::plot_list]] [dict get $p x] [dict get $p y] [dict get $p w]
} -result {1 100 100 300}

tcltest::test plot-acerto {um ponto dentro do gráfico o acerta, um fora não} -setup {
    ::vs::reset
    ::vs::plot_add 0 0
} -body {
    list [::vs::plot_at 150 90] [::vs::plot_at -5 -5]
} -result {0 -1}

tcltest::test plot-remove {:unplot remove o gráfico sob o cursor} -setup {
    ::vs::reset
    ::vs::plot_add 0 0
    th_at 50 50
} -body {
    th_keys ":unplot"
    th_ret
    llength [::vs::plot_list]
} -result 0

tcltest::test plot-trace-sem-dados {:trace aceita um sinal antes de haver dados} -setup {
    ::vs::reset
    ::vs::plot_add 0 0
    th_at 50 50
} -body {
    th_keys ":trace v(OUT)"
    th_ret
    list [dict get [lindex [::vs::plot_list] 0] traces] $::MSG
} -result {v(OUT) {traços: v(OUT)}}

tcltest::test plot-trace-adiciona {:trace adiciona traços quando há dados} -setup {
    th_plot_with_data
    th_at 50 50
} -body {
    th_keys ":trace v(out)"
    th_ret
    dict get [lindex [::vs::plot_list] 0] traces
} -result {v(out)}

tcltest::test plot-decimacao {faixas guardam o mínimo e o máximo de cada região} -setup {
    th_plot_with_data
} -body {
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(out)}
    set b [::vs::plot_buckets $p v(out) 10]
    list [llength $b] [lindex $b 0 1] [lindex $b 0 2]
} -result {10 0.0 99.0}

tcltest::test plot-modo-db {modo dB dá 20 log10 da magnitude} -body {
    set db [::vs::trace_value {3.0 4.0} db]
    list [expr {abs($db - 13.9794) < 0.0001}] [::vs::trace_value {3.0 4.0} lin]
} -result {1 5.0}

tcltest::test plot-modo-fase {modo fase dá o ângulo em graus} -body {
    expr {abs([::vs::trace_value {0.0 1.0} phase] - 90.0) < 1e-9}
} -result 1

tcltest::test plot-xlim-xfit {:xlim fixa a janela e :xfit volta à faixa completa} -setup {
    th_plot_with_data
    th_at 50 50
} -body {
    th_keys ":xlim 100 200"
    th_ret
    set a [dict get [lindex [::vs::plot_list] 0] xr]
    th_keys ":xfit"
    th_ret
    list $a [dict get [lindex [::vs::plot_list] 0] xr]
} -result {{100 200} {}}

tcltest::test plot-zoom-roda {rodar o mouse aproxima o eixo X} -setup {
    th_plot_with_data
    th_at 50 50
} -body {
    set before [::vs::plot_xrange [lindex [::vs::plot_list] 0]]
    ::vs::plot_zoom 0 500 1
    set after [::vs::plot_xrange [lindex [::vs::plot_list] 0]]
    list [expr {[lindex $after 1] - [lindex $after 0] < [lindex $before 1] - [lindex $before 0]}] \
         [expr {[lindex $after 0] <= 500 && 500 <= [lindex $after 1]}]
} -result {1 1}

tcltest::test plot-zoom-limite {muitos giros para dentro param no zoom máximo, não zeram a faixa} -setup {
    th_plot_with_data
} -body {
    for {set k 0} {$k < 500} {incr k} { ::vs::plot_zoom 0 500 1 }
    lassign [::vs::plot_xrange [lindex [::vs::plot_list] 0]] a b
    expr {$b - $a >= 999 * 0.005 * 0.999}
} -result 1

tcltest::test plot-zoom-afasta-alem {giros para fora passam da faixa dos dados, até 4 vezes} -setup {
    th_plot_with_data
} -body {
    for {set k 0} {$k < 500} {incr k} { ::vs::plot_zoom 0 500 -1 }
    lassign [::vs::plot_xrange [lindex [::vs::plot_list] 0]] a b
    expr {$b - $a <= 999 * 4.0 * 1.001 && $b - $a > 999}
} -result 1

tcltest::test plot-zoom-ponto-fixo {o ponto sob o ponteiro não se move no zoom} -setup {
    th_plot_with_data
} -body {
    set p [lindex [::vs::plot_list] 0]
    set r0 [expr {(400.0 - [lindex [::vs::plot_xrange $p] 0]) / ([lindex [::vs::plot_xrange $p] 1] - [lindex [::vs::plot_xrange $p] 0])}]
    ::vs::plot_zoom 0 400 1
    set p [lindex [::vs::plot_list] 0]
    lassign [::vs::plot_xrange $p] a b
    expr {abs((400.0 - $a) / ($b - $a) - $r0) < 1e-9}
} -result 1

tcltest::test plot-zoom-passo-suave {um giro muda a faixa em 10%, não mais} -setup {
    th_plot_with_data
} -body {
    lassign [::vs::plot_xrange [lindex [::vs::plot_list] 0]] a0 b0
    ::vs::plot_zoom 0 500 1
    lassign [::vs::plot_xrange [lindex [::vs::plot_list] 0]] a1 b1
    expr {abs(($b1 - $a1) / ($b0 - $a0) - 0.9) < 1e-9}
} -result 1

tcltest::test plot-cursor-leitura {cursor A lê o valor do traço no ponto mais próximo} -setup {
    th_plot_with_data
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(out)}
    ::vs::plot_set_at 0 $p
    ::vs::set_cursor 0 A 500
    ::vs::set_cursor 0 B 700
} -body {
    ::vs::plot_readout 0
} -result {A time=500  v(out)=500  B time=700  dX=200}

tcltest::test plot-csv {exportação CSV tem cabeçalho e uma linha por ponto} -setup {
    th_plot_with_data
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(out)}
} -body {
    set lines [split [string trim [::vs::plot_csv $p]] \n]
    list [lindex $lines 0] [llength $lines] [lindex $lines 1]
} -result {time,v(out) 1001 0.0,0.0}

tcltest::test plot-desatualizado {gráfico fica desatualizado quando o circuito muda} -setup {
    ::vs::reset
    ::vs::plot_add 0 0
    th_place_r
    set p [lindex [::vs::plot_list] 0]
    dict set p stamp [::vs::doc_stamp]
    ::vs::plot_set_at 0 $p
} -body {
    set fresh [::vs::plot_outdated [lindex [::vs::plot_list] 0]]
    ::vs::add_sym C 200 0
    list $fresh [::vs::plot_outdated [lindex [::vs::plot_list] 0]]
} -result {0 1}

tcltest::test plot-modo-comando {:mode db altera o modo do gráfico} -setup {
    ::vs::reset
    ::vs::plot_add 0 0
    th_at 50 50
} -body {
    th_keys ":mode db"
    th_ret
    dict get [lindex [::vs::plot_list] 0] mode
} -result db

tcltest::test plot-csv-comando {:csv grava o arquivo do gráfico} -setup {
    th_plot_with_data
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(out)}
    ::vs::plot_set_at 0 $p
    th_at 50 50
    set path [file join $::PLOTTMP out.csv]
} -body {
    th_keys ":csv $path"
    th_ret
    list [file exists $path] [string match "csv:*" $::MSG]
} -cleanup {
    file delete -force $path
} -result {1 1}

tcltest::test plot-gráfico-fora-do-esquematico {gráficos são recusados na tela de símbolo} -setup {
    ::vs::reset
    ::vs::switch_screen symbol
} -body {
    th_keys ":plot"
    th_ret
    list [llength [::vs::plot_list]] $::MSG
} -result {0 {gráficos ficam no esquemático (use :schem)}}

tcltest::test plot-simulacao-completa {simulação real: o gráfico recebe os dados e fica atualizado} -constraints ngspice -setup {
    ::vs::reset
    set ::FILE [file join $::PLOTTMP rc.vsch]
    file mkdir $::PLOTTMP
    ::vs::add_sym V 0 0
    dict set ::DOC syms S1 props value 5
    ::vs::add_sym R 100 -40
    dict set ::DOC syms S2 props value 1k
    ::vs::add_sym C 100 40
    dict set ::DOC syms S3 props value 1u
    ::vs::add_sym GND 0 40
    ::vs::add_sym GND 60 40
    ::vs::add_label IN 0 -40
    ::vs::add_label IN 60 -40
    ::vs::add_label OUT 140 -40
    ::vs::add_label OUT 140 40
    dict set ::DOC sim [list {.tran 10u 5m uic} {.ic v(OUT)=0} {.meas tran vt find v(OUT) at=1m}]
    ::vs::plot_add 0 200
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(out)}
    ::vs::plot_set_at 0 $p
} -body {
    ::vs::sim_start
    if {$::SIMBUSY} { vwait ::SIMBUSY }
    set p [lindex [::vs::plot_list] 0]
    set end [::vs::plot_value_at $p v(out) 510]
    set mid [::vs::plot_nearest $p 1e-3]
    list [file exists [::vs::plot_data_path [dict get $p data]]] [::vs::plot_outdated $p] \
         [expr {abs([::vs::plot_value_at $p v(out) $mid] - 3.16) < 0.05}] \
         [expr {$end > 4.9}] [file pathtype [dict get $p data]]
} -cleanup {
    file delete -force $::PLOTTMP
} -result {1 0 1 1 relative}

file delete -force /tmp/opencode/vimsch_sim_test

tcltest::test plot-move-cabecalho {arrastar o cabeçalho move o gráfico pelo deslocamento do cursor} -setup {
    ::vs::reset
    ::vs::plot_add 100 100
} -body {
    ::vs::mouse_press [::vs::sx 110] [::vs::sy 100]
    ::vs::mouse_drag [::vs::sx 140] [::vs::sy 100]
    ::vs::mouse_release
    set p [lindex [::vs::plot_list] 0]
    list [dict get $p x] [dict get $p y]
} -result {130 100}

tcltest::test plot-redimensiona-canto {arrastar o canto inferior direito muda a largura e a altura} -setup {
    ::vs::reset
    ::vs::plot_add 100 100
} -body {
    ::vs::mouse_press [::vs::sx 400] [::vs::sy 280]
    ::vs::mouse_drag [::vs::sx 440] [::vs::sy 300]
    ::vs::mouse_release
    set p [lindex [::vs::plot_list] 0]
    list [dict get $p w] [dict get $p h]
} -result {340 200}

tcltest::test plot-nao-passa-do-minimo {redimensionar não deixa o gráfico menor que a área mínima} -setup {
    ::vs::reset
    ::vs::plot_add 100 100
} -body {
    ::vs::mouse_press [::vs::sx 400] [::vs::sy 280]
    ::vs::mouse_drag [::vs::sx 100] [::vs::sy 100]
    ::vs::mouse_release
    set p [lindex [::vs::plot_list] 0]
    expr {[dict get $p w] >= [lindex [::vs::plot_min_size] 0] && [dict get $p h] >= [lindex [::vs::plot_min_size] 1]}
} -result 1

tcltest::test plot-margens-em-pixel {as margens têm o mesmo tamanho em pixel em qualquer zoom} -setup {
    ::vs::reset
    ::vs::plot_add 100 100
} -body {
    set p [lindex [::vs::plot_list] 0]
    set out {}
    foreach z {1 6} {
        set ::Z $z
        lassign [::vs::plot_inner $p] ax0 ay0 ax1 ay1
        lappend out [expr {round(($ax0 - 100) * $z)}] [expr {round(($ay0 - 100) * $z)}]
    }
    set ::Z 3
    set out
} -result {72 36 72 36}

tcltest::test plot-ida-e-volta {a conversão de X vai e volta pela área útil em qualquer zoom} -setup {
    ::vs::reset
    ::vs::plot_add 100 100
    dict set ::PLOTCUR 0A 0
} -body {
    set p [lindex [::vs::plot_list] 0]
    set ok 1
    foreach z {1 3 6} {
        set ::Z $z
        set v [::vs::plot_x_of_sch $p [::vs::plot_sx_of $p 0.5]]
        if {abs($v - 0.5) > 1e-9} { set ok 0 }
    }
    set ::Z 3
    set ok
} -result 1

tcltest::test plot-sinal-inexistente-readout {traço sem dados no .raw aparece como "-" no readout, sem erro} -setup {
    th_plot_with_data
    ::vs::plot_cmd_trace {v(nao_existe)}
} -body {
    set p [lindex [::vs::plot_list] 0]
    dict set p traces {v(nao_existe)}
    ::vs::plot_set_at 0 $p
    ::vs::set_cursor 0 A 0.5
    string match "*v(nao_existe)=-*" [::vs::plot_readout 0]
} -result 1

tcltest::test plot-trace-avisa-nome-errado {:trace com nome que não existe no .raw avisa e não adiciona} -setup {
    th_plot_with_data
} -body {
    ::vs::plot_cmd_trace {v(nao_existe)}
    list [dict get [lindex [::vs::plot_list] 0] traces] [string match "sinal inexistente*" $::MSG]
} -result {{} 1}

tcltest::test plot-pixel-ida-volta {o pixel do ponteiro volta ao mesmo valor X, sem arredondar no grid} -setup {
    th_plot_with_data
    set ::Z 3
    set ::OX 480
    set ::OY 320
} -body {
    set p [lindex [::vs::plot_list] 0]
    set px [::vs::sx [::vs::plot_sx_of $p 437.3]]
    expr {abs([::vs::plot_x_of_px $p $px] - 437.3) < 1e-6}
} -result 1
