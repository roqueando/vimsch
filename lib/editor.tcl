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

# Tabela de comandos ":". Cada entrada: nome, aliases, uso e descrição.
# Cada nome tem um proc ex_NOME {arg rest c}. O help (fase H) lê esta tabela,
# então todo comando novo entra aqui.
set ::CMDS {
    {w {} {:w [ARQ]} {salva o esquemático (em ARQ, se informado)}}
    {wq {} {:wq [ARQ]} {salva e sai}}
    {q {q!} {:q} {sai do programa sem perguntar; use :w antes de sair}}
    {e {} {:e ARQ} {abre outro esquemático}}
    {grid {} {:grid} {liga ou desliga a grade (começa desligada)}}
    {label {} {:label NOME} {coloca um rótulo de net no fio ou pino sob o cursor}}
    {unlabel {} {:unlabel} {remove o rótulo sob o cursor}}
    {symbol {} {:symbol [NOME|ARQUIVO.tcl]} {abre a tela de símbolo vazia; com NOME ou ARQUIVO.tcl abre um símbolo salvo}}
    {meta {} {:meta CHAVE VALOR} {define nome, prefixo, valor ou template do símbolo (tela de símbolo)}}
    {spice {} {:spice} {abre o formulário SPICE do símbolo: prefixo, valor, template e modelo fixo}}
    {pin {} {:pin [NOME]} {coloca um pino no cursor (tela de símbolo)}}
    {unpin {} {:unpin} {remove o pino sob o cursor (tela de símbolo)}}
    {tool {} {:tool FERRAMENTA} {escolhe a ferramenta de desenho: select, line, rect, circle, pin}}
    {check {} {:check} {confere o símbolo antes de salvar}}
    {save {} {:save} {grava o símbolo em ~/.vimsch/symbols}}
    {schem {} {:schem [ARQUIVO.vsch]} {volta à tela de esquemático; com ARQUIVO.vsch abre esse esquemático}}
    {version {} {:version} {mostra a versão e o formato do arquivo}}
    {add {} {:add TIPO} {coloca um símbolo da biblioteca no cursor}}
    {val {} {:val VALOR} {define o valor do símbolo sob o cursor}}
    {sim {} {:sim [DIRETIVA]} {sem texto abre o formulário de diretivas; com texto acrescenta a linha (ex.: .tran 1u 1m)}}
    {simclear {} {:simclear} {remove todas as diretivas SPICE}}
    {unsim {} {:unsim DIRETIVA} {remove a diretiva com exatamente este texto (ex.: :unsim .tran 1u 1m)}}
    {simset {} {:simset N DIRETIVA} {troca o texto da diretiva N (número mostrado em :sims)}}
    {sims {} {:sims} {abre a janela móvel de diretivas: j/k escolhe, Enter edita, x apaga, a acrescenta}}
    {run {} {:run} {roda o ngspice em segundo plano}}
    {plot {} {:plot} {cria um gráfico no cursor}}
    {unplot {} {:unplot} {remove o gráfico sob o cursor}}
    {trace {} {:trace SINAL...} {escolhe os sinais mostrados no gráfico}}
    {mode {} {:mode lin|db|phase} {muda a escala vertical do gráfico}}
    {xlim {} {:xlim A B} {fixa a faixa do eixo X do gráfico}}
    {xfit {} {:xfit} {volta o eixo X à faixa completa}}
    {csv {} {:csv [ARQ]} {exporta os dados do gráfico em CSV}}
    {export {} {:export [ARQ]} {grava o netlist SPICE (padrão: nome.cir)}}
    {gnd {} {:gnd} {coloca um terra no cursor}}
    {vdd {} {:vdd} {coloca uma alimentação VDD no cursor}}
    {warn {} {:warn} {lista os avisos do esquemático}}
    {help {} {:help [TEXTO]} {abre a ajuda com a lista de comandos; TEXTO filtra por nome ou descrição}}
    {model {} {:model NOME [TIPO]} {abre o formulário de um modelo SPICE (TIPO: D, NPN, PNP, NMOS, PMOS); :model test roda o teste}}
    {gen {} {:gen NOME} {abre o formulário de um gerador de sinal (senoide, pulso ou triângulo) para o símbolo G}}
    {set {} {:set PARÂMETRO VALOR} {define um parâmetro do modelo ou do gerador aberto}}
    {unset {} {:unset [PARÂMETRO]} {volta um parâmetro do modelo ao padrão}}
    {lib {} {:lib} {mostra ou esconde a biblioteca lateral de símbolos (tecla B)}}
    {fit {} {:fit} {ajusta o zoom e a posição para mostrar todos os componentes, fios e gráficos}}
    {log {} {:log} {abre ou fecha a janela móvel com o log do ngspice (arraste pelo cabeçalho; roda rola)}}
}

