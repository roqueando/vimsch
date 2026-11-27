tcltest::test ops-rotacao-pinos {R gira o símbolo e os pinos acompanham} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    th_at 0 0
} -body {
    th_keys R
    ::vs::sym_pins [dict get $::DOC syms S1]
} -result {0 -40 0 40}

tcltest::test ops-espelho-atributo {F espelha o símbolo} -setup {
    ::vs::reset
    ::vs::add_sym C 0 0
    th_at 0 0
} -body {
    th_keys F
    dict get $::DOC syms S1 mir
} -result 1

tcltest::test ops-sym-at-rotacionado {clique acerta o corpo girado} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::transform_selection 0
} -body {
    list [::vs::sym_at 0 15] [::vs::sym_at 15 0]
} -result {S1 {}}

tcltest::test ops-estica-fio {mover um símbolo estica o fio ligado ao pino} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::sym_pos S1
    th_at 0 0
    ::vs::select_rect -10 -10 10 10
} -body {
    ::vs::move_step 0 10
    list [dict get $::DOC wires] [expr {[::vs::net_at 40 10] eq [::vs::net_at 40 100]}]
} -result {{{40 10 40 100}} 1}

tcltest::test ops-rotacao-mantem-conexao {girar um símbolo mantém a net do fio} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 0 0
    ::vs::select_rect -10 -10 10 10
} -body {
    ::vs::transform_selection 0
    expr {[::vs::net_at 0 40] eq [::vs::net_at 40 100]}
} -result 1

tcltest::test ops-mover-grupo {mover a seleção leva símbolos e fios selecionados juntos} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::select_rect -10 -10 50 110
} -body {
    ::vs::move_step 0 -10
    list [lsort [dict keys [dict get $::DOC syms]]] [::vs::sym_pos S1] [::vs::sym_pos S2] [dict get $::DOC wires] $::SELWIRES
} -result {{S1 S2} {0 -10} {0 90} {{40 -10 40 90}} {{40 -10 40 90}}}

tcltest::test ops-apagar-poda-ate-pino {apagar um símbolo remove o fio solto até o outro pino} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 0 0
} -body {
    th_keys x
    list [dict keys [dict get $::DOC syms]] [dict get $::DOC wires]
} -result {S2 {}}

tcltest::test ops-apagar-preserva-junção {apagar pára na junção que ainda tem conexões} -setup {
    th_two_resistors
    th_wire {{40 0 40 100} {-90 50 40 50}}
    th_at 0 0
} -body {
    th_keys x
    llength [dict get $::DOC wires]
} -result 2

tcltest::test ops-apagar-undo {desfazer um apagar restaura símbolo e fios} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    th_at 0 0
} -body {
    th_keys x
    th_keys u
    list [dict keys [dict get $::DOC syms]] [llength [dict get $::DOC wires]]
} -result {{S1 S2} 1}

tcltest::test ops-refazer {C-r refaz a última ação desfeita} -setup {
    ::vs::reset
} -body {
    th_keys r
    th_keys u
    ::vs::key_event C-r C-r
    dict size [dict get $::DOC syms]
} -result 1

tcltest::test ops-copiar-colar {y copia a seleção e p cola no cursor} -setup {
    th_two_resistors
    th_at 0 0
} -body {
    th_keys y
    th_at 200 0
    th_keys p
    list [dict size [dict get $::DOC syms]] [::vs::sym_pos S3] $::SELSYMS
} -result {3 {200 0} S3}

tcltest::test ops-visual-seleciona {v e hjkl selecionam o retângulo} -setup {
    th_two_resistors
    th_at -10 -10
} -body {
    th_keys v
    th_at 50 110
    th_keys l
    list $::MODE [llength $::SELSYMS]
} -result {V 2}

tcltest::test ops-visual-esc-limpa {Esc sai do modo visual e limpa a seleção} -setup {
    th_two_resistors
    th_at -10 -10
    th_keys v
    th_at 50 110
    th_keys l
} -body {
    th_esc
    list $::MODE [llength $::SELSYMS] [llength $::SELWIRES]
} -result {N 0 0}

tcltest::test ops-zoom {+ aumenta o zoom e - reduz} -setup {
    ::vs::reset
} -body {
    th_keys z
    th_keys +
    set up $::Z
    th_keys z
    th_keys -
    th_keys z
    th_keys -
    list $up $::Z
} -result {4 2}

tcltest::test ops-zoom-limite {zoom não passa dos limites} -setup {
    ::vs::reset
} -body {
    for {set i 0} {$i < 20} {incr i} { ::vs::zoom_by 1 }
    set ::Z
} -result 6

tcltest::test ops-pan {zh desloca a vista} -setup {
    ::vs::reset
} -body {
    th_keys zh
    set ::OX
} -result 540

tcltest::test ops-grid-toggle {a grade começa desligada e :grid a liga e desliga} -setup {
    ::vs::reset
    set ::GRIDVIS 0
} -body {
    set antes $::GRIDVIS
    th_keys :grid
    th_ret
    list $antes $::GRIDVIS
} -result {0 1}

tcltest::test ops-banda-mouse {arrastar em área vazia seleciona os itens dentro} -setup {
    th_two_resistors
} -body {
    lassign [th_px -30 -30] p1x p1y
    lassign [th_px 50 110] p2x p2y
    ::vs::mouse_press $p1x $p1y
    ::vs::mouse_drag $p2x $p2y
    ::vs::mouse_release
    llength $::SELSYMS
} -result 2

tcltest::test ops-arrastar-simbolo {arrastar um símbolo com o mouse move a seleção} -setup {
    th_two_resistors
} -body {
    lassign [th_px 0 0] p1x p1y
    lassign [th_px 0 10] p2x p2y
    ::vs::mouse_press $p1x $p1y
    ::vs::mouse_drag $p2x $p2y
    ::vs::mouse_release
    ::vs::sym_pos S1
} -result {0 10}

tcltest::test ops-copia-fios-selecionados {copiar fios selecionados e colar preserva a forma} -setup {
    th_two_resistors
    th_wire {{40 0 40 100}}
    ::vs::select_rect 30 -10 50 110
    ::vs::copy_selection
    th_at 200 0
} -body {
    ::vs::paste_clip
    lsort [dict get $::DOC wires]
} -result {{200 0 200 100} {40 0 40 100}}

tcltest::test ops-fit-mostra-tudo {:fit deixa todos os símbolos dentro da tela, mesmo longe da origem} -setup {
    ::vs::reset
    ::vs::add_sym R 1000 500
    ::vs::add_sym R -300 -200
} -body {
    ::vs::run_cmd fit
    set ok 1
    dict for {id d} [dict get $::DOC syms] {
        set px [::vs::sx [dict get $d x]]
        set py [::vs::sy [dict get $d y]]
        if {$px < 0 || $px > $::CW || $py < 0 || $py > $::CH} { set ok 0 }
    }
    list $ok [string match "vista*" $::MSG]
} -result {1 1}

tcltest::test ops-fit-zoom-maximo {:fit escolhe o maior zoom que ainda cabe} -setup {
    ::vs::reset
    ::vs::add_sym R 0 0
    ::vs::add_sym R 100 0
} -body {
    ::vs::run_cmd fit
    set ::Z
} -result 4
