# Medição de desempenho (não faz parte da suíte): tclsh tests/bench.tcl
# Mede: nets de um esquemático grande, simulação com ~100 mil pontos e decimação do gráfico.
set here [file dirname [file normalize [info script]]]
foreach f {model geom nets ops editor netlist symedit devmodels gen directives spice plot render} {
    source [file join $here .. lib $f.tcl]
}
source [file join $here helpers.tcl]

proc bench {label script} {
    set us [lindex [time {uplevel 1 $script}] 0]
    puts [format "%-44s %10.1f ms" $label [expr {$us / 1000.0}]]
}

puts "== esquemático grande (500 resistores em grade, 500 fios)"
::vs::reset
for {set j 0} {$j < 20} {incr j} {
    for {set i 0} {$i < 25} {incr i} {
        ::vs::add_sym R [expr {$i * 100}] [expr {$j * 100}]
    }
}
set segs {}
for {set j 0} {$j < 20} {incr j} {
    for {set i 0} {$i < 24} {incr i} {
        lappend segs [list [expr {$i*100 + 40}] [expr {$j*100}] [expr {$i*100 + 60}] [expr {$j*100}]]
    }
}
::vs::set_wires $segs
bench "normalize_wires" {::vs::normalize_wires}
bench "compute_nets (primeiro cálculo)" {::vs::ensure_nets}
bench "compute_nets (cache, sem mudança)" {::vs::ensure_nets}
bench "netlist_text" {::vs::netlist_text}

puts "== simulação com ~100 mil pontos (RC, passo de 1 us, 100 ms)"
::vs::reset
set ::FILE [file join [file home] .vimsch bench esq.vsch]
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
dict set ::DOC sim [list {.tran 1u 100m 0 1u uic} {.ic v(OUT)=0}]
::vs::plot_add 0 200
set p [lindex [::vs::plot_list] 0]
dict set p traces {v(out)}
::vs::plot_set_at 0 $p

set t0 [clock milliseconds]
::vs::sim_start
while {$::SIMBUSY} { vwait ::SIMBUSY }
puts [format "%-44s %10.1f ms" "ngspice + leitura do .raw" [expr {[clock milliseconds] - $t0}]]
set p [lindex [::vs::plot_list] 0]
puts "pontos: [dict get [::vs::plot_raw [dict get $p data]] npoints]"
bench "plot_buckets (600 faixas, primeira vez)" {::vs::plot_buckets $p v(out) 600}
bench "plot_buckets (cache)" {::vs::plot_buckets $p v(out) 600}

file delete -force [file join [file home] .vimsch bench]
