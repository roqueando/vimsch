tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]

# Biblioteca e pasta de simulação fora de ~ e do cwd: a suíte não escreve no projeto.
set ::MODELLIB [file join /tmp/opencode dm_lib]
set ::SIMDIR [file join /tmp/opencode dm_sim]
file delete -force $::MODELLIB
file delete -force $::SIMDIR

tcltest::test dm-catalogo {cada tipo tem parâmetros com nome, padrão, unidade e descrição} -body {
    set ruins {}
    foreach t {D NPN PNP NMOS PMOS} {
        if {![dict exists $::MTYPES $t]} { lappend ruins $t; continue }
        foreach p [dict get $::MTYPES $t params] {
            lassign $p n def un desc
            if {[llength $p] != 4 || ($def ne "" && ![::vs::model_value_ok $def])} { lappend ruins "$t $n" }
        }
    }
    set ruins
} -result {}

tcltest::test dm-cartao {o cartão tem só os parâmetros alterados, na ordem do catálogo} -body {
    ::vs::model_card QX NPN {BF 150 IS 1e-15}
} -result {.model QX NPN(IS=1e-15 BF=150)}

tcltest::test dm-cartao-ida-e-volta {um cartão lido de volta devolve os mesmos parâmetros} -body {
    dict get [::vs::model_parse [::vs::model_card QX NPN {IS 1e-15 BF 150}]] params BF
} -result 150

tcltest::test dm-valor {aceita números com sufixo SPICE e recusa texto} -body {
    list [::vs::model_value_ok abc] [::vs::model_value_ok 1.5k] [::vs::model_value_ok 2.5e-9]
} -result {0 1 1}

tcltest::test dm-formulario {:model abre a tela e :set grava o parâmetro} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "model QT NPN"
    ::vs::run_cmd "set BF 150"
    list $::MODELOPEN [dict get $::MODEL params BF]
} -result {1 150}

tcltest::test dm-nome-com-digito {nome de modelo pode começar com número, como 1N4148} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "model 1N4148 D"
    list $::MODELOPEN [::vs::model_name_ok "a b"]
} -result {1 0}

tcltest::test dm-valor-invalido {valor fora do formato é recusado com mensagem} -setup {
    ::vs::reset
    ::vs::run_cmd "model QT NPN"
} -body {
    ::vs::run_cmd "set BF abc"
    list [string match "valor inválido*" $::MSG] [dict exists $::MODEL params BF]
} -result {1 0}

tcltest::test dm-parametro-desconhecido {parâmetro que o tipo não tem é recusado} -setup {
    ::vs::reset
    ::vs::run_cmd "model QT NPN"
} -body {
    ::vs::run_cmd "set FOO 1"
    string match "parâmetro desconhecido*" $::MSG
} -result 1

tcltest::test dm-bloqueio-comando {na tela de modelo, comandos do esquemático são recusados} -setup {
    ::vs::reset
    ::vs::run_cmd "model QT NPN"
} -body {
    ::vs::run_cmd "add r"
    list [string match "indisponível*" $::MSG] [dict size [dict get $::DOC syms]]
} -result {1 0}

tcltest::test dm-schem-guarda {:schem guarda o modelo no esquemático} -setup {
    ::vs::reset
    ::vs::run_cmd "model QT NPN"
    ::vs::run_cmd "set BF 150"
} -body {
    ::vs::run_cmd "schem"
    list $::MODELOPEN [dict get $::DOC models QT type] [dict get $::DOC models QT params BF]
} -result {0 NPN 150}

tcltest::test dm-biblioteca {:w na tela de modelo grava na biblioteca e outro esquemático o reabre} -setup {
    ::vs::reset
    ::vs::run_cmd "model QS D"
    ::vs::run_cmd "set IS 2.5e-9"
} -body {
    ::vs::run_cmd "w"
    ::vs::reset
    ::vs::run_cmd "model QS"
    list [file exists [::vs::model_lib_path QS]] [dict get $::MODEL params IS] $::MODELOPEN
} -result {1 2.5e-9 1}

tcltest::test dm-netlist {o netlist traz o cartão do modelo usado pelo símbolo} -setup {
    ::vs::reset
    set id [::vs::add_sym D 0 0]
    dict set ::DOC syms $id props value QD
    ::vs::run_cmd "model QD D"
    ::vs::run_cmd "set IS 2.5e-9"
    ::vs::run_cmd "schem"
} -body {
    set net [::vs::netlist_text]
    list [string match "*.model QD D(IS=2.5e-9)*" $net] [regexp -line {^D1 \S+ \S+ QD$} $net]
} -result {1 1}

