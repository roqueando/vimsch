tcltest::test formato-gravado {arquivo novo grava a versão do formato} -setup {
    ::vs::reset
    th_place_r
    set path [file join [::tcltest::temporaryDirectory] vimsch_v2_test.vsch]
} -body {
    ::vs::save_doc $path
    set fh [open $path r]
    set text [read $fh]
    close $fh
    dict get $text version
} -cleanup {
    file delete -force $path
} -result 3

tcltest::test formato-migra-v1 {arquivo sem versão ganha referência, valor e campos padrão} -setup {
    ::vs::reset
    set path [file join [::tcltest::temporaryDirectory] vimsch_v1_test.vsch]
    set fh [open $path w]
    puts -nonewline $fh {syms {S1 {type R x 0 y 0}} wires {}}
    close $fh
} -body {
    ::vs::load_doc $path
    set d [dict get $::DOC syms S1]
    list [dict get $::DOC version] [dict get $d ref] [dict get $d props value] [dict get $d rot] [dict get $d mir]
} -cleanup {
    file delete -force $path
} -result {3 R1 1k 0 0}

tcltest::test formato-migra-netlist {netlist de um arquivo antigo é gerado normalmente} -setup {
    ::vs::reset
    set path [file join [::tcltest::temporaryDirectory] vimsch_v1_net.vsch]
    set fh [open $path w]
    puts -nonewline $fh {syms {S1 {type R x 0 y 0}} wires {}}
    close $fh
} -body {
    ::vs::load_doc $path
    expr {"R1 n1 n2 1k" in [split [::vs::netlist_text] \n]}
} -cleanup {
    file delete -force $path
} -result 1

tcltest::test formato-arquivo-invalido {arquivo corrompido não altera o documento} -setup {
    th_place_r
    set before $::DOC
    set path [file join [::tcltest::temporaryDirectory] vimsch_bad_test.vsch]
    set fh [open $path w]
    puts -nonewline $fh {syms {S1 {type R}}}
    close $fh
} -body {
    set msg [::vs::load_doc $path]
    list [string match "erro: arquivo inválido*" $msg] [expr {$::DOC eq $before}]
} -cleanup {
    file delete -force $path
} -result {1 1}

tcltest::test tela-troca-preserva {voltar à tela de esquemático recupera os símbolos} -setup {
    ::vs::reset
    th_place_r
} -body {
    th_keys ":symbol"
    th_ret
    set empty [dict size [dict get $::DOC syms]]
    th_keys ":schem"
    th_ret
    list $::SCREEN $empty [dict size [dict get $::DOC syms]]
} -result {schem 0 1}

tcltest::test tela-undo-separado {o desfazer de cada tela é independente} -setup {
    ::vs::reset
    th_place_r
} -body {
    th_keys ":symbol"
    th_ret
    th_place_r
    th_keys u
    th_keys ":schem"
    th_ret
    list $::SCREEN [llength $::UNDO] [dict size [dict get $::DOC syms]]
} -result {schem 1 1}

tcltest::test tela-titulo {a tela atual tem nome próprio} -setup {
    ::vs::reset
} -body {
    th_keys ":symbol"
    th_ret
    list [::vs::screen_title] $::SCREEN
} -result {símbolo symbol}

tcltest::test versao-comando {:version mostra a versão e o formato} -setup {
    ::vs::reset
} -body {
    th_keys ":version"
    th_ret
    list [string match "vimsch 0.3*" $::MSG] [string match "*formato 3*" $::MSG]
} -result {1 1}
