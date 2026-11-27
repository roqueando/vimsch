set ::SYMTMP /tmp/opencode/symtest
file mkdir $::SYMTMP

tcltest::test symbol-novo-vazio {:symbol sem nome abre a tela de símbolo vazia, mesmo depois de salvar um} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "symbol"
    dict set ::DOC pins {{1 0 0}}
    ::vs::run_cmd "schem"
    ::vs::run_cmd "symbol"
    list $::SCREEN [llength [::vs::doc_pins]] [dict get [::vs::doc_meta] name]
} -result {symbol 0 NOVO}

tcltest::test symbol-ja-aberta-nao-apaga {:symbol sem nome dentro da tela de símbolo não apaga o trabalho} -setup {
    ::vs::reset
    ::vs::run_cmd "symbol"
    dict set ::DOC pins {{1 0 0}}
} -body {
    ::vs::run_cmd "symbol"
    list [llength [::vs::doc_pins]] [string match "já está*" $::MSG]
} -result {1 1}

tcltest::test symbol-arquivo-abre {:symbol ARQUIVO.tcl abre o símbolo do arquivo direto} -setup {
    ::vs::reset
    file mkdir $::SYMTMP
    set fh [open [file join $::SYMTMP tst_sym.tcl] w]
    puts $fh {::vs::def_symbol TSTSYM {prefix T default {value 1} spice {@R @1 @2 @V} pins {{1 -40 0} {2 40 0}} lines {}}}
    close $fh
} -body {
    ::vs::run_cmd "symbol $::SYMTMP/tst_sym.tcl"
    list $::SCREEN [dict get [::vs::doc_meta] name] [llength [::vs::doc_pins]]
} -cleanup {
    dict unset ::DEF TSTSYM
} -result {symbol TSTSYM 2}

tcltest::test symbol-arquivo-inexistente {:symbol com arquivo que não existe avisa} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "symbol $::SYMTMP/nao_existe.tcl"
    string match "arquivo não encontrado*" $::MSG
} -result 1

tcltest::test schem-volta-preserva {:schem sem argumento volta ao esquemático como estava} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::run_cmd "symbol"
} -body {
    ::vs::run_cmd "schem"
    list $::SCREEN [dict size [dict get $::DOC syms]]
} -result {schem 1}

tcltest::test schem-arquivo-abre {:schem ARQUIVO.vsch abre o esquemático do arquivo} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::add_sym C 100 0
    set path [file join $::SYMTMP doc_teste.vsch]
    ::vs::save_doc $path
    ::vs::reset
    ::vs::run_cmd "symbol"
} -body {
    ::vs::run_cmd "schem $path"
    list $::SCREEN [dict size [dict get $::DOC syms]]
} -result {schem 2}

tcltest::test spice-formulario-preview {:spice mostra a linha SPICE de exemplo do template} -setup {
    ::vs::reset
    ::vs::run_cmd "symbol"
    dict set ::DOC pins {{1 -40 0} {2 40 0}}
    ::vs::run_cmd "meta prefix R"
    ::vs::run_cmd "meta valor 1k"
    ::vs::run_cmd "meta spice @R @1 @2 @V"
} -body {
    ::vs::run_cmd "spice"
    list $::SYMMOPEN [::vs::symm_preview]
} -result {1 {R1 n1 n2 1k}}

tcltest::test spice-formulario-bloqueia {com o formulário aberto, comandos do símbolo não rodam} -setup {
    ::vs::reset
    ::vs::run_cmd "symbol"
    ::vs::run_cmd "spice"
} -body {
    ::vs::run_cmd "pin 1"
    list [llength [::vs::doc_pins]] [string match "indisponível*" $::MSG]
} -result {0 1}

tcltest::test spice-formulario-x-limpa {x no campo spice limpa o template} -setup {
    ::vs::reset
    ::vs::run_cmd "symbol"
    ::vs::run_cmd "meta spice @R @1 @2 @V"
    ::vs::run_cmd "spice"
} -body {
    th_keys jjjj
    th_keys x
    dict get [::vs::doc_meta] spice
} -result {}

tcltest::test spice-formulario-esc-fecha {Esc fecha o formulário e mantém o símbolo} -setup {
    ::vs::reset
    ::vs::run_cmd "symbol"
    ::vs::run_cmd "spice"
} -body {
    th_esc
    list $::SYMMOPEN $::SCREEN
} -result {0 symbol}
