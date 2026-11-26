# Modos de edição, teclas e mouse. Não desenha nada: quem chama deve redesenhar.

namespace eval ::vs {

proc cursor_move {dx dy} {
    set ::CX [expr {$::CX + $dx*$::G}]
    set ::CY [expr {$::CY + $dy*$::G}]
}

proc goto_sym {id} {
    set ::SEL $id
    lassign [sym_pos $id] ::CX ::CY
}

proc jump_sym {dir} {
    set ids [dict keys [dict get $::DOC syms]]
    set n [llength $ids]
    if {!$n} { set ::MSG "sem símbolos"; return }
    set i [lsearch -exact $ids $::SEL]
    if {$i < 0} {
        set j [expr {$dir > 0 ? 0 : $n-1}]
    } else {
        set j [expr {($i + $dir + $n) % $n}]
    }
    goto_sym [lindex $ids $j]
}

proc clear_selection {} {
    set ::SELSYMS {}
    set ::SELWIRES {}
}

proc start_move {} {
    ensure_selection_at_cursor
    if {![llength $::SELSYMS]} { set ::MSG "nenhum símbolo aqui"; return }
    push_undo
    set ::MODE M
    set ::MSG "mover: hjkl, Enter confirma, Esc cancela"
}

proc begin_wire {x y} {
    set ::MODE W
    set ::WPTS [list $x $y]
    set ::SEGS {}
    set ::MSG "fio: hjkl ou mouse, Enter/clique no pino conclui, Esc termina"
}

proc start_wire {} {
    if {[pin_at $::CX $::CY] eq ""} { set ::MSG "cursor não está em um pino"; return }
    begin_wire $::CX $::CY
}

proc wire_click {x y} {
    lassign $::WPTS lx ly
    if {$x == $lx && $y == $ly} return
    foreach s [segs_of [route $lx $ly $x $y]] { lappend ::SEGS $s }
    if {[pin_at $x $y] ne ""} { finish_wire; return }
    set ::WPTS [list $x $y]
}

proc finish_wire {} {
    if {[llength $::SEGS]} {
        push_undo
        add_wire_segs $::SEGS
        normalize_wires
        set ::MSG "[llength $::SEGS] segmento(s) de fio"
    }
    set ::SEGS {}
    set ::WPTS {}
    set ::MODE N
}

proc remove_label_here {} {
    set keep {}
    set removed 0
    foreach lb [label_list] {
        lassign $lb n x y
        if {$x == $::CX && $y == $::CY} { set removed 1 } else { lappend keep $lb }
    }
    if {!$removed} { set ::MSG "nenhum rótulo aqui"; return }
    push_undo
    dict set ::DOC labels $keep
    set ::MSG "rótulo removido"
}

proc add_power {type} {
    add_sym $type $::CX $::CY
    set ::MSG "$type adicionado"
}

proc show_warnings {} {
    ensure_nets
    if {![llength $::WARNS]} { set ::MSG "sem avisos"; return }
    set texts {}
    foreach w $::WARNS { lappend texts [lindex $w 0] }
    set ::MSG [join $texts " | "]
}

proc finish_move {} {
    set ::MODE N
    normalize_wires
    sync_selection
    set ::MSG "movido"
}

proc run_cmd {c} {
    lassign $c name arg
    set rest [string trim [string range $c [string length $name] end]]
    set target [expr {$arg ne "" ? $arg : $::FILE}]
    switch -- $name {
        w { set ::MSG [save_doc $target] }
        wq { set ::MSG [save_doc $target]; set ::QUIT 1 }
        q - q! { set ::QUIT 1 }
        e { set ::MSG [load_doc $target] }
        grid {
            set ::GRIDVIS [expr {!$::GRIDVIS}]
            set ::MSG "grid [expr {$::GRIDVIS ? "ligado" : "desligado"}]"
        }
        label {
            if {$arg eq ""} { set ::MSG "uso: :label NOME"; return }
            if {[net_here] eq ""} { set ::MSG "cursor fora de fio ou pino"; return }
            push_undo
            add_label $arg $::CX $::CY
            set ::MSG "rótulo $arg"
        }
        unlabel { remove_label_here }
        symbol {
            if {$arg eq ""} { switch_screen symbol } else { open_symbol $arg }
        }
        meta {
            if {![need_symbol_screen]} return
            if {![regexp {^(\S+)\s*(.*)$} $rest -> key val]} { set ::MSG "uso: :meta CHAVE VALOR"; return }
            set_meta $key $val
        }
        pin {
            if {![need_symbol_screen]} return
            place_pin $arg $::CX $::CY
        }
        unpin {
            if {![need_symbol_screen]} return
            remove_pin_here
        }
        tool {
            if {![need_symbol_screen]} return
            set_tool $arg
        }
        check {
            if {![need_symbol_screen]} return
            set problems [symbol_problems]
            set ::MSG [expr {[llength $problems] ? "problemas: [join $problems {; }]" : "símbolo ok"}]
        }
        save {
            if {![need_symbol_screen]} return
            set ::MSG [save_symbol]
        }
        schem { switch_screen schem }
        version { set ::MSG "vimsch $::VERSION (formato $::FORMAT)" }
        add {
            set t [string toupper $arg]
            if {$t eq "" || ![dict exists $::DEF $t]} { set ::MSG "tipo desconhecido: $arg"; return }
            add_sym $t $::CX $::CY
            set ::MSG "$t adicionado"
        }
        val { set_value $arg }
        sim {
            set text [string trim [string range $c [string length $name] end]]
            if {$text eq ""} { set ::MSG "uso: :sim DIRETIVA"; return }
            push_undo
            dict lappend ::DOC sim $text
            set ::MSG "diretiva: $text"
        }
        simclear {
            push_undo
            dict set ::DOC sim {}
            set ::MSG "diretivas removidas"
        }
        run { sim_start }
        plot {
            if {[need_schem_screen]} { plot_add $::CX $::CY }
        }
        unplot {
            if {[need_schem_screen]} {
                set i [plot_at $::CX $::CY]
                if {$i < 0} { set ::MSG "nenhum gráfico aqui" } else {
                    push_undo
                    set plots [plot_list]
                    set_plot_list [lreplace $plots $i $i]
                    set ::MSG "gráfico removido"
                }
            }
        }
        trace { plot_cmd_trace [regexp -all -inline {\S+} $rest] }
        mode { plot_cmd_mode $rest }
        xlim {
            lassign [regexp -all -inline {\S+} $rest] a b
            plot_cmd_xlim $a $b
        }
        xfit {
            if {[need_schem_screen]} {
                set i [plot_target]
                if {$i < 0} { set ::MSG "crie um gráfico com :plot" } else {
                    set p [lindex [plot_list] $i]
                    dict set p xr {}
                    plot_set_at $i $p
                }
            }
        }
        csv { plot_cmd_csv [expr {$rest ne "" ? $rest : "[file rootname $::FILE].csv"}] }
        export {
            if {$arg ne ""} { set target $arg } else { set target "[file rootname $::FILE].cir" }
            set ::MSG [export_netlist $target]
        }
        gnd - vdd { add_power [string toupper $name] }
        warn { show_warnings }
        "" { }
        default { set ::MSG "comando desconhecido: $name" }
    }
}

proc keyname {k a} {
    switch -- $k {
        Left {return h}
        Down {return j}
        Up {return k}
        Right {return l}
        Escape - Return - BackSpace {return $k}
    }
    if {$a eq "\x12"} { return C-r }
    return $a
}

proc normal_key {key} {
    if {[dict exists $::MOVES $key]} {
        lassign [dict get $::MOVES $key] dx dy
        cursor_move $dx $dy
        return
    }
    switch -- $key {
        w { jump_sym 1 }
        b { jump_sym -1 }
        r { add_sym R $::CX $::CY; set ::MSG "resistor adicionado" }
        c { add_sym C $::CX $::CY; set ::MSG "capacitor adicionado" }
        x - d { delete_selection }
        y { copy_selection }
        p { paste_clip }
        v {
            set ::MODE V
            set ::VX $::CX
            set ::VY $::CY
            select_rect $::VX $::VY $::CX $::CY
            set ::MSG "visual: hjkl estende, y copia, d apaga, Esc sai"
        }
        m { start_move }
        R { transform_selection 0 }
        F { transform_selection 1 }
        i { start_wire }
        u { undo }
        C-r { redo }
        z { set ::MODE Z; set ::MSG "zoom/pan: h j k l move | + - zoom | 0 reset" }
        Escape {
            if {$::SIMBUSY} { sim_cancel "usuário" } else { clear_selection; set ::MSG "" }
        }
        : { set ::MODE C; set ::CMD "" }
        / { set ::MODE S; set ::SBUF "" }
        * {
            set nm [net_here]
            if {$nm eq ""} { set ::MSG "sem net aqui" } else { search $nm }
        }
        n { next_hit 1 }
        N { next_hit -1 }
        ? { set ::MSG "hjkl mover | w/b símbolos | r/c R/C | i fio | v visual | y/p copiar/colar | m mover | R/F girar/espelhar | x apagar | u/C-r desfazer/refazer | z zoom | / busca | * net | :add TIPO :val VALOR :label :gnd :vdd :warn :sim DIR :export" }
    }
}

proc visual_key {key} {
    if {[dict exists $::MOVES $key]} {
        lassign [dict get $::MOVES $key] dx dy
        cursor_move $dx $dy
        select_rect $::VX $::VY $::CX $::CY
        return
    }
    switch -- $key {
        y { copy_selection; set ::MODE N; clear_selection }
        x - d { delete_selection; set ::MODE N }
        Escape { set ::MODE N; clear_selection; set ::MSG "" }
    }
}

proc zoom_key {key} {
    if {$key eq "Escape"} { set ::MODE N; set ::MSG ""; return }
    if {[dict exists $::MOVES $key]} {
        lassign [dict get $::MOVES $key] dx dy
        pan [expr {-$dx*60}] [expr {-$dy*60}]
    } elseif {$key in {+ =}} {
        zoom_by 1
    } elseif {$key eq "-"} {
        zoom_by -1
    } elseif {$key eq "0"} {
        zoom_reset
    } else {
        return
    }
    set ::MODE N
    set ::MSG ""
}

proc wire_key {key} {
    if {[dict exists $::MOVES $key]} {
        lassign [dict get $::MOVES $key] dx dy
        cursor_move $dx $dy
        return
    }
    switch -- $key {
        Return { wire_click $::CX $::CY }
        Escape { finish_wire }
    }
}

proc move_key {key} {
    if {[dict exists $::MOVES $key]} {
        lassign [dict get $::MOVES $key] dx dy
        move_step [expr {$dx*$::G}] [expr {$dy*$::G}]
        cursor_move $dx $dy
        return
    }
    switch -- $key {
        Return { finish_move }
        Escape { undo; set ::MODE N }
    }
}

proc cmd_key {key} {
    switch -- $key {
        Escape { set ::MODE N; set ::CMD "" }
        Return { set ::MODE N; run_cmd $::CMD; set ::CMD "" }
        BackSpace { set ::CMD [string range $::CMD 0 end-1] }
        default { if {[string length $key] == 1} { append ::CMD $key } }
    }
}

proc search_key {key} {
    switch -- $key {
        Escape { set ::MODE N }
        Return { set ::MODE N; search $::SBUF }
        BackSpace { set ::SBUF [string range $::SBUF 0 end-1] }
        default { if {[string length $key] == 1} { append ::SBUF $key } }
    }
}

proc key_event {k a} {
    set key [keyname $k $a]
    if {$key eq ""} return
    switch -- $::MODE {
        N { normal_key $key }
        V { visual_key $key }
        Z { zoom_key $key }
        W { wire_key $key }
        M { move_key $key }
        C { cmd_key $key }
        S { search_key $key }
    }
}

proc mouse_move {px py} {
    lassign [from_px $px $py] ::CX ::CY
}

proc mouse_press {px py} {
    lassign [from_px $px $py] ::CX ::CY
    if {$::SCREEN eq "schem" && $::MODE eq "N"} {
        set i [plot_at $::CX $::CY]
        if {$i >= 0} {
            set_cursor $i A [plot_x_of_sch [lindex [plot_list] $i] $::CX]
            return
        }
    }
    if {$::SCREEN eq "symbol" && $::MODE eq "N" && $::TOOL ne "select"} {
        if {$::TOOL eq "pin"} {
            place_pin "" $::CX $::CY
        } else {
            set ::DRAWING 1
            set ::DX0 $::CX
            set ::DY0 $::CY
        }
        return
    }
    if {$::MODE eq "N"} {
        if {[pin_at $::CX $::CY] ne ""} {
            begin_wire $::CX $::CY
            return
        }
        set id [sym_at $::CX $::CY]
        if {$id ne ""} {
            set ::SEL $id
            if {[lsearch -exact $::SELSYMS $id] < 0} {
                set ::SELSYMS [list $id]
                set ::SELWIRES {}
            }
            push_undo
            set ::DRAG 1
            set ::LASTX $::CX
            set ::LASTY $::CY
        } else {
            clear_selection
            set ::RBON 1
            set ::VX $::CX
            set ::VY $::CY
        }
    } elseif {$::MODE eq "W"} {
        wire_click $::CX $::CY
    } elseif {$::MODE eq "M"} {
        finish_move
    }
}

# Botão direito: cursor B no gráfico sob o ponteiro.
proc mouse_b_press {px py} {
    lassign [from_px $px $py] ::CX ::CY
    set i [plot_at $::CX $::CY]
    if {$i >= 0} { set_cursor $i B [plot_x_of_sch [lindex [plot_list] $i] $::CX] }
}

# Roda do mouse: zoom no gráfico sob o ponteiro, ou no esquemático.
proc wheel_event {dir} {
    set i [plot_at $::CX $::CY]
    if {$::SCREEN eq "schem" && $i >= 0} {
        plot_zoom $i [plot_x_of_sch [lindex [plot_list] $i] $::CX] $dir
    } else {
        zoom_by $dir
    }
}

proc mouse_drag {px py} {
    lassign [from_px $px $py] ::CX ::CY
    if {$::DRAG} {
        set dx [expr {$::CX - $::LASTX}]
        set dy [expr {$::CY - $::LASTY}]
        if {$dx != 0 || $dy != 0} {
            move_step $dx $dy
            set ::LASTX $::CX
            set ::LASTY $::CY
        }
    }
}

proc mouse_release {} {
    if {$::DRAWING} {
        commit_shape $::TOOL $::DX0 $::DY0 $::CX $::CY
        set ::DRAWING 0
    }
    if {$::DRAG} {
        normalize_wires
        sync_selection
    }
    if {$::RBON} {
        select_rect $::VX $::VY $::CX $::CY
    }
    set ::DRAG 0
    set ::RBON 0
}

}