# Teclas por modo (N normal, V visual, Z zoom, W fio, M mover, C comando, S busca).
# Cada entrada: modo, tecla (como sai de keyname), descrição. A seção "agora" do help lê esta tabela.
set ::KEYS {
    {N h {move o cursor um passo para a esquerda}}
    {N j {move o cursor um passo para baixo}}
    {N k {move o cursor um passo para cima}}
    {N l {move o cursor um passo para a direita}}
    {N H {move o cursor cinco passos para a esquerda}}
    {N J {move o cursor cinco passos para baixo}}
    {N K {move o cursor cinco passos para cima}}
    {N L {move o cursor cinco passos para a direita}}
    {N w {vai ao próximo símbolo}}
    {N b {volta ao símbolo anterior}}
    {N r {coloca um resistor no cursor}}
    {N c {coloca um capacitor no cursor}}
    {N x {apaga a seleção ou o símbolo sob o cursor}}
    {N d {apaga a seleção ou o símbolo sob o cursor}}
    {N y {copia a seleção}}
    {N p {cola o conteúdo copiado no cursor}}
    {N v {entra no modo visual para selecionar uma área}}
    {N m {move a seleção; Enter confirma, Esc cancela}}
    {N R {gira a seleção}}
    {N F {espelha a seleção}}
    {N i {começa um fio no cursor}}
    {N u {desfaz a última alteração}}
    {N C-r {refaz a última alteração desfeita}}
    {N z {entra no modo zoom e deslocamento}}
    {N : {abre a linha de comando}}
    {N / {abre a busca por nome}}
    {N * {procura a net sob o cursor}}
    {N n {vai ao próximo resultado da busca}}
    {N N {vai ao resultado anterior da busca}}
    {N ? {abre ou fecha a ajuda}}
    {N Escape {cancela a simulação em andamento, ou limpa a seleção}}
    {N s {biblioteca: s + atalho coloca o símbolo (s r = resistor, s c = capacitor)}}
    {N B {mostra ou esconde a biblioteca lateral de símbolos}}
    {B Return {coloca o símbolo indicado pelo texto digitado}}
    {B BackSpace {apaga o último caractere do atalho}}
    {B Escape {sai da biblioteca sem colocar}}
    {P j {seleciona o parâmetro abaixo}}
    {P k {seleciona o parâmetro acima}}
    {P Return {edita o valor do parâmetro selecionado (abre :set)}}
    {P x {volta o parâmetro selecionado ao padrão}}
    {P d {volta o parâmetro selecionado ao padrão}}
    {P : {abre a linha de comando: :w grava na biblioteca, :schem volta}}
    {P t {troca o tipo ou a forma (formulário de diretiva, gerador)}}
    {V h {estende a seleção para a esquerda}}
    {V j {estende a seleção para baixo}}
    {V k {estende a seleção para cima}}
    {V l {estende a seleção para a direita}}
    {V y {copia a seleção e sai do modo visual}}
    {V x {apaga a seleção e sai do modo visual}}
    {V d {apaga a seleção e sai do modo visual}}
    {V Escape {sai do modo visual}}
    {Z h {desloca a vista para a esquerda}}
    {Z j {desloca a vista para baixo}}
    {Z k {desloca a vista para cima}}
    {Z l {desloca a vista para a direita}}
    {Z + {aproxima o zoom}}
    {Z = {aproxima o zoom}}
    {Z - {afasta o zoom}}
    {Z 0 {volta ao zoom padrão}}
    {Z Escape {sai do modo zoom}}
    {W h {move o cursor do fio para a esquerda}}
    {W j {move o cursor do fio para baixo}}
    {W k {move o cursor do fio para cima}}
    {W l {move o cursor do fio para a direita}}
    {W Return {adiciona um ponto ao fio; em um pino, conclui}}
    {W Escape {termina o fio e mantém os segmentos}}
    {M h {move a seleção para a esquerda}}
    {M j {move a seleção para baixo}}
    {M k {move a seleção para cima}}
    {M l {move a seleção para a direita}}
    {M Return {confirma o movimento}}
    {M Escape {cancela o movimento e desfaz}}
    {C Return {executa o comando digitado}}
    {C Escape {cancela o comando}}
    {C BackSpace {apaga o último caractere}}
    {S Return {procura o texto digitado}}
    {S Escape {cancela a busca}}
    {S BackSpace {apaga o último caractere}}
}

