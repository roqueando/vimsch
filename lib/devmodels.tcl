# Modelos SPICE de componentes (fase S): catálogo de parâmetros, formulário de .model,
# biblioteca em ~/.vimsch/models e teste de modelo com ngspice. Sem Tk.

namespace eval ::vs {

set ::MODELLIB [file join [file home] .vimsch models]

# Catálogo: tipo -> rótulo e parâmetros {nome padrão unidade descrição}.
# Padrão vazio significa "sem valor" (infinito ou desligado). Valores do manual do ngspice 47.
proc def_mtype {tipo rotulo params} {
    dict set ::MTYPES $tipo [dict create label $rotulo params $params]
}
set ::MTYPES [dict create]

def_mtype D diodo {
    {IS 1e-14 A {corrente de saturação}}
    {N 1 - {coeficiente de emissão}}
    {RS 0 Ω {resistência série}}
    {TT 0 s {tempo de trânsito}}
    {CJO 0 F {capacitância de junção com polarização zero}}
    {VJ 1 V {potencial de junção}}
    {M 0.5 - {expoente de gradação da junção}}
    {BV {} V {tensão de ruptura reversa (vazio: sem ruptura)}}
    {IBV 1e-3 A {corrente na tensão de ruptura}}
}

set ::MBJT {
    {IS 1e-16 A {corrente de saturação de transporte}}
    {BF 100 - {ganho de corrente direto (beta)}}
    {NF 1 - {coeficiente de emissão direto}}
    {VAF {} V {tensão de Early direta (vazio: infinita)}}
    {BR 1 - {ganho de corrente reverso}}
    {RB 0 Ω {resistência de base}}
    {RC 0 Ω {resistência de coletor}}
    {CJE 0 F {capacitância base-emissor}}
    {VJE 0.75 V {potencial base-emissor}}
    {MJE 0.33 - {expoente de gradação base-emissor}}
    {TF 0 s {tempo de trânsito direto}}
    {CJC 0 F {capacitância base-coletor}}
    {VJC 0.75 V {potencial base-coletor}}
    {MJC 0.33 - {expoente de gradação base-coletor}}
    {TR 0 s {tempo de trânsito reverso}}
}
def_mtype NPN {transistor bipolar NPN} $::MBJT
def_mtype PNP {transistor bipolar PNP} $::MBJT

set ::MMOS {
    {VTO 0 V {tensão de limiar}}
    {KP 2e-5 {A/V²} {transcondutância}}
    {GAMMA 0 {V^0.5} {fator de corpo}}
    {PHI 0.6 V {potencial de superfície}}
    {LAMBDA 0 {1/V} {modulação do comprimento de canal}}
    {RD 0 Ω {resistência de dreno}}
    {RS 0 Ω {resistência de fonte}}
    {CBD 0 F {capacitância dreno-substrato}}
    {CBS 0 F {capacitância fonte-substrato}}
    {IS 1e-14 A {corrente de saturação do substrato}}
    {PB 0.8 V {potencial de junção do substrato}}
    {CGSO 0 {F/m} {capacitância porta-fonte por metro de canal}}
    {CGDO 0 {F/m} {capacitância porta-dreno por metro de canal}}
    {CGBO 0 {F/m} {capacitância porta-substrato por metro}}
}
def_mtype NMOS {MOSFET de canal N, nível 1} $::MMOS
def_mtype PMOS {MOSFET de canal P, nível 1} $::MMOS

proc mparam {tipo nome} {
    foreach p [dict get $::MTYPES $tipo params] {
        if {[lindex $p 0] eq $nome} { return $p }
    }
    return ""
}

proc mparam_names {tipo} {
    lmap p [dict get $::MTYPES $tipo params] { lindex $p 0 }
}

proc model_value_ok {v} {
    regexp -nocase {^[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d+)?(f|p|n|u|m|k|meg|g|t)?$} $v
}

proc model_name_ok {nome} {
    regexp {^[A-Za-z0-9][A-Za-z0-9_.+-]*$} $nome
}

# Cartão SPICE só com os parâmetros alterados, na ordem do catálogo.
proc model_card {nome tipo params} {
    set ps {}
    foreach p [mparam_names $tipo] {
        if {[dict exists $params $p]} { lappend ps "$p=[dict get $params $p]" }
    }
    return [format {.model %s %s(%s)} $nome $tipo [join $ps { }]]
}

# Inverso de model_card: retorna {type T params P} ou "" se o texto não é um cartão.
proc model_parse {texto} {
    if {![regexp -nocase {\.model\s+(\S+)\s+(\w+)\s*\(([^)]*)\)} $texto -> nome tipo corpo]} { return "" }
    set params [dict create]
    foreach kv [split $corpo " \t\n"] {
        if {$kv eq ""} continue
        lassign [split $kv =] k v
        dict set params [string toupper $k] $v
    }
    return [dict create type [string toupper $tipo] params $params]
}