tcltest::test dm-aviso-modelo {símbolo com modelo não definido gera aviso} -setup {
    ::vs::reset
    ::vs::add_sym D 0 0
} -body {
    expr {[lsearch -glob [::vs::netlist_warnings] "modelo DMOD não definido*"] >= 0}
} -result 1

tcltest::test dm-migra-v3 {arquivo antigo ganha modelos e geradores vazios e a versão atual} -body {
    set d [::vs::migrate_doc {version 2 syms {} wires {} labels {} sim {}}]
    list [dict get $d version] [dict exists $d models] [dict exists $d gens]
} -result {4 1 1}

tcltest::test dm-modal-esc-guarda {Esc fecha o modal e guarda o modelo no esquemático} -setup {
    ::vs::reset
    ::vs::run_cmd "model QE NPN"
    ::vs::run_cmd "set BF 90"
} -body {
    th_esc
    list $::MODELOPEN [dict get $::DOC models QE params BF]
} -result {0 90}

tcltest::test dm-modal-mantem-esquema {o modal não troca o esquemático} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
} -body {
    ::vs::run_cmd "model QM NMOS"
    list $::MODELOPEN [dict size [dict get $::DOC syms]]
} -result {1 1}

tcltest::test dm-modal-nao-arrasta {clique sobre o modal não move o cursor nem muda o modo} -setup {
    ::vs::reset
    ::vs::run_cmd "model QC NMOS"
    set antes [list $::CX $::CY]
} -body {
    ::vs::mouse_press 480 320
    ::vs::mouse_drag 200 200
    ::vs::mouse_release
    list $::MODELOPEN $::MODE [expr {[list $::CX $::CY] eq $antes}]
} -result {1 N 1}

tcltest::test dm-grafico-dados {o teste guarda a curva para o gráfico} -constraints ngspice -setup {
    ::vs::reset
    ::vs::run_cmd "model QG NMOS"
    ::vs::run_cmd "set VTO 1"
    ::vs::run_cmd "set KP 100u"
} -body {
    ::vs::run_cmd "model test"
    list [dict get $::MTEST log] [expr {[llength [dict get $::MTEST pontos]] >= 200}] \
        [string match "tensão dreno*" [dict get $::MTEST xl]]
} -result {0 1 1}

tcltest::test dm-grafico-fecha {Esc fecha o gráfico do teste e deixa o modal aberto} -constraints ngspice -setup {
    ::vs::reset
    ::vs::run_cmd "model QG NMOS"
    ::vs::run_cmd "model test"
} -body {
    th_esc
    list $::MTEST $::MODELOPEN
} -result {{} 1}

tcltest::test dm-grafico-log-diodo {diodo: o gráfico usa escala log e a curva passa de 1 mA} -constraints ngspice -setup {
    ::vs::reset
    ::vs::run_cmd "model QG D"
    ::vs::run_cmd "set IS 1e-14"
} -body {
    ::vs::run_cmd "model test"
    set maior 0
    foreach {x y} [dict get $::MTEST pontos] { if {abs($y) >= 1e-3} { set maior 1 } }
    list [dict get $::MTEST log] $maior
} -result {1 1}

tcltest::test dm-diodo-ngspice {diodo: Vf a 1 mA bate com N*Vt*ln(I/IS)} -constraints ngspice -setup {
    ::vs::reset
    ::vs::run_cmd "model QT D"
    ::vs::run_cmd "set IS 1e-14"
} -body {
    ::vs::run_cmd "model test"
    regexp {Vf a 1 mA = ([0-9.]+) V} $::MSG -> vf
    set vt [expr {1.380649e-23 * 300.15 / 1.602176634e-19}]
    set esperado [expr {1 * $vt * log(1e-3 / 1e-14)}]
    expr {abs($vf - $esperado) < 0.003}
} -result 1

tcltest::test dm-nmos-ngspice {MOS nível 1 em saturação: Id = KP/2 * W/L * (Vgs - VTO)^2} -constraints ngspice -setup {
    ::vs::reset
    ::vs::run_cmd "model QN NMOS"
    ::vs::run_cmd "set VTO 1"
    ::vs::run_cmd "set KP 100u"
} -body {
    ::vs::run_cmd "model test"
    regexp {= ([0-9.eE+-]+) A} $::MSG -> id
    expr {abs($id - 2e-3) < 1e-4}
} -result 1

file delete -force $::MODELLIB
file delete -force $::SIMDIR
