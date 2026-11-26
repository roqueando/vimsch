tcltest::test pan-arrasta-vista {arrastar com o botão do meio desloca a vista pelo mesmo valor do ponteiro} -setup {
    ::vs::reset
    set ox $::OX
    set oy $::OY
} -body {
    ::vs::mouse_pan_start 100 100
    ::vs::mouse_pan_drag 130 80
    ::vs::mouse_pan_drag 140 70
    ::vs::mouse_pan_end
    list [expr {$::OX - $ox}] [expr {$::OY - $oy}]
} -result {40 -30}

tcltest::test pan-nao-move-cursor {o pan não move o cursor do editor} -setup {
    ::vs::reset
    set antes [list $::CX $::CY]
} -body {
    ::vs::mouse_pan_start 300 300
    ::vs::mouse_pan_drag 400 400
    ::vs::mouse_pan_end
    expr {[list $::CX $::CY] eq $antes}
} -result 1

tcltest::test pan-depois-de-soltar {depois de soltar o botão, mover o ponteiro não desloca a vista} -setup {
    ::vs::reset
} -body {
    ::vs::mouse_pan_start 100 100
    ::vs::mouse_pan_end
    set ox $::OX
    ::vs::mouse_pan_drag 200 200
    expr {$::OX == $ox}
} -result 1

tcltest::test pan-bloqueado-pelo-modal {o pan não funciona com o modal de modelo aberto} -setup {
    ::vs::reset
    ::vs::run_cmd "model QP NMOS"
    set ox $::OX
} -body {
    ::vs::mouse_pan_start 100 100
    ::vs::mouse_pan_drag 200 200
    ::vs::mouse_pan_end
    expr {$::OX == $ox}
} -result 1