proc key_desc {mode key} {
    foreach e $::KEYS {
        lassign $e m k d
        if {$m eq $mode && $k eq $key} { return $d }
    }
    return ""
}

# Texto da seção "agora" do help: na linha de comando, mostra o que casa com o digitado;
# nos outros modos, a descrição da última tecla ou comando.
proc help_now_text {} {
    if {$::HFOCUS == 2} { return "pesquisa na ajuda: digite; Enter mantém o filtro, Esc sai" }
    if {$::HFOCUS == 1} { return "painel de ajuda: j/k rolam, / pesquisa, Esc ou Tab volta ao editor" }
    if {$::MODE eq "C"} {
        if {$::CMD eq ""} { return "digite um comando e Enter para executar" }
        set nome [lindex $::CMD 0]
        if {[string first " " $::CMD] >= 0} {
            set e [cmd_find $nome]
            if {$e eq ""} { return "comando desconhecido: $nome" }
            return "[lindex $e 2]: [lindex $e 3]"
        }
        set nomes {}
        foreach e $::CMDS {
            if {[string first $nome [lindex $e 0]] == 0} { lappend nomes [lindex $e 0] }
        }
        if {![llength $nomes]} { return "nenhum comando começa com $nome" }
        return "casam: [join $nomes {, }]"
    }
    return $::HNOW
}

proc cmd_find {name} {
    foreach e $::CMDS {
        lassign $e canon aliases
        if {$name eq $canon || [lsearch -exact $aliases $name] >= 0} { return $e }
    }
    return ""
}

proc run_cmd {c} {
    lassign $c name arg
    if {$name eq ""} return
    set rest [string trim [string range $c [string length $name] end]]
    set e [cmd_find $name]
    if {$e eq ""} { set ::MSG "comando desconhecido: $name"; set ::HNOW ""; return }
    if {$::DIRMOPEN && [lindex $e 0] ni {set help version q q! schem}} {
        set ::MSG "indisponível no formulário de diretiva (Esc guarda, q cancela)"
        return
    }
    if {$::MODELOPEN && [lindex $e 0] ni {w set unset model help version q q! schem}} {
        set ::MSG "indisponível na tela de modelo (use :schem)"
        return
    }
    if {$::GENOPEN && [lindex $e 0] ni {set unset gen help version q q! schem}} {
        set ::MSG "indisponível na tela de gerador (use :schem)"
        return
    }
    if {$::SYMMOPEN && [lindex $e 0] ni {meta spice help version schem}} {
        set ::MSG "indisponível no formulário SPICE (use Esc ou :schem)"
        return
    }
    set ::HNOW "[lindex $e 2]: [lindex $e 3]"
    ex_[lindex $e 0] $arg $rest $c
}

proc ex_target {arg} { expr {$arg ne "" ? $arg : $::FILE} }

