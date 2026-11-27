# Diretivas SPICE por formulário (:sim sem texto): tipo, parâmetros guiados e linha gerada.
# O formulário é um modal centralizado, como o de gerador. Sem Tk.

namespace eval ::vs {

# Tipos: tipo -> rótulo, explicação e parâmetros {nome padrão unidade descrição}.
set ::DTYPES [dict create]
set ::DFORMAS {op tran ac dc meas}

proc def_dtype {tipo rotulo ajuda params} {
    dict set ::DTYPES $tipo [dict create label $rotulo help $ajuda params $params]
}

def_dtype op {ponto de operação (.op)} \
    {calcula as tensões e correntes em continua, sem variar nada. Não tem parâmetros.} {}

def_dtype tran {transitório (.tran)} \
    {simula o circuito no tempo. TSTEP é o passo de gravação e TSTOP o tempo final.} {
    {TSTEP 10u s {passo de gravação dos pontos}}
    {TSTOP 5m s {tempo final da simulação}}
    {TSTART 0 s {início da gravação (0: desde o começo)}}
    {TMAX {} s {passo máximo interno (vazio: automático)}}
}

def_dtype ac {varredura de frequência (.ac)} \
    {resposta em frequência. Precisa de uma fonte com AC (ex.: V1 in 0 AC 1).} {
    {VAR dec - {dec (por década), oct (por oitava) ou lin}}
    {NP 10 - {pontos por década (ou total, se lin)}}
    {FSTART 10 Hz {frequência inicial}}
    {FSTOP 100k Hz {frequência final}}
}

def_dtype dc {varredura de fonte (.dc)} \
    {muda o valor de uma fonte entre dois limites e calcula o circuito em cada valor.} {
    {SRC V1 - {fonte a varrer (ex.: V1)}}
    {START 0 V {valor inicial}}
    {STOP 5 V {valor final}}
    {STEP 0.1 V {incremento}}
}

def_dtype meas {medida (.meas tran)} \
    {calcula um número a partir de um sinal do transitório. FIND pega o valor no instante AT.} {
    {NOME vmax - {nome da medida (aparece no log e na barra)}}
    {OP MAX - {MAX, MIN, AVG, RMS, PP (pico a pico) ou FIND}}
    {SINAL v(OUT) - {sinal: v(nó) ou i(fonte)}}
    {FROM {} s {início da janela (vazio: começo)}}
    {TO {} s {fim da janela (vazio: fim)}}
    {AT {} s {instante, só para FIND}}
}

proc dtype_params {tipo} {
    dict get $::DTYPES $tipo params
}

proc dir_defaults {tipo} {
    set d [dict create]
    foreach p [dtype_params $tipo] { dict set d [lindex $p 0] [lindex $p 1] }
    return $d
}

# Problema do formulário (mensagem) ou "" se a linha pode ser gerada.
proc dir_problem {d} {
    set t [dict get $d tipo]
    set p [dict get $d params]
    switch -- $t {
        op { return "" }
        tran {
            foreach k {TSTEP TSTOP} {
                if {![model_value_ok [dict get $p $k]]} { return "$k precisa de um valor (ex.: 10u)" }
            }
            return [dir_opt_num $p {TSTART TMAX}]
        }
        ac {
            if {[dict get $p VAR] ni {dec oct lin}} { return "VAR deve ser dec, oct ou lin" }
            foreach k {NP FSTART FSTOP} {
                if {![model_value_ok [dict get $p $k]]} { return "$k precisa de um valor numérico" }
            }
            return ""
        }
        dc {
            if {![regexp {^[A-Za-z][A-Za-z0-9_]*$} [dict get $p SRC]]} { return "SRC: nome da fonte (ex.: V1)" }
            foreach k {START STOP STEP} {
                if {![model_value_ok [dict get $p $k]]} { return "$k precisa de um valor numérico" }
            }
            return ""
        }
        meas {
            if {![regexp {^[A-Za-z][A-Za-z0-9_]*$} [dict get $p NOME]]} { return "NOME: letras, números e _ (ex.: vmax)" }
            if {[dict get $p OP] ni {MAX MIN AVG RMS PP FIND}} { return "OP deve ser MAX, MIN, AVG, RMS, PP ou FIND" }
            if {[string trim [dict get $p SINAL]] eq ""} { return "SINAL: ex.: v(OUT)" }
            if {[dict get $p OP] eq "FIND"} {
                if {![model_value_ok [dict get $p AT]]} { return "FIND precisa de AT (instante, ex.: 2m)" }
                return ""
            }
            return [dir_opt_num $p {FROM TO}]
        }
    }
    return "tipo desconhecido: $t"
}

# Campos opcionais: vazio vale; preenchido precisa ser número.
proc dir_opt_num {p nomes} {
    foreach k $nomes {
        set v [dict get $p $k]
        if {$v ne "" && ![model_value_ok $v]} { return "$k precisa de um valor numérico (ex.: 1m) ou vazio" }
    }
    return ""
}

# Linha SPICE gerada, ou "" se o formulário ainda tem problema.
proc dir_line {d} {
    if {[dir_problem $d] ne ""} { return "" }
    set t [dict get $d tipo]
    set p [dict get $d params]
    switch -- $t {
        op { return ".op" }
        tran {
            set l ".tran [dict get $p TSTEP] [dict get $p TSTOP]"
            if {[dict get $p TMAX] ne ""} {
                append l " [dict get $p TSTART] [dict get $p TMAX]"
            } elseif {[dict get $p TSTART] ne "" && [dict get $p TSTART] ne 0} {
                append l " [dict get $p TSTART]"
            }
            return $l
        }
        ac { return ".ac [dict get $p VAR] [dict get $p NP] [dict get $p FSTART] [dict get $p FSTOP]" }
        dc { return ".dc [dict get $p SRC] [dict get $p START] [dict get $p STOP] [dict get $p STEP]" }
        meas {
            if {[dict get $p OP] eq "FIND"} {
                return ".meas tran [dict get $p NOME] FIND [dict get $p SINAL] AT=[dict get $p AT]"
            }
            set l ".meas tran [dict get $p NOME] [dict get $p OP] [dict get $p SINAL]"
            if {[dict get $p FROM] ne ""} { append l " FROM=[dict get $p FROM]" }
            if {[dict get $p TO] ne ""} { append l " TO=[dict get $p TO]" }
            return $l
        }
    }
    return ""
}

proc dir_open {} {
    if {![need_schem_screen]} return
    set ::DIRM [dict create tipo tran params [dir_defaults tran] linha 0]
    set ::DIRMOPEN 1
    set ::MSG "diretiva: j/k escolhe, t troca o tipo, Enter edita, Esc guarda, ? explica"
}

# Fecha o formulário e grava a linha. Com problema, fica aberto e mostra o motivo.
proc dir_leave {} {
    if {!$::DIRMOPEN} return
    set problema [dir_problem $::DIRM]
    if {$problema ne ""} { set ::MSG "não guardada: $problema (q cancela)"; return }
    set linha [dir_line $::DIRM]
    push_undo
    dict lappend ::DOC sim $linha
    set ::DIRMOPEN 0
    set ::MSG "diretiva: $linha"
}

proc dir_cancel {} {
    set ::DIRMOPEN 0
    set ::MSG "diretiva cancelada"
}

proc dir_rows {} {
    expr {1 + [llength [dtype_params [dict get $::DIRM tipo]]]}
}

proc dir_move {d} {
    set n [dir_rows]
    dict set ::DIRM linha [expr {max(0, min($n - 1, [dict get $::DIRM linha] + $d))}]
}

# Troca o tipo e mantém os parâmetros de mesmo nome.
proc dir_cycle {} {
    set atual [dict get $::DIRM tipo]
    set i [lsearch -exact $::DFORMAS $atual]
    set novo [lindex $::DFORMAS [expr {($i + 1) % [llength $::DFORMAS]}]]
    set params [dir_defaults $novo]
    dict for {k v} [dict get $::DIRM params] {
        if {[dict exists $params $k]} { dict set params $k $v }
    }
    dict set ::DIRM tipo $novo
    dict set ::DIRM params $params
    dict set ::DIRM linha 0
    set ::MSG "tipo: $novo"
}

proc dir_row_name {} {
    set linha [dict get $::DIRM linha]
    if {$linha == 0} { return tipo }
    lindex [lindex [dtype_params [dict get $::DIRM tipo]] [expr {$linha - 1}]] 0
}

proc dir_set {nome valor} {
    set tipo [dict get $::DIRM tipo]
    set p [string toupper $nome]
    if {![dict exists [dir_defaults $tipo] $p]} { return "campo desconhecido para $tipo: $nome" }
    dict set ::DIRM params $p $valor
    set problema [dir_problem $::DIRM]
    if {$problema ne ""} { return "$p = $valor ($problema)" }
    return "$p = $valor"
}

proc dir_unset {nome} {
    set tipo [dict get $::DIRM tipo]
    set p [string toupper $nome]
    set defs [dir_defaults $tipo]
    if {![dict exists $defs $p]} { return "campo desconhecido: $nome" }
    dict set ::DIRM params $p [dict get $defs $p]
    return "$p voltou ao padrão"
}

# :set NOME VALOR com o formulário de diretiva aberto.
proc dir_cmd_set {rest} {
    lassign [regexp -all -inline {\S+} $rest] nome valor
    if {$nome eq "" || $valor eq ""} { set ::MSG "uso: :set CAMPO VALOR"; return }
    set ::MSG [dir_set $nome $valor]
}

proc dir_key {key} {
    switch -- $key {
        j { dir_move 1 }
        k { dir_move -1 }
        t { dir_cycle }
        Return {
            if {[dict get $::DIRM linha] == 0} { dir_cycle; return }
            set ::MODE C
            set ::CMD "set [dir_row_name] "
        }
        x - d {
            if {[dict get $::DIRM linha] == 0} { dir_cycle; return }
            set ::MSG [dir_unset [dir_row_name]]
        }
        q { dir_cancel }
        : { set ::MODE C; set ::CMD "" }
        ? { help_toggle }
        Escape { dir_leave }
    }
}

}
