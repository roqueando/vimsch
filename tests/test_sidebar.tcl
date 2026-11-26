proc def_symbol_for_test {} {
    ::vs::def_symbol TESTSYM {pins {{1 0 0}} lines {}}
}

tcltest::test sb-atalhos-unicos {cada símbolo com atalho usa uma letra, e nenhuma letra se repete} -body {
    set teclas {}
    foreach nome [dict keys $::DEF] {
        set k [::vs::side_key_of $nome]
        if {$k ne ""} { lappend teclas $k }
    }
    expr {[string length $teclas] > 0 && [llength $teclas] == [llength [lsort -unique $teclas]] \
        && [string length [join $teclas ""]] == [llength $teclas]}
} -result 1

tcltest::test sb-s-r-coloca-resistor {s r coloca um resistor no cursor e volta ao modo normal} -setup {
    ::vs::reset
} -body {
    th_keys sr
    list $::MODE [lmap id [dict keys [dict get $::DOC syms]] {dict get $::DOC syms $id type}]
} -result {N R}

tcltest::test sb-s-c-coloca-capacitor {s c coloca um capacitor} -setup {
    ::vs::reset
} -body {
    th_keys sc
    lmap id [dict keys [dict get $::DOC syms]] {dict get $::DOC syms $id type}
} -result C

tcltest::test sb-s-nome-com-enter {s com início do nome espera Enter e coloca o primeiro que casa} -setup {
    ::vs::reset
    def_symbol_for_test
} -body {
    th_keys {sTES}
    set antes [dict size [dict get $::DOC syms]]
    th_ret
    list $::MODE [dict size [dict get $::DOC syms]] [lmap id [dict keys [dict get $::DOC syms]] {dict get $::DOC syms $id type}]
} -cleanup {
    dict unset ::DEF TESTSYM
} -result {N 1 TESTSYM}

tcltest::test sb-esc-cancela {Esc dentro de s não coloca nada} -setup {
    ::vs::reset
} -body {
    th_keys s
    th_esc
    list $::MODE [dict size [dict get $::DOC syms]]
} -result {N 0}

tcltest::test sb-letra-inexistente {letra sem símbolo avisa e não coloca nada} -setup {
    ::vs::reset
} -body {
    th_keys sx
    list $::MODE [dict size [dict get $::DOC syms]] [string match "nenhum símbolo*" $::MSG]
} -result {B 0 1}

tcltest::test sb-alterna {B e :lib alternam a barra lateral} -setup {
    ::vs::reset
} -body {
    th_keys B
    set a $::SIDE
    ::vs::run_cmd lib
    list $a $::SIDE
} -result {1 0}

tcltest::test sb-clique-escolhe {clicar numa linha da barra escolhe o símbolo} -setup {
    ::vs::reset
    ::vs::run_cmd lib
    set i [lsearch -exact [::vs::side_names] OPAMP]
    set y [expr {$::SIDE_TOP + $i * $::SIDE_ROW + 5}]
} -body {
    ::vs::mouse_press 10 $y
    set ::PICK
} -result OPAMP

tcltest::test sb-clique-coloca {com um símbolo escolhido, clicar no esquemático coloca no ponto clicado} -setup {
    ::vs::reset
    ::vs::run_cmd lib
    ::vs::mouse_press 10 [expr {$::SIDE_TOP + [lsearch -exact [::vs::side_names] OPAMP] * $::SIDE_ROW + 5}]
} -body {
    ::vs::mouse_press [expr {240 + 300}] 320
    list $::PICK [lmap id [dict keys [dict get $::DOC syms]] {dict get $::DOC syms $id type}] \
        [dict get $::DOC syms [lindex [dict keys [dict get $::DOC syms]] 0] x]
} -result {OPAMP OPAMP -60}

tcltest::test sb-clique-direito-cancela {clique direito cancela a colocação} -setup {
    ::vs::reset
    ::vs::run_cmd lib
    ::vs::mouse_press 10 [expr {$::SIDE_TOP + 5}]
} -body {
    ::vs::mouse_b_press 500 300
    set ::PICK
} -result ""

tcltest::test sb-esc-cancela-colocacao {Esc cancela a colocação escolhida pela barra} -setup {
    ::vs::reset
    ::vs::run_cmd lib
    ::vs::mouse_press 10 [expr {$::SIDE_TOP + 5}]
} -body {
    th_esc
    set ::PICK
} -result ""

tcltest::test sb-coordenadas {com a barra aberta, pixel e esquemático continuam se convertendo de volta} -setup {
    ::vs::reset
    ::vs::run_cmd lib
} -body {
    ::vs::from_px [::vs::sx 40] [::vs::sy 0]
} -result {40 0}

tcltest::test sb-sem-barra-sem-deslocamento {sem a barra, as coordenadas não mudam} -setup {
    ::vs::reset
} -body {
    ::vs::from_px [::vs::sx 40] [::vs::sy 0]
} -result {40 0}