proc ex_w {arg rest c} {
    if {$::GENOPEN} { set ::MSG "Esc guarda o gerador; depois :w grava o arquivo"; return }
    if {$::MODELOPEN} { set ::MSG [model_save]; return }
    set ::MSG [save_doc [ex_target $arg]]
}
proc ex_wq {arg rest c} { set ::MSG [save_doc [ex_target $arg]]; set ::QUIT 1 }
proc ex_q {arg rest c} { set ::QUIT 1 }
proc ex_e {arg rest c} { set ::MSG [load_doc [ex_target $arg]] }
proc ex_grid {arg rest c} {
    set ::GRIDVIS [expr {!$::GRIDVIS}]
    set ::MSG "grid [expr {$::GRIDVIS ? "ligado" : "desligado"}]"
}
proc ex_label {arg rest c} {
    if {$arg eq ""} { set ::MSG "uso: :label NOME"; return }
    if {[net_here] eq ""} { set ::MSG "cursor fora de fio ou pino"; return }
    push_undo
    add_label $arg $::CX $::CY
    set ::MSG "rótulo $arg"
}
proc ex_unlabel {arg rest c} { remove_label_here }
proc ex_symbol {arg rest c} {
    if {$arg eq ""} { symbol_screen_new } else { symbol_open_arg $arg }
}
proc ex_spice {arg rest c} { symm_open }
proc ex_meta {arg rest c} {
    if {![need_symbol_screen]} return
    if {![regexp {^(\S+)\s*(.*)$} $rest -> key val]} { set ::MSG "uso: :meta CHAVE VALOR"; return }
    set_meta $key $val
}
proc ex_pin {arg rest c} {
    if {![need_symbol_screen]} return
    place_pin $arg $::CX $::CY
}
proc ex_unpin {arg rest c} {
    if {![need_symbol_screen]} return
    remove_pin_here
}
proc ex_tool {arg rest c} {
    if {![need_symbol_screen]} return
    set_tool $arg
}
proc ex_check {arg rest c} {
    if {![need_symbol_screen]} return
    set problems [symbol_problems]
    set ::MSG [expr {[llength $problems] ? "problemas: [join $problems {; }]" : "símbolo ok"}]
}
proc ex_save {arg rest c} {
    if {![need_symbol_screen]} return
    set ::MSG [save_symbol]
}
proc ex_schem {arg rest c} {
    if {$::DIRMOPEN} { dir_leave; return }
    if {$::SYMMOPEN} { symm_close; return }
    if {$::GENOPEN} { gen_leave; return }
    if {$::MODELOPEN} { model_leave; return }
    if {$arg eq ""} { switch_screen schem; return }
    switch_screen schem
    set ::MSG [load_doc $arg]
}
proc ex_model {arg rest c} {
    if {$arg eq ""} { set ::MSG "uso: :model NOME TIPO (ou :model test na tela de modelo)"; return }
    if {$::MODELOPEN} {
        if {$arg eq "test"} { set ::MSG [model_test]; return }
        model_leave
    }
    if {$arg eq "test"} { set ::MSG "abra um modelo com :model NOME TIPO antes do teste"; return }
    if {![need_schem_screen]} return
    open_model $arg [string toupper [lindex $rest 1]]
}
proc ex_gen {arg rest c} {
    if {$arg eq ""} { set ::MSG "uso: :gen NOME"; return }
    if {$::GENOPEN} { gen_leave }
    if {![need_schem_screen]} return
    open_gen $arg
}
proc ex_set {arg rest c} {
    if {$::DIRMOPEN} { dir_cmd_set $rest; return }
    if {$::GENOPEN} { gen_cmd_set $rest; return }
    if {!$::MODELOPEN} { set ::MSG "abra um modelo com :model NOME TIPO antes"; return }
    lassign [regexp -all -inline {\S+} $rest] nome valor
    if {$nome eq "" || $valor eq ""} { set ::MSG "uso: :set PARÂMETRO VALOR"; return }
    set ::MSG [model_set $nome $valor]
}
proc ex_unset {arg rest c} {
    if {$::GENOPEN} { set ::MSG "use :set NOME VALOR no gerador; t troca a forma"; return }
    if {!$::MODELOPEN} { set ::MSG "abra um modelo com :model NOME TIPO antes"; return }
    set nome [lindex [regexp -all -inline {\S+} $rest] 0]
    if {$nome eq ""} { set nome [model_row_name] }
    set ::MSG [model_unset $nome]
}
proc ex_version {arg rest c} { set ::MSG "vimsch $::VERSION (formato $::FORMAT)" }
proc ex_add {arg rest c} {
    set t [string toupper $arg]
    if {$t eq "" || ![dict exists $::DEF $t]} { set ::MSG "tipo desconhecido: $arg"; return }
    add_sym $t $::CX $::CY
    set ::MSG "$t adicionado"
}
proc ex_val {arg rest c} { set_value $arg }
proc ex_sim {arg rest c} {
    if {$rest eq ""} { dir_open; return }
    push_undo
    dict lappend ::DOC sim $rest
    set ::MSG "diretiva: $rest"
}
proc ex_unsim {arg rest c} {
    set texto [string trim $rest]
    if {$texto eq ""} { set ::MSG "uso: :unsim DIRETIVA"; return }
    set lista [sim_lines]
    set i [lsearch -exact $lista $texto]
    if {$i < 0} { set ::MSG "diretiva não encontrada: $texto"; return }
    push_undo
    dict set ::DOC sim [lreplace $lista $i $i]
    set ::MSG "diretiva removida: $texto"
}
proc ex_simset {arg rest c} {
    if {![regexp {^(\d+)\s+(.+)$} [string trim $rest] -> n texto]} { set ::MSG "uso: :simset N DIRETIVA"; return }
    set lista [sim_lines]
    if {$n >= [llength $lista]} { set ::MSG "não há diretiva $n"; return }
    push_undo
    dict set ::DOC sim [lreplace $lista $n $n [string trim $texto]]
    set ::MSG "diretiva $n: [string trim $texto]"
}
proc ex_sims {arg rest c} { sims_toggle }
proc ex_simclear {arg rest c} {
    push_undo
    dict set ::DOC sim {}
    set ::MSG "diretivas removidas"
}
proc ex_run {arg rest c} { sim_start }
proc ex_plot {arg rest c} {
    if {[need_schem_screen]} { plot_add $::CX $::CY }
}
proc ex_unplot {arg rest c} {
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
proc ex_trace {arg rest c} { plot_cmd_trace [regexp -all -inline {\S+} $rest] }
proc ex_mode {arg rest c} { plot_cmd_mode $rest }
proc ex_xlim {arg rest c} {
    lassign [regexp -all -inline {\S+} $rest] a b
    plot_cmd_xlim $a $b
}
proc ex_xfit {arg rest c} {
    if {[need_schem_screen]} {
        set i [plot_target]
        if {$i < 0} { set ::MSG "crie um gráfico com :plot" } else {
            set p [lindex [plot_list] $i]
            dict set p xr {}
            plot_set_at $i $p
        }
    }
}
proc ex_csv {arg rest c} { plot_cmd_csv [expr {$rest ne "" ? $rest : "[file rootname $::FILE].csv"}] }
proc ex_export {arg rest c} {
    set target [expr {$arg ne "" ? $arg : "[file rootname $::FILE].cir"}]
    set ::MSG [export_netlist $target]
}
proc ex_gnd {arg rest c} { add_power GND }
proc ex_vdd {arg rest c} { add_power VDD }
proc ex_warn {arg rest c} { show_warnings }
proc ex_lib {arg rest c} { side_toggle }
proc ex_log {arg rest c} { log_toggle }
proc ex_fit {arg rest c} {
    if {[need_schem_screen]} { fit_view }
}
proc ex_help {arg rest c} { help_open $rest }

proc keyname {k a} {
    switch -- $k {
        Left {return h}
        Down {return j}
        Up {return k}
        Right {return l}
        Escape - Return - BackSpace - Tab {return $k}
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
            if {$::PICK ne ""} { set ::PICK ""; set ::MSG "colocação cancelada" } \
            elseif {$::SIMBUSY} { sim_cancel "usuário" } else { clear_selection; set ::MSG "" }
        }
        s { lib_start }
        B { side_toggle }
        : { set ::MODE C; set ::CMD "" }
        / { set ::MODE S; set ::SBUF "" }
        * {
            set nm [net_here]
            if {$nm eq ""} { set ::MSG "sem net aqui" } else { search $nm }
        }
        n { next_hit 1 }
        N { next_hit -1 }
        ? { help_toggle }
        Tab { help_tab }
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
    if {$::HELPOPEN && $::HFOCUS} { help_focus_key $key; return }
    set ::HNOW [key_desc [expr {[modal_open] && $::MODE eq "N" ? "P" : $::MODE}] $key]
    if {$::MODELOPEN && $::MODE eq "N"} { model_key $key; return }
    if {$::GENOPEN && $::MODE eq "N"} { gen_key $key; return }
    if {$::SYMMOPEN && $::MODE eq "N"} { symm_key $key; return }
    if {$::DIRMOPEN && $::MODE eq "N"} { dir_key $key; return }
    if {$::SIMEDITOPEN && $::MODE eq "N"} { sims_key $key; return }
    switch -- $::MODE {
        N { normal_key $key }
        V { visual_key $key }
        Z { zoom_key $key }
        W { wire_key $key }
        M { move_key $key }
        C { cmd_key $key }
        S { search_key $key }
        B { lib_key $key }
    }
}

# Tamanho real da área de desenho. Ao mudar, as janelas móveis são presas de novo na área.
proc resize_view {w h} {
    if {$w < 1 || $h < 1} return
    set ::CW $w
    set ::CH $h
    clamp_panels
}

proc clamp_panels {} {
    set ::HX [expr {max(0, min($::CW - $::HW, $::HX))}]
    set ::HY [expr {max(0, min($::CH - $::HH, $::HY))}]
    set ::LX [expr {max(0, min($::CW - $::LW, $::LX))}]
    set ::LY [expr {max(0, min($::CH - $::LH, $::LY))}]
    set ::SEX [expr {max(0, min($::CW - $::SEW, $::SEX))}]
    set ::SEY [expr {max(0, min($::CH - $::SEH, $::SEY))}]
}

# Janela do log do ngspice (:log): flutuante, como o painel de ajuda. Mostra o texto que o
# ngspice imprimiu na última simulação (::SIMOUT); erros e avisos em cor.
# Janela de diretivas (:sims): lista as diretivas do documento. Enter abre a linha de comando com
# :simset N preenchido, x apaga a escolhida, a acrescenta uma nova. Só as teclas dela valem enquanto aberta.
proc sims_toggle {} {
    set ::SIMEDITOPEN [expr {!$::SIMEDITOPEN}]
    set ::SEDRAG 0
    set ::SIMSEL 0
    set ::MSG [expr {$::SIMEDITOPEN ? "diretivas: j/k escolhe, Enter edita, x apaga, a acrescenta, Esc fecha" : "diretivas fechadas"}]
}
proc sims_hit {px py} {
    expr {$::SIMEDITOPEN && $px >= $::SEX && $px < $::SEX + $::SEW && $py >= $::SEY && $py < $::SEY + $::SEH}
}
proc sims_press {px py} {
    if {![sims_hit $px $py]} { return 0 }
    if {$py < $::SEY + 24} {
        set ::SEDRAG 1
        set ::SEDX [expr {$px - $::SEX}]
        set ::SEDY [expr {$py - $::SEY}]
    }
    return 1
}
proc sims_drag {px py} {
    set ::SEX [expr {max(0, min($::CW - $::SEW, $px - $::SEDX))}]
    set ::SEY [expr {max(0, min($::CH - $::SEH, $py - $::SEDY))}]
}
proc sims_clamp {} {
    set n [llength [sim_lines]]
    set ::SIMSEL [expr {max(0, min(max(0, $n - 1), $::SIMSEL))}]
}
proc sims_key {key} {
    switch -- $key {
        j { incr ::SIMSEL; sims_clamp }
        k { incr ::SIMSEL -1; sims_clamp }
        x - d { sims_delete }
        Return { sims_edit }
        a - n { dir_open }
        : { set ::MODE C; set ::CMD "" }
        Escape - q { sims_toggle }
    }
}
proc sims_delete {} {
    set lista [sim_lines]
    if {![llength $lista]} { set ::MSG "nenhuma diretiva para apagar"; return }
    push_undo
    dict set ::DOC sim [lreplace $lista $::SIMSEL $::SIMSEL]
    sims_clamp
    set ::MSG "diretiva apagada"
}
proc sims_edit {} {
    set lista [sim_lines]
    if {![llength $lista]} { set ::MODE C; set ::CMD "sim "; return }
    set ::MODE C
    set ::CMD "simset $::SIMSEL [lindex $lista $::SIMSEL]"
}

proc log_toggle {} {
    set ::LOGOPEN [expr {!$::LOGOPEN}]
    set ::LDRAG 0
    set ::LSCROLL 99999
    set ::MSG [expr {$::LOGOPEN ? "log do ngspice aberto (roda rola, arraste o cabeçalho)" : "log fechado"}]
}
proc log_hit {px py} {
    expr {$::LOGOPEN && $px >= $::LX && $px < $::LX + $::LW && $py >= $::LY && $py < $::LY + $::LH}
}
proc log_press {px py} {
    if {![log_hit $px $py]} { return 0 }
    if {$py < $::LY + $::LHDR} {
        set ::LDRAG 1
        set ::LDX [expr {$px - $::LX}]
        set ::LDY [expr {$py - $::LY}]
    }
    return 1
}
proc log_drag {px py} {
    set ::LX [expr {max(0, min($::CW - $::LW, $px - $::LDX))}]
    set ::LY [expr {max(0, min($::CH - $::LH, $py - $::LDY))}]
}
proc log_scroll {dir} {
    set ::LSCROLL [expr {max(0, $::LSCROLL - $dir * 40)}]
}

# Painel de ajuda (fase H): estado e eventos. O desenho fica em render.tcl.
proc help_toggle {} {
    set ::HELPOPEN [expr {!$::HELPOPEN}]
    set ::HFOCUS 0
    set ::HFILTER ""
    set ::HSCROLL 0
}
proc help_open {filtro} {
    set ::HELPOPEN 1
    set ::HFILTER $filtro
    set ::HSCROLL 0
}
proc help_hit {px py} {
    expr {$::HELPOPEN && $px >= $::HX && $px < $::HX + $::HW && $py >= $::HY && $py < $::HY + $::HH}
}
# Cabeçalho arrasta o painel; o resto do painel consome o clique sem agir no esquemático.
proc help_press {px py} {
    if {![help_hit $px $py]} { set ::HFOCUS 0; return 0 }
    if {$::HFOCUS == 0} { set ::HFOCUS 1 }
    if {$py < $::HY + $::HDR} {
        set ::HDRAG 1
        set ::HDX [expr {$px - $::HX}]
        set ::HDY [expr {$py - $::HY}]
    }
    return 1
}
# Tab foca o painel. Com o foco nele, as teclas vão para a ajuda, não para o editor.
proc help_tab {} {
    if {$::HELPOPEN} { set ::HFOCUS 1; set ::MSG "" } else { set ::MSG "ajuda fechada: ? abre" }
}
proc help_focus_key {key} {
    if {$::HFOCUS == 2} {
        switch -- $key {
            Return - Escape { set ::HFOCUS 1 }
            BackSpace { set ::HFILTER [string range $::HFILTER 0 end-1]; set ::HSCROLL 0 }
            default {
                if {[string length $key] == 1} { append ::HFILTER $key; set ::HSCROLL 0 }
            }
        }
        return
    }
    switch -- $key {
        j { help_scroll -1 }
        k { help_scroll 1 }
        J { help_scroll -5 }
        K { help_scroll 5 }
        / { set ::HFOCUS 2; set ::HFILTER ""; set ::HSCROLL 0 }
        ? { help_toggle }
        Tab - Escape { set ::HFOCUS 0 }
    }
}
proc help_drag {px py} {
    set ::HX [expr {max(0, min($::CW - $::HW, $px - $::HDX))}]
    set ::HY [expr {max(0, min($::CH - $::HH, $py - $::HDY))}]
}
proc help_scroll {dir} {
    set ::HSCROLL [expr {max(0, $::HSCROLL - $dir * 40)}]
}
# Símbolos da biblioteca para o help: nome (o mesmo de :add), descrição, pinos e padrão.
proc help_symbol_entries {} {
    set out {}
    foreach nome [lsort [dict keys $::DEF]] {
        set spec [dict get $::DEF $nome]
        set texto [expr {[dict exists $spec desc] ? [dict get $spec desc] : "símbolo da biblioteca"}]
        set extra {}
        if {[dict exists $spec default value]} { lappend extra "padrão [dict get $spec default value]" }
        set pinos {}
        foreach p [dict get $spec pins] { lappend pinos [lindex $p 0] }
        if {[llength $pinos]} { lappend extra "pinos [join $pinos {, }]" }
        if {[llength $extra]} { append texto " ([join $extra {; }])" }
        lappend out [list $nome {} ":add $nome" $texto sym]
    }
    return $out
}

# Comandos e símbolos que casam com o filtro (nome, aliases, uso e descrição).
proc help_entries {} {
    set f [string tolower $::HFILTER]
    set out {}
    foreach e [concat $::CMDS [help_symbol_entries]] {
        if {$f eq "" || [string first $f [string tolower [join [lrange $e 0 3] " "]]] >= 0} { lappend out $e }
    }
    return $out
}

proc mouse_move {px py} {
    set ::MPX $px
    set ::MPY $py
    lassign [from_px $px $py] ::CX ::CY
}

proc mouse_press {px py} {
    set ::MPX $px
    set ::MPY $py
    if {[help_press $px $py]} return
    if {[log_press $px $py]} return
    if {[sims_press $px $py]} return
    if {[modal_open]} return
    lassign [from_px $px $py] ::CX ::CY
    if {[side_hit $px]} { side_click $py; return }
    if {$::PICK ne "" && $::MODE eq "N" && $::SCREEN eq "schem"} { pick_place; return }
    if {$::MODE eq "N"} {
        set hit [plot_hit $px $py]
        if {$hit ne ""} { plot_drag_start [lindex $hit 0] [lindex $hit 1]; return }
    }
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
    if {[modal_open]} return
    if {$::PICK ne ""} { set ::PICK ""; set ::MSG "colocação cancelada"; return }
    lassign [from_px $px $py] ::CX ::CY
    set i [plot_at $::CX $::CY]
    if {$i >= 0} { set_cursor $i B [plot_x_of_sch [lindex [plot_list] $i] $::CX] }
}

# Biblioteca lateral (B alterna). Clicar numa linha escolhe o símbolo; clicar no esquemático
# coloca. "s" + atalho (r, c, ...) coloca direto no cursor; "s" + início do nome espera Enter.
proc side_toggle {} {
    if {$::SCREEN ne "schem"} { set ::MSG "biblioteca só no esquemático"; return }
    set ::SIDE [expr {!$::SIDE}]
    set ::MSG [expr {$::SIDE ? "biblioteca: clique num símbolo ou s + atalho" : "biblioteca fechada"}]
}

proc side_names {} {
    dict keys $::DEF
}

proc side_key_of {nome} {
    set spec [dict get $::DEF $nome]
    if {[dict exists $spec key]} { return [dict get $spec key] }
    return ""
}

proc side_hit {px} {
    expr {[side_w] > 0 && $px < [side_w]}
}

proc side_row_at {py} {
    if {$py < $::SIDE_TOP} { return -1 }
    set i [expr {($py - $::SIDE_TOP) / $::SIDE_ROW}]
    if {$i < [llength [side_names]]} { return $i }
    return -1
}

proc side_click {py} {
    set i [side_row_at $py]
    if {$i < 0} return
    set nome [lindex [side_names] $i]
    set ::PICK $nome
    set ::MSG "$nome: clique no esquemático para colocar (Esc ou clique direito cancela)"
}

proc pick_place {} {
    add_sym $::PICK $::CX $::CY
    set ::MSG "$::PICK adicionado"
}

proc lib_start {} {
    if {$::SCREEN ne "schem"} { set ::MSG "biblioteca só no esquemático"; return }
    if {!$::SIDE} { set ::SIDE 1 }
    set ::MODE B
    set ::LBUF ""
    set ::MSG "s: digite o atalho (r, c, ...) ou o início do nome; Esc cancela"
}

# Atalho exato tem prioridade; senão, o primeiro símbolo cujo nome começa com o texto.
proc lib_match {buf} {
    if {$buf eq ""} { return "" }
    foreach nome [side_names] {
        if {[side_key_of $nome] eq $buf} { return $nome }
    }
    foreach nome [side_names] {
        if {[string equal -nocase -length [string length $buf] $nome $buf]} { return $nome }
    }
    return ""
}

proc lib_exact {buf} {
    foreach nome [side_names] {
        if {$buf ne "" && [side_key_of $nome] eq $buf} { return $nome }
    }
    return ""
}

proc lib_finish {nome} {
    set ::MODE N
    set ::LBUF ""
    if {$nome eq ""} return
    add_sym $nome $::CX $::CY
    set ::MSG "$nome adicionado"
}

proc lib_key {key} {
    switch -- $key {
        Escape { lib_finish "" ; set ::MSG "" }
        BackSpace { set ::LBUF [string range $::LBUF 0 end-1] }
        Return { lib_finish [lib_match $::LBUF] }
        default {
            if {[string length $key] != 1} return
            append ::LBUF $key
            set exato [lib_exact $::LBUF]
            if {$exato ne ""} { lib_finish $exato; return }
            if {[lib_match $::LBUF] eq ""} {
                set ::MSG "nenhum símbolo com \"$::LBUF\""
                set ::LBUF ""
            }
        }
    }
}

# Botão do meio: arrasta a vista (pan). O deslocamento segue o ponteiro, em pixels.
proc mouse_pan_start {px py} {
    if {[modal_open] || [help_hit $px $py]} return
    set ::PANNING 1
    set ::PANX $px
    set ::PANY $py
}

proc mouse_pan_drag {px py} {
    if {!$::PANNING} return
    pan [expr {$px - $::PANX}] [expr {$py - $::PANY}]
    set ::PANX $px
    set ::PANY $py
}

proc mouse_pan_end {} {
    set ::PANNING 0
}

# Roda do mouse: zoom no gráfico sob o ponteiro, ou no esquemático.
proc wheel_event {dir} {
    if {[help_hit $::MPX $::MPY]} { help_scroll $dir; return }
    if {[log_hit $::MPX $::MPY]} { log_scroll $dir; return }
    if {[modal_open]} return
    set i [plot_at $::CX $::CY]
    if {$::SCREEN eq "schem" && $i >= 0} {
        plot_zoom $i [plot_x_of_px [lindex [plot_list] $i] $::MPX] $dir
    } else {
        zoom_by $dir
    }
}

proc mouse_drag {px py} {
    if {$::HDRAG} { help_drag $px $py; return }
    if {$::LDRAG} { log_drag $px $py; return }
    if {$::SEDRAG} { sims_drag $px $py; return }
    if {[modal_open]} return
    lassign [from_px $px $py] ::CX ::CY
    if {$::PDRAG ne ""} { plot_drag_step; return }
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
    set ::HDRAG 0
    set ::LDRAG 0
    set ::SEDRAG 0
    set ::PDRAG ""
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
