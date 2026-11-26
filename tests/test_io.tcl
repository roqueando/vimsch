tcltest::test io-roundtrip {salvar e carregar preserva símbolos e fios} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    set path [file join [::tcltest::temporaryDirectory] vimsch_io_test.vsch]
} -body {
    set before $::DOC
    ::vs::save_doc $path
    ::vs::reset
    ::vs::load_doc $path
    expr {$::DOC eq $before}
} -cleanup {
    file delete -force $path
} -result 1

tcltest::test io-novo-id-apos-carregar {símbolos criados após carregar não reusam ids existentes} -setup {
    th_two_resistors
    set path [file join [::tcltest::temporaryDirectory] vimsch_id_test.vsch]
    ::vs::save_doc $path
    ::vs::reset
    ::vs::load_doc $path
} -body {
    set id [::vs::add_sym C 0 0]
    list $id [dict size [dict get $::DOC syms]]
} -cleanup {
    file delete -force $path
} -result {S3 3}

tcltest::test io-comando-w {:w salva o arquivo atual} -setup {
    th_two_resistors
    set path [file join [::tcltest::temporaryDirectory] vimsch_cmd_test.vsch]
    set ::FILE $path
} -body {
    th_keys :w
    th_ret
    list [file exists $path] [string match "salvo: *" $::MSG]
} -cleanup {
    file delete -force $path
} -result {1 1}

tcltest::test io-arquivo-inexistente {carregar arquivo inexistente não altera o documento} -setup {
    th_two_resistors
    set before $::DOC
} -body {
    set msg [::vs::load_doc /nao/existe/x.vsch]
    list [expr {$::DOC eq $before}] [string match "erro:*" $msg]
} -result {1 1}
