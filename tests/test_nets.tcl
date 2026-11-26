tcltest::test nets-pinos-separados {pinos sem fio ficam em nets distintas} -setup {
    th_two_resistors
} -body {
    expr {[::vs::net_at -40 0] ne [::vs::net_at 40 0]}
} -result 1

tcltest::test nets-fio-conecta {fio ligando dois pinos une as nets} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
} -body {
    expr {[::vs::net_at 40 0] eq [::vs::net_at 40 100]}
} -result 1

tcltest::test nets-t-junction-divide {ponta sobre fio divide o fio no ponto} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-90 50 40 50}}
} -body {
    llength [dict get $::DOC wires]
} -result 3

tcltest::test nets-t-junction-conecta {T-junção conecta a net do fio que termina} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-90 50 40 50}}
} -body {
    expr {[::vs::net_at -90 50] eq [::vs::net_at 40 0]}
} -result 1

tcltest::test nets-cruzamento-nao-conecta {fios que só se cruzam não se conectam} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-90 30 90 30}}
} -body {
    expr {[::vs::net_at 90 30] ne [::vs::net_at 40 0]}
} -result 1

tcltest::test nets-cruzamento-nao-divide {cruzamento não divide o fio vertical} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-90 30 90 30}}
} -body {
    llength [dict get $::DOC wires]
} -result 2

tcltest::test nets-busca-pino {busca por pino leva ao ponto do pino} -setup {
    th_two_resistors
} -body {
    ::vs::search S2.1
    list $::CX $::CY
} -result {-40 100}

tcltest::test nets-busca-net {busca por net lista todos os pontos dela} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
} -body {
    ::vs::search [::vs::net_at 40 0]
    llength $::HITS
} -result 11

tcltest::test nets-busca-inexistente {busca sem resultado mantém o cursor} -setup {
    th_two_resistors
    th_at 7 7
} -body {
    ::vs::search n99
    list $::CX $::CY $::MSG
} -result {7 7 {não encontrado: n99}}

tcltest::test nets-cache-evita-recalculo {nets não são recalculadas sem mudança no documento} -setup {
    th_two_resistors
    set ::calls 0
    rename ::vs::compute_nets ::vs::compute_nets_real
    proc ::vs::compute_nets {} {
        incr ::calls
        ::vs::compute_nets_real
    }
} -body {
    ::vs::ensure_nets
    ::vs::ensure_nets
    ::vs::net_at 0 0
    ::vs::ensure_nets
    set after_same $::calls
    ::vs::add_sym C 200 200
    ::vs::ensure_nets
    list $after_same $::calls
} -cleanup {
    rename ::vs::compute_nets {}
    rename ::vs::compute_nets_real ::vs::compute_nets
} -result {1 2}
