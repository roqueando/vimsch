tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]
set ::GENTMP /tmp/opencode/gen_test
file delete -force $::GENTMP

tcltest::test gen-cartao-senoide {senoide com os valores padrão vira SIN(...) no cartão} -body {
    ::vs::gen_card [dict create tipo SIN params [::vs::gen_defaults SIN]]
} -result {SIN(0 1 1k 0 0)}

tcltest::test gen-cartao-pulso {pulso com os valores padrão vira PULSE(...) no cartão} -body {
    ::vs::gen_card [dict create tipo PULSE params [::vs::gen_defaults PULSE]]
} -result {PULSE(0 1 0 1u 1u 500u 1m)}

tcltest::test gen-cartao-triangulo {triângulo vira PULSE com subida e descida iguais à metade do período} -body {
    ::vs::gen_card [dict create tipo TRI params [::vs::gen_defaults TRI]]
} -result {PULSE(0 1 0 0.0005 0.0005 0 0.001)}

tcltest::test gen-valor-prefixado {1k e 500u são lidos com o sufixo correto} -body {
    list [::vs::gen_num 1k] [::vs::gen_num 500u] [::vs::gen_num 2meg] [::vs::gen_num 3]
} -result {1000.0 0.0005 2000000.0 3.0}

tcltest::test gen-senoide-pico {senoide de 1 kHz vale a amplitude em um quarto de período} -body {
    set g [dict create tipo SIN params [::vs::gen_defaults SIN]]
    th_close [::vs::gen_at $g 0.00025] 1.0 1e-9
} -result 1

tcltest::test gen-triangulo-meio {triângulo vale 0,5 V nos instantes de subida e descida} -body {
    set g [dict create tipo TRI params [::vs::gen_defaults TRI]]
    list [th_close [::vs::gen_at $g 0.00025] 0.5 1e-9] [th_close [::vs::gen_at $g 0.00075] 0.5 1e-9]
} -result {1 1}

tcltest::test gen-netlist-fonte {um símbolo G com gerador definido vira fonte com a forma} -setup {
    ::vs::reset
    dict set ::DOC gens SIN1 [dict create tipo SIN params [::vs::gen_defaults SIN]]
    ::vs::add_sym G 0 0
    dict set ::DOC syms $::SEL props value SIN1
} -body {
    set n [::vs::netlist_text]
    regexp {V1 \S+ \S+ SIN\(0 1 1k 0 0\)} $n
} -result 1

tcltest::test gen-sem-definicao {gerador não definido vira DC 0 e aparece nos avisos} -setup {
    ::vs::reset
    ::vs::add_sym G 0 0
    dict set ::DOC syms $::SEL props value SIN9
} -body {
    set n [::vs::netlist_text]
    list [regexp {V1 .* DC 0} $n] [expr {"gerador SIN9 não definido (use :gen SIN9)" in [::vs::netlist_warnings]}]
} -result {1 1}

tcltest::test gen-modal-grava {o formulário grava forma e parâmetros ao fechar} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "gen G1"
    th_keys "j"
    th_keys "t"
    ::vs::gen_cmd_set "V1 0.5"
    th_esc
    list $::GENOPEN [dict get $::DOC gens G1 tipo] [dict get $::DOC gens G1 params V1]
} -result {0 PULSE 0.5}

tcltest::test gen-modal-bloqueia {com o formulário aberto, comandos do esquemático são recusados} -setup {
    ::vs::reset
    ::vs::run_cmd "gen G2"
} -body {
    ::vs::run_cmd "add R"
    list [dict size [dict get $::DOC syms]] [string match "indisponível*" $::MSG]
} -result {0 1}

tcltest::test gen-modal-mouse {com o formulário aberto, clique não coloca nada} -setup {
    ::vs::reset
    ::vs::run_cmd "gen G3"
} -body {
    ::vs::mouse_press 300 300
    dict size [dict get $::DOC syms]
} -result 0

tcltest::test gen-sidebar-s-G {s G coloca o gerador no cursor} -setup {
    ::vs::reset
} -body {
    th_keys sG
    lmap id [dict keys [dict get $::DOC syms]] { dict get $::DOC syms $id type }
} -result G

tcltest::test gen-migra-formato {documento sem gerador ganha o campo gens} -body {
    dict exists [::vs::migrate_doc {version 3 syms {} wires {} labels {} sim {} models {}}] gens
} -result 1

tcltest::test gen-ngspice-triangulo {o cartão do triângulo roda no ngspice e fica entre 0 e 1 V} -constraints ngspice -setup {
    file mkdir $::GENTMP
} -body {
    set cir [file join $::GENTMP tri.cir]
    set csv [file join $::GENTMP tri.csv]
    set card [::vs::gen_card [dict create tipo TRI params [::vs::gen_defaults TRI]]]
    set fh [open $cir w]
    puts $fh "* teste do triângulo\nV1 in 0 $card\nR1 in 0 1k\n.tran 10u 2m\n.control\nrun\nwrdata $csv v(in)\n.endc\n.end"
    close $fh
    catch {exec ngspice -b $cir >/dev/null 2>/dev/null}
    set vals {}
    set fh [open $csv r]
    while {[gets $fh linha] >= 0} { lappend vals [lindex $linha 1] }
    close $fh
    list [expr {[tcl::mathfunc::min {*}$vals] > -0.02}] [expr {[tcl::mathfunc::max {*}$vals] < 1.02}]
} -result {1 1}

tcltest::test gen-ref-unica-no-prefixo {fonte V e gerador G compartilham o prefixo V e não repetem a referência} -setup {
    ::vs::reset
    ::vs::add_sym V 0 0
    ::vs::add_sym G 100 0
} -body {
    set refs {}
    dict for {id d} [dict get $::DOC syms] { lappend refs [dict get $d ref] }
    lsort $refs
} -result {V1 V2}

tcltest::test gen-aviso-ref-repetida {duas fontes com a mesma referência geram aviso no netlist} -setup {
    ::vs::reset
    ::vs::add_sym V 0 0
    ::vs::add_sym G 100 0
    dict set ::DOC syms [lindex [dict keys [dict get $::DOC syms]] 1] ref V1
} -body {
    expr {[lsearch -glob [::vs::netlist_warnings] "referência V1 repetida*"] >= 0}
} -result 1

tcltest::test gen-val-depois-de-colocar {o :val logo após colocar o G vai para o G, não para uma seleção antiga} -setup {
    ::vs::reset
    ::vs::run_cmd "add V"
    set v [lindex [dict keys [dict get $::DOC syms]] 0]
    set ::SELSYMS [list $v]
    set ::CX 200
    set ::CY 0
    ::vs::run_cmd "add G"
} -body {
    ::vs::run_cmd "val SQR"
    set g [lindex [dict keys [dict get $::DOC syms]] 1]
    list [dict get $::DOC syms $v props value] [dict get $::DOC syms $g props value]
} -result {5 SQR}