proc model_lib_path {nome} {
    file join $::MODELLIB "$nome.lib"
}

proc model_load_lib {nome} {
    set path [model_lib_path $nome]
    if {![file exists $path]} { return "" }
    if {[catch {open $path r} f]} { return "" }
    set texto [read $f]
    close $f
    return [model_parse $texto]
}

proc model_save {} {
    set m $::MODEL
    if {[catch {file mkdir $::MODELLIB} err]} { return "erro: $err" }
    set path [model_lib_path [dict get $m nome]]
    if {[catch {open $path w} f]} { return "erro: $f" }
    puts $f [model_card [dict get $m nome] [dict get $m type] [dict get $m params]]
    close $f
    return "biblioteca: $path"
}

# Abre o modal de um modelo: do esquemático, da biblioteca, ou novo (com TIPO).
proc open_model {nome tipo} {
    if {![model_name_ok $nome]} { set ::MSG "nome inválido: $nome (letras, números e _ . + -)"; return }
    set m ""
    if {[dict exists $::DOC models $nome]} {
        set m [dict get $::DOC models $nome]
    } else {
        set m [model_load_lib $nome]
    }
    if {$m eq ""} {
        if {$tipo eq ""} { set ::MSG "modelo novo: informe o tipo (D, NPN, PNP, NMOS ou PMOS)"; return }
        if {![dict exists $::MTYPES $tipo]} { set ::MSG "tipo desconhecido: $tipo"; return }
        set m [dict create type $tipo params {}]
    }
    set ::MODEL [dict create nome $nome type [dict get $m type] params [dict get $m params] linha 0]
    set ::MODELOPEN 1
    set ::MTEST ""
    set ::MSG "modelo $nome: j/k escolhe, Enter edita, :w grava na biblioteca, Esc guarda e fecha"
}

# Fecha o modal e guarda o modelo no esquemático.
proc model_leave {} {
    if {!$::MODELOPEN} return
    set m $::MODEL
    set ::MODELOPEN 0
    set ::MTEST ""
    push_undo
    dict set ::DOC models [dict get $m nome] [dict create type [dict get $m type] params [dict get $m params]]
    set ::MSG "modelo [dict get $m nome] guardado no esquemático"
}

proc model_row_name {} {
    set m $::MODEL
    lindex [lindex [dict get $::MTYPES [dict get $m type] params] [dict get $m linha]] 0
}

proc model_move {d} {
    set n [llength [dict get $::MTYPES [dict get $::MODEL type] params]]
    set i [expr {max(0, min($n - 1, [dict get $::MODEL linha] + $d))}]
    dict set ::MODEL linha $i
}

proc model_set {nome valor} {
    set tipo [dict get $::MODEL type]
    set p [string toupper $nome]
    if {[mparam $tipo $p] eq ""} { return "parâmetro desconhecido para $tipo: $nome" }
    if {![model_value_ok $valor]} { return "valor inválido: $valor (número, com sufixo f p n u m k meg g t)" }
    dict set ::MODEL params $p $valor
    return "$p = $valor"
}

proc model_unset {nome} {
    set p [string toupper $nome]
    if {[mparam [dict get $::MODEL type] $p] eq ""} { return "parâmetro desconhecido: $nome" }
    dict unset ::MODEL params $p
    return "$p voltou ao padrão"
}

# Teclas da tela de modelo (modo N dentro da tela).
proc model_key {key} {
    if {$::MTEST ne ""} {
        if {$key in {Escape q}} { set ::MTEST ""; set ::MSG "gráfico fechado" }
        return
    }
    switch -- $key {
        j { model_move 1 }
        k { model_move -1 }
        Return {
            set ::MODE C
            set ::CMD "set [model_row_name] "
        }
        x - d { set ::MSG [model_unset [model_row_name]] }
        : { set ::MODE C; set ::CMD "" }
        ? { help_toggle }
        Escape { model_leave }
    }
}

