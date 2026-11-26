tcltest::test log-alterna {:log abre e fecha a janela do log} -setup {
    ::vs::reset
} -body {
    ::vs::run_cmd log
    set a $::LOGOPEN
    ::vs::run_cmd log
    list $a $::LOGOPEN
} -result {1 0}

tcltest::test log-classifica {erros, avisos e linhas comuns recebem níveis diferentes} -setup {
    ::vs::reset
    set ::SIMOUT "Note: começo\nWarning: gmin stepping em uso\nError: incomplete netlist\n\nNo. of Data Rows : 3\n"
} -body {
    set niveis {}
    foreach l [::vs::log_lines] { lappend niveis [lindex $l 0] }
    set niveis
} -result {info aviso erro info}

tcltest::test log-arrasta-cabecalho {arrastar o cabeçalho do log move a janela} -setup {
    ::vs::reset
    ::vs::log_toggle
    set x0 $::LX
    set y0 $::LY
} -body {
    ::vs::mouse_press [expr {$::LX + 50}] [expr {$::LY + 5}]
    ::vs::mouse_drag [expr {$::LX + 90}] [expr {$::LY + 45}]
    ::vs::mouse_release
    list [expr {$::LX - $x0}] [expr {$::LY - $y0}]
} -result {40 40}

tcltest::test janelas-maximizado {janelas móveis podem ir até a borda de uma área maior} -setup {
    ::vs::reset
    ::vs::log_toggle
    ::vs::resize_view 1600 1000
} -body {
    ::vs::log_press [expr {$::LX + 50}] [expr {$::LY + 5}]
    ::vs::log_drag 1500 900
    ::vs::mouse_release
    list $::LX $::LY
} -cleanup {
    ::vs::resize_view 960 640
} -result [list [expr {1600 - 680}] [expr {1000 - 380}]]

tcltest::test janelas-area-menor {ao diminuir a área, as janelas são puxadas para dentro} -setup {
    ::vs::reset
    ::vs::log_toggle
    ::vs::log_drag 900 600
    ::vs::resize_view 800 300
} -body {
    list $::LX $::LY
} -cleanup {
    ::vs::resize_view 960 640
} -result [list [expr {800 - 680}] 0]

tcltest::test log-clique-fora {clique fora da janela do log não é consumido por ela} -setup {
    ::vs::reset
    ::vs::log_toggle
} -body {
    ::vs::log_press [expr {$::LX + $::LW + 10}] [expr {$::LY + 5}]
} -result 0
