tcltest::test cmds-tabela-completa {cada comando tem uso, descrição e proc ex_ correspondente} -body {
    set ruins {}
    foreach e $::CMDS {
        lassign $e nome aliases uso desc
        if {$uso eq "" || $desc eq "" || ![string match ":*" $uso]} { lappend ruins "$nome: uso/desc" }
        if {[llength [info commands ::vs::ex_$nome]] == 0} { lappend ruins "$nome: sem proc" }
    }
    set ruins
} -result {}

tcltest::test cmds-nomes-unicos {nomes e aliases não se repetem} -body {
    set nomes {}
    foreach e $::CMDS { lappend nomes [lindex $e 0] {*}[lindex $e 1] }
    expr {[llength $nomes] == [llength [lsort -unique $nomes]]}
} -result 1

tcltest::test cmds-alias-q-bang {:q! usa o mesmo comando que :q} -setup {
    ::vs::reset
    set ::QUIT 0
} -body {
    ::vs::run_cmd "q!"
    set ::QUIT
} -result 1

tcltest::test cmds-desconhecido {comando fora da tabela mostra mensagem} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd "naoexiste"
    set ::MSG
} -result {comando desconhecido: naoexiste}

tcltest::test cmds-grid-alterna {:grid liga e desliga a grade} -setup {
    ::vs::reset
    set antes $::GRIDVIS
} -body {
    ::vs::run_cmd grid
    set depois $::GRIDVIS
    ::vs::run_cmd grid
    expr {$depois != $antes && $::GRIDVIS == $antes}
} -result 1