# Circuito de teste por tipo: elementos, análise DC e expressão medida.
proc model_test_circuit {nome tipo} {
    switch -- $tipo {
        D {
            return [dict create el [list "D1 a 0 $nome" "V1 a 0 DC 0"] \
                an {.dc V1 0 0.9 0.001} expr {i(v1)}]
        }
        NMOS {
            return [dict create el [list "Vds d 0 DC 0" "Vgs g 0 DC 3" "M1 d g 0 0 $nome W=10u L=1u"] \
                an {.dc Vds 0 5 0.05} expr {i(vds)}]
        }
        PMOS {
            return [dict create el [list "Vds d 0 DC 0" "Vg g 0 DC 2" "Vs s 0 DC 5" "M1 d g s s $nome W=10u L=1u"] \
                an {.dc Vds 0 -5 -0.05} expr {i(vds)}]
        }
        NPN {
            return [dict create el [list "Vc c 0 DC 5" "Vb b 0 DC 0.6" "Q1 c b 0 $nome"] \
                an {.dc Vb 0.5 0.6 0.01} expr {i(vc)}]
        }
        PNP {
            return [dict create el [list "Vc c 0 DC -5" "Vb b 0 DC -0.6" "Q1 c b 0 $nome"] \
                an {.dc Vb -0.5 -0.6 -0.01} expr {i(vc)}]
        }
    }
    return ""
}

# Interpolação da tensão em que a corrente absoluta chega a 1 mA (curva do diodo).
proc diode_vf {pares} {
    set px ""
    set py ""
    foreach {x y} $pares {
        set y [expr {abs($y)}]
        if {$px ne "" && $py < 1e-3 && $y >= 1e-3} {
            return [expr {$px + (1e-3 - $py) / ($y - $py) * ($x - $px)}]
        }
        set px $x
        set py $y
    }
    return ""
}

# Roda o ngspice no circuito de teste e grava os pontos em ~/.vimsch/sim.
# Resultado em ::MSG: a medida-chave do tipo (diodo: Vf a 1 mA; MOS e BJT: corrente no último ponto).
proc model_test {} {
    set m $::MODEL
    set nome [dict get $m nome]
    set tipo [dict get $m type]
    set ::MTEST ""
    set circ [model_test_circuit $nome $tipo]
    if {$circ eq ""} { return "teste indisponível para $tipo" }
    if {[catch {file mkdir $::SIMDIR} err]} { return "erro: $err" }
    set cir [file join $::SIMDIR "${nome}_test.cir"]
    set csv [file join $::SIMDIR "${nome}_test.csv"]
    file delete -force $csv
    set linhas [list "* vimsch: teste do modelo $nome" {*}[dict get $circ el] \
        [model_card $nome $tipo [dict get $m params]] [dict get $circ an] \
        .control run "let vtest = [dict get $circ expr]" "wrdata $csv vtest" .endc .end]
    if {[catch {open $cir w} f]} { return "erro: $f" }
    puts $f [join $linhas \n]
    close $f
    if {[catch {exec ngspice -b $cir 2>@1} out]} {
        if {![file exists $csv]} { return "erro: ngspice falhou (veja $cir)" }
    }
    if {![file exists $csv]} { return "erro: ngspice não gerou dados (veja $cir)" }
    set pares {}
    set fh [open $csv r]
    while {[gets $fh linha] >= 0} {
        if {[llength $linha] >= 2} { lappend pares [lindex $linha 0] [lindex $linha 1] }
    }
    close $fh
    if {![llength $pares]} { return "erro: sem pontos no teste" }
    if {$tipo eq "D"} {
        set vf [diode_vf $pares]
        if {$vf eq ""} { set msg "teste $nome: 1 mA não atingido até 0,9 V" } else {
            set msg [format "teste %s: Vf a 1 mA = %.4f V" $nome $vf]
        }
    } else {
        set ultimo [lindex $pares end]
        set msg [format "teste %s: |I| no último ponto = %.4g A" $nome [expr {abs($ultimo)}]]
    }
    set ::MTEST [dict create titulo "teste do modelo $nome ($tipo)" msg $msg \
        xl [model_test_xlabel $tipo] log [expr {$tipo eq "D"}] pontos $pares]
    return $msg
}

# Rótulo do eixo X do teste: a tensão varrida pela análise DC.
proc model_test_xlabel {tipo} {
    switch -- $tipo {
        D { return "tensão no diodo (V)" }
        NMOS - PMOS { return "tensão dreno-fonte (V)" }
        NPN - PNP { return "tensão base-emissor (V)" }
    }
    return "tensão (V)"
}

}
