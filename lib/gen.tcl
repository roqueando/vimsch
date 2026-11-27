# Gerador de sinais (fase G): formas de onda por formulário, cartão SPICE da fonte e
# prévia analítica. O formulário é um modal centralizado (:gen). Sem Tk.

namespace eval ::vs {

# Formas: tipo -> rótulo e parâmetros {nome padrão unidade descrição}, na ordem do cartão SPICE.
set ::GTYPES [dict create]
proc def_gtype {tipo rotulo params} {
    dict set ::GTYPES $tipo [dict create label $rotulo params $params]
}
set ::GFORMAS {SIN PULSE TRI}

def_gtype SIN {senoide} {
    {VO 0 V {nível contínuo (offset)}}
    {VA 1 V {amplitude}}
    {FREQ 1k Hz {frequência}}
    {TD 0 s {atraso antes do início}}
    {THETA 0 1/s {amortecimento exponencial}}
}
def_gtype PULSE {pulso (quadrada com PW = metade do período)} {
    {V1 0 V {nível baixo}}
    {V2 1 V {nível alto}}
    {TD 0 s {atraso antes do início}}
    {TR 1u s {tempo de subida}}
    {TF 1u s {tempo de descida}}
    {PW 500u s {tempo no nível alto}}
    {PER 1m s {período}}
}
def_gtype TRI {triângulo (subida e descida iguais)} {
    {V1 0 V {nível mínimo}}
    {V2 1 V {nível máximo}}
    {TD 0 s {atraso antes do início}}
    {PER 1m s {período}}
}

proc gen_params {tipo} {
    dict get $::GTYPES $tipo params
}

proc gen_defaults {tipo} {
    set d [dict create]
    foreach p [gen_params $tipo] { dict set d [lindex $p 0] [lindex $p 1] }
    return $d
}

# Valor numérico de um número SPICE (1k, 500u, 2meg). Entrada inválida vira 0.
proc gen_num {v} {
    if {![regexp -nocase {^([-+]?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?)(meg|[fpnumkgt])?$} $v -> n suf]} { return 0.0 }
    set mult [dict create f 1e-15 p 1e-12 n 1e-9 u 1e-6 m 1e-3 k 1e3 meg 1e6 g 1e9 t 1e12]
    set m [expr {$suf eq "" ? 1.0 : [dict get $mult [string tolower $suf]]}]
    return [expr {double($n) * $m}]
}

# Cartão da fonte, por exemplo SIN(0 1 1k 0 0). O triângulo vira PULSE com subida e descida iguais.
proc gen_card {g} {
    set p [dict get $g params]
    switch -- [dict get $g tipo] {
        SIN {
            return "SIN([join [lmap k {VO VA FREQ TD THETA} { dict get $p $k }] { }])"
        }
        PULSE {
            return "PULSE([join [lmap k {V1 V2 TD TR TF PW PER} { dict get $p $k }] { }])"
        }
        TRI {
            set per [gen_num [dict get $p PER]]
            set meio [format %.9g [expr {$per / 2.0}]]
            return "PULSE([dict get $p V1] [dict get $p V2] [dict get $p TD] $meio $meio 0 [format %.9g $per])"
        }
    }
    return "DC 0"
}

# Cartão de um gerador guardado no documento; "" se o nome não existe.
proc gen_netlist {nome} {
    if {![dict exists $::DOC gens $nome]} { return "" }
    return [gen_card [dict get $::DOC gens $nome]]
}

# Valor da forma no instante t (s): pulso e triângulo seguem a mesma regra de PULSE.
proc gen_pulse_at {v1 v2 td tr tf pw per t} {
    if {$t < $td || $per <= 0} { return $v1 }
    set tt [expr {fmod($t - $td, $per)}]
    if {$tt < $tr} { return [expr {$v1 + ($v2 - $v1) * $tt / $tr}] }
    if {$tt < $tr + $pw} { return $v2 }
    if {$tt < $tr + $pw + $tf} { return [expr {$v2 + ($v1 - $v2) * ($tt - $tr - $pw) / $tf}] }
    return $v1
}

proc gen_at {g t} {
    set p [dict get $g params]
    switch -- [dict get $g tipo] {
        SIN {
            set vo [gen_num [dict get $p VO]]
            set td [gen_num [dict get $p TD]]
            if {$t < $td} { return $vo }
            set va [gen_num [dict get $p VA]]
            set f [gen_num [dict get $p FREQ]]
            set th [gen_num [dict get $p THETA]]
            return [expr {$vo + $va * exp(-$th * ($t - $td)) * sin(2 * acos(-1) * $f * ($t - $td))}]
        }
        PULSE {
            return [gen_pulse_at [gen_num [dict get $p V1]] [gen_num [dict get $p V2]] [gen_num [dict get $p TD]] \
                [gen_num [dict get $p TR]] [gen_num [dict get $p TF]] [gen_num [dict get $p PW]] \
                [gen_num [dict get $p PER]] $t]
        }
        TRI {
            set per [gen_num [dict get $p PER]]
            return [gen_pulse_at [gen_num [dict get $p V1]] [gen_num [dict get $p V2]] [gen_num [dict get $p TD]] \
                [expr {$per / 2.0}] [expr {$per / 2.0}] 0.0 $per $t]
        }
    }
    return 0.0
}

# Prévia: 2 períodos com 200 amostras, como {t y} (t em segundos). Vazio se o período não é válido.
proc gen_preview {g} {
    set per [expr {[dict get $g tipo] eq "SIN" ? 1.0 / max(1e-12, [gen_num [dict get $g params FREQ]]) \
        : [gen_num [dict get $g params PER]]}]
    if {$per <= 0} { return {} }
    set out {}
    for {set i 0} {$i < 200} {incr i} {
        set t [expr {2.0 * $per * $i / 199.0}]
        lappend out $t [gen_at $g $t]
    }
    return $out
}

# Modal aberto: qualquer modal bloqueia o mouse e os comandos fora dele.
proc modal_open {} {
    expr {$::MODELOPEN || $::GENOPEN || $::SYMMOPEN || $::DIRMOPEN}
}

proc gen_new {nome} {
    dict create nome $nome tipo SIN params [gen_defaults SIN]
}

proc open_gen {nome} {
    if {![model_name_ok $nome]} { set ::MSG "nome inválido: $nome (letras, números e _ . + -)"; return }
    set g [expr {[dict exists $::DOC gens $nome] ? [dict merge [dict create nome $nome] [dict get $::DOC gens $nome]] : [gen_new $nome]}]
    set ::GEN [dict replace $g linha 0]
    set ::GENOPEN 1
    set ::MSG "gerador $nome: j/k escolhe, Enter edita a linha, t troca a forma, Esc guarda e fecha"
}

# Fecha o modal e guarda o gerador no documento.
proc gen_leave {} {
    if {!$::GENOPEN} return
    set g $::GEN
    set ::GENOPEN 0
    push_undo
    dict set ::DOC gens [dict get $g nome] [dict create tipo [dict get $g tipo] params [dict get $g params]]
    set ::MSG "gerador [dict get $g nome] guardado no esquemático"
}

proc gen_rows {} {
    expr {1 + [llength [gen_params [dict get $::GEN tipo]]]}
}

proc gen_move {d} {
    set n [gen_rows]
    dict set ::GEN linha [expr {max(0, min($n - 1, [dict get $::GEN linha] + $d))}]
}

# Troca a forma e mantém os parâmetros que existem nas duas formas (ex.: TD, V1, V2).
proc gen_cycle {} {
    set atual [dict get $::GEN tipo]
    set i [lsearch -exact $::GFORMAS $atual]
    set novo [lindex $::GFORMAS [expr {($i + 1) % [llength $::GFORMAS]}]]
    set params [gen_defaults $novo]
    dict for {k v} [dict get $::GEN params] {
        if {[dict exists $params $k]} { dict set params $k $v }
    }
    dict set ::GEN tipo $novo
    dict set ::GEN params $params
    set ::MSG "forma: $novo"
}

proc gen_row_name {} {
    set linha [dict get $::GEN linha]
    if {$linha == 0} { return forma }
    lindex [lindex [gen_params [dict get $::GEN tipo]] [expr {$linha - 1}]] 0
}

proc gen_set {nome valor} {
    set tipo [dict get $::GEN tipo]
    set p [string toupper $nome]
    if {![dict exists [gen_defaults $tipo] $p]} { return "parâmetro desconhecido para $tipo: $nome" }
    if {![model_value_ok $valor]} { return "valor inválido: $valor (número, com sufixo f p n u m k meg g t)" }
    dict set ::GEN params $p $valor
    return "$p = $valor"
}

proc gen_unset {nome} {
    set tipo [dict get $::GEN tipo]
    set p [string toupper $nome]
    set defs [gen_defaults $tipo]
    if {![dict exists $defs $p]} { return "parâmetro desconhecido: $nome" }
    dict set ::GEN params $p [dict get $defs $p]
    return "$p voltou ao padrão"
}

# Teclas do modal (modo N dentro do modal). Enter em "forma" troca a forma; nos demais abre :set.
proc gen_key {key} {
    switch -- $key {
        j { gen_move 1 }
        k { gen_move -1 }
        t { gen_cycle }
        Return {
            if {[dict get $::GEN linha] == 0} { gen_cycle; return }
            set ::MODE C
            set ::CMD "set [gen_row_name] "
        }
        x - d {
            if {[dict get $::GEN linha] == 0} { gen_cycle; return }
            set ::MSG [gen_unset [gen_row_name]]
        }
        : { set ::MODE C; set ::CMD "" }
        ? { help_toggle }
        Escape { gen_leave }
    }
}

# Comandos :set e :unset quando o modal de gerador está aberto.
proc gen_cmd_set {rest} {
    lassign [regexp -all -inline {\S+} $rest] nome valor
    if {$nome eq "" || $valor eq ""} { set ::MSG "uso: :set PARÂMETRO VALOR"; return }
    set ::MSG [gen_set $nome $valor]
}

}
