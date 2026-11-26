proc th_help_open_at {x y} {
    ::vs::reset
    set ::HELPOPEN 1
    set ::HX $x
    set ::HY $y
}

tcltest::test help-tecla-abre-fecha {? abre e fecha o painel de ajuda} -setup {
    ::vs::reset
} -body {
    th_keys ?
    set abriu $::HELPOPEN
    th_keys ?
    list $abriu $::HELPOPEN
} -result {1 0}

tcltest::test help-comando-filtra {:help TEXTO abre o painel filtrado por nome} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "help grid"
    list $::HELPOPEN [lmap e [::vs::help_entries] {lindex $e 0}]
} -result {1 grid}

tcltest::test help-filtro-descricao {o filtro também casa com a descrição} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "help alimenta"
    expr {"vdd" in [lmap e [::vs::help_entries] {lindex $e 0}]}
} -result 1

tcltest::test help-sem-filtro-lista-tudo {:help sem argumento lista comandos e símbolos} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd help
    expr {[llength [::vs::help_entries]] == [llength $::CMDS] + [dict size $::DEF]}
} -result 1

tcltest::test help-simbolo-por-nome {:help opamp mostra o símbolo com o nome usado em :add} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "help opamp"
    set e [lindex [::vs::help_entries] 0]
    list [lindex $e 0] [expr {[lindex $e 2] eq ":add OPAMP"}] [string match "*pinos*" [lindex $e 3]]
} -result {OPAMP 1 1}

tcltest::test help-simbolo-na-descricao {a pesquisa acha símbolos pela descrição} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "help diodo"
    expr {"D" in [lmap e [::vs::help_entries] {lindex $e 0}]}
} -result 1

tcltest::test help-simbolo-tipo-nao-pesquisado {o marcador de tipo não entra na pesquisa} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "help sym"
    expr {"R" in [lmap e [::vs::help_entries] {lindex $e 0}]}
} -result 0

tcltest::test help-hit {o ponto dentro do painel conta, fora não} -setup {
    th_help_open_at 100 100
} -body {
    list [::vs::help_hit 150 150] [::vs::help_hit 10 10]
} -result {1 0}

tcltest::test help-arrasta-cabecalho {arrastar o cabeçalho move o painel} -setup {
    th_help_open_at 100 100
} -body {
    ::vs::mouse_press 150 110
    ::vs::mouse_drag 250 210
    ::vs::mouse_release
    list $::HX $::HY
} -result {200 200}

tcltest::test help-arrasta-limite {o painel não sai da janela} -setup {
    th_help_open_at 100 100
} -body {
    ::vs::mouse_press 150 110
    ::vs::mouse_drag -500 -500
    ::vs::mouse_release
    list $::HX $::HY
} -result {0 0}

tcltest::test help-corpo-nao-age {clique no corpo do painel não move o cursor do esquemático} -setup {
    th_help_open_at 100 100
    set antes [list $::CX $::CY]
} -body {
    ::vs::mouse_press 300 300
    expr {[list $::CX $::CY] eq $antes}
} -result 1

tcltest::test help-roda-rola {roda do mouse sobre o painel rola o texto, não o zoom} -setup {
    th_help_open_at 100 100
} -body {
    ::vs::mouse_move 300 200
    ::vs::wheel_event -1
    list $::HSCROLL $::Z
} -result [list 40 [lindex $::ZOOMS $::ZI]]

tcltest::test keys-tabela-valida {cada tecla tem modo conhecido e descrição} -body {
    set ruins {}
    foreach e $::KEYS {
        lassign $e m k d
        if {[lsearch -exact {N V Z W M C S P B} $m] < 0 || $d eq ""} { lappend ruins "$m $k" }
    }
    set ruins
} -result {}

tcltest::test keys-agora-tecla {a seção agora mostra a descrição da última tecla} -setup {
    ::vs::reset
} -body {
    th_keys r
    expr {[string first resistor $::HNOW] >= 0}
} -result 1

tcltest::test keys-tecla-sem-descricao {tecla sem descrição deixa a seção agora vazia} -setup {
    ::vs::reset
} -body {
    th_keys r
    th_keys @
    set ::HNOW
} -result {}

tcltest::test keys-agora-comando {a seção agora mostra uso e descrição do comando executado} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "add r"
    expr {[string first ":add TIPO" $::HNOW] == 0 && [string first biblioteca $::HNOW] > 0}
} -result 1

tcltest::test keys-digitando-comando {na linha de comando, a seção lista os comandos que casam} -setup {
    ::vs::reset
} -body {
    th_keys {:gr}
    ::vs::help_now_text
} -result {casam: grid}

tcltest::test keys-digitando-argumento {com argumento digitado, mostra o comando} -setup {
    ::vs::reset
} -body {
    th_keys {:add r}
    expr {[string first biblioteca [::vs::help_now_text]] >= 0}
} -result 1

tcltest::test keys-comando-vazio {linha de comando vazia mostra a instrução} -setup {
    ::vs::reset
} -body {
    th_keys :
    ::vs::help_now_text
} -result {digite um comando e Enter para executar}

tcltest::test foco-tab-entra {Tab com o painel aberto foca a ajuda} -setup {
    th_help_open_at 100 100
} -body {
    ::vs::key_event Tab "\t"
    set ::HFOCUS
} -result 1

tcltest::test foco-tab-sem-painel {Tab com o painel fechado só avisa} -setup {
    ::vs::reset
} -body {
    ::vs::key_event Tab "\t"
    list $::HFOCUS [string match "ajuda fechada*" $::MSG]
} -result {0 1}

tcltest::test foco-jk-rola-sem-mover-cursor {j e k rolam o painel com foco, sem mover o cursor} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
    set antes [list $::CX $::CY]
} -body {
    th_keys j
    th_keys j
    th_keys k
    list $::HSCROLL [expr {[list $::CX $::CY] eq $antes}]
} -result {40 1}

tcltest::test foco-esc-volta-ao-editor {Esc com foco sai do painel, mas mantém o painel aberto} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
} -body {
    th_esc
    list $::HFOCUS $::HELPOPEN
} -result {0 1}

tcltest::test foco-pesquisa-enter-mantem {/ pesquisa dentro do painel; Enter mantém o filtro} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
} -body {
    th_keys {/gr}
    set durante [list $::HFOCUS $::HFILTER]
    th_ret
    lappend durante $::HFOCUS $::HFILTER
} -result {2 gr 1 gr}

tcltest::test foco-pesquisa-backspace {BackSpace apaga na pesquisa do painel} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
} -body {
    th_keys {/gx}
    ::vs::key_event BackSpace "\b"
    set ::HFILTER
} -result g

tcltest::test foco-barra-sem-foco-e-busca-do-editor {/ sem foco continua sendo busca do editor} -setup {
    ::vs::reset
} -body {
    th_keys /
    set ::MODE
} -result S

tcltest::test foco-clique-dentro-foca {clicar no corpo do painel dá o foco a ele} -setup {
    th_help_open_at 100 100
} -body {
    ::vs::mouse_press 300 300
    set ::HFOCUS
} -result 1

tcltest::test foco-clique-fora-solta {clicar fora do painel tira o foco} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
} -body {
    ::vs::mouse_press 10 10
    set ::HFOCUS
} -result 0

tcltest::test foco-fecha-com-interrogacao {? com o foco fecha o painel e devolve o foco} -setup {
    th_help_open_at 100 100
    ::vs::key_event Tab "\t"
} -body {
    th_keys ?
    list $::HELPOPEN $::HFOCUS
} -result {0 0}
