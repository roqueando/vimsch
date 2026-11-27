# Gráficos no esquemático: dados, janela de visualização, decimação, cursores e CSV.
# Sem Tk. As medidas dos gráficos ficam em unidades do esquemático (margens incluídas).

namespace eval ::vs {

# Margens em pixels (o texto não muda de tamanho com o zoom): esquerda para os valores do eixo Y,
# topo para título e legenda, base para os valores do eixo X e a linha do cursor.
set ::PLOT_ML 72
set ::PLOT_MR 12
set ::PLOT_MT 36
set ::PLOT_MB 46
set ::PLOT_GRIP 12
set ::PLOT_W 300
set ::PLOT_H 180
set ::PLOT_COLORS {#89b4fa #a6e3a1 #f9e2af #f38ba8 #cba6f7 #94e2d5}
set ::PLOTDATA [dict create]
set ::BUCKETCACHE [dict create]
set ::PLOTCUR [dict create]
set ::STAMP_DOC ""
set ::STAMP ""

proc plot_list {} {
    if {[dict exists $::DOC plots]} { return [dict get $::DOC plots] }
    return {}
}

proc set_plot_list {plots} {
    dict set ::DOC plots $plots
}

proc new_plot {x y} {
    dict create x $x y $y w $::PLOT_W h $::PLOT_H traces {} mode lin xr {} data "" stamp ""
}

proc plot_add {x y} {
    push_undo
    set_plot_list [concat [plot_list] [list [new_plot $x $y]]]
    set ::MSG "plot [llength [plot_list]]"
}

proc plot_at {x y} {
    set i 0
    foreach p [plot_list] {
        set px [dict get $p x]
        set py [dict get $p y]
        if {$x >= $px && $x <= $px + [dict get $p w] && $y >= $py && $y <= $py + [dict get $p h]} {
            return $i
        }
        incr i
    }
    return -1
}

# Gráfico sob o cursor, ou o último criado.
proc plot_target {} {
    set i [plot_at $::CX $::CY]
    if {$i >= 0} { return $i }
    return [expr {[llength [plot_list]] - 1}]
}

proc plot_set_at {i p} {
    set plots [plot_list]
    lset plots $i $p
    set_plot_list $plots
}

# Checksum do netlist: o gráfico guarda o checksum da simulação que o gerou.
proc doc_stamp {} {
    if {$::STAMP_DOC ne $::DOC} {
        set ::STAMP [zlib crc32 [netlist_text]]
        set ::STAMP_DOC $::DOC
    }
    return $::STAMP
}

proc plot_outdated {p} {
    expr {[dict get $p stamp] ne "" && [dict get $p stamp] ne [doc_stamp]}
}

# Pasta de dados de um esquemático: <arquivo>.vdata ao lado do .vsch.
proc plot_dir_for {file} {
    return "[file rootname $file].vdata"
}

# Variáveis do esquemático, mesmo quando a tela ativa é outra.
proc schem_get {var} {
    if {$::SCREEN eq "schem"} { return [set ::$var] }
    return [dict get $::SCREENDATA schem $var]
}

proc schem_set {var val} {
    if {$::SCREEN eq "schem"} { set ::$var $val } else { dict set ::SCREENDATA schem $var $val }
}

# Depois de uma simulação bem-sucedida: copia o .raw para a pasta de dados e
# marca os gráficos com o checksum da simulação.
proc plots_after_run {} {
    set doc [schem_get DOC]
    if {![dict exists $doc plots] || ![llength [dict get $doc plots]]} return
    set file [schem_get FILE]
    set dir [plot_dir_for $file]
    file mkdir $dir
    set dst [file join $dir run.raw]
    file copy -force $::SIMRAW $dst
    # Caminho relativo à pasta do esquemático, para o projeto poder ser movido.
    set rel [file join [file tail $dir] run.raw]
    set plots {}
    foreach p [dict get $doc plots] {
        dict set p data $rel
        dict set p stamp $::SIMSTAMP
        lappend plots $p
    }
    dict set doc plots $plots
    schem_set DOC $doc
}

# Carrega (com cache) o .raw de um gráfico. Vazio se não há dados.
# Caminho absoluto do .raw de um gráfico: relativo à pasta do esquemático.
proc plot_data_path {rel} {
    if {$rel eq ""} { return "" }
    if {[file pathtype $rel] eq "absolute"} { return $rel }
    return [file join [file dirname [schem_get FILE]] $rel]
}

proc plot_raw {rel} {
    set path [plot_data_path $rel]
    if {$path eq "" || ![file exists $path]} { return {} }
    set key "$path:[file mtime $path]:[file size $path]"
    if {[dict exists $::PLOTDATA $key]} { return [dict get $::PLOTDATA $key] }
    if {[catch {
        set fh [open $path rb]
        set bytes [read $fh]
        close $fh
        set d [raw_parse $bytes]
    }]} {
        set d {}
    }
    dict set ::PLOTDATA $key $d
    return $d
}

proc raw_column {d name} {
    foreach v [dict get $d vars] {
        if {[string tolower $v] eq [string tolower $name]} {
            return [dict get [dict get $d cols] $v]
        }
    }
    return {}
}

proc plot_vars {p} {
    set d [plot_raw [dict get $p data]]
    if {![dict size $d]} { return {} }
    return [dict get $d vars]
}

# Valor de um ponto segundo o modo: lin (magnitude se complexo), db ou phase.
proc trace_value {v mode} {
    if {[llength $v] == 2} {
        lassign $v re im
        switch -- $mode {
            db { set m [expr {hypot($re, $im)}]; return [expr {$m > 0 ? 20*log10($m) : -300.0}] }
            phase { return [expr {atan2($im, $re) * 180.0 / acos(-1)}] }
            default { return [expr {hypot($re, $im)}] }
        }
    }
    switch -- $mode {
        db { return [expr {$v != 0 ? 20*log10(abs($v)) : -300.0}] }
        phase { return [expr {$v >= 0 ? 0.0 : 180.0}] }
        default { return $v }
    }
}

# Janela de visualização em X: zoom salvo ou faixa completa dos dados.
proc plot_xrange {p} {
    if {[llength [dict get $p xr]] == 2} { return [dict get $p xr] }
    set d [plot_raw [dict get $p data]]
    if {![dict size $d]} { return {0 1} }
    set xs [raw_column $d [lindex [dict get $d vars] 0]]
    set first [lindex $xs 0]
    set last [lindex $xs end]
    if {[llength $first] == 2} { set first [lindex $first 0]; set last [lindex $last 0] }
    if {$first == $last} { return [list $first [expr {$first + 1}]] }
    return [list $first $last]
}

# Reduz uma traça a no máximo nb faixas (min e max por faixa), preservando picos.
# Retorna lista de {x ymin ymax}, com x no centro da faixa.
proc plot_buckets {p name nb} {
    set path [dict get $p data]
    set mode [dict get $p mode]
    lassign [plot_xrange $p] xa xb
    set key "$path|$name|$mode|$xa|$xb|$nb"
    if {[dict exists $::BUCKETCACHE $key]} { return [dict get $::BUCKETCACHE $key] }
    set d [plot_raw $path]
    if {![dict size $d]} { return {} }
    set xs [raw_column $d [lindex [dict get $d vars] 0]]
    set ys [raw_column $d $name]
    if {![llength $ys]} { return {} }
    array set mn {}
    array set mx {}
    set span [expr {$xb - $xa}]
    set n [llength $xs]
    for {set i 0} {$i < $n} {incr i} {
        set x [lindex $xs $i]
        if {[llength $x] == 2} { set x [lindex $x 0] }
        if {$x < $xa || $x > $xb} continue
        set b [expr {$span > 0 ? int(($x - $xa) / $span * $nb) : 0}]
        if {$b >= $nb} { set b [expr {$nb - 1}] }
        set y [trace_value [lindex $ys $i] $mode]
        if {![info exists mn($b)] || $y < $mn($b)} { set mn($b) $y }
        if {![info exists mx($b)] || $y > $mx($b)} { set mx($b) $y }
    }
    set out {}
    for {set b 0} {$b < $nb} {incr b} {
        if {![info exists mn($b)]} continue
        set cx [expr {$xa + ($b + 0.5) * $span / $nb}]
        lappend out [list $cx $mn($b) $mx($b)]
    }
    dict set ::BUCKETCACHE $key $out
    return $out
}

# Índice do ponto mais próximo de x na primeira traça (eixo X).
proc plot_nearest {p x} {
    set d [plot_raw [dict get $p data]]
    if {![dict size $d]} { return -1 }
    set xs [raw_column $d [lindex [dict get $d vars] 0]]
    set best -1
    set bestd 1e300
    set i 0
    foreach v $xs {
        set xv [expr {[llength $v] == 2 ? [lindex $v 0] : $v}]
        set dd [expr {abs($xv - $x)}]
        if {$dd < $bestd} { set bestd $dd; set best $i }
        incr i
    }
    return $best
}

# Nome de sinal existente nas variáveis do .raw (sem diferenciar maiúsculas).
proc plot_has_var {vars nome} {
    foreach v $vars { if {[string equal -nocase $v $nome]} { return 1 } }
    return 0
}

# Texto de um valor do readout: "-" quando o traço não existe nos dados.
proc fmt_plot_value {v} {
    if {[string is double -strict $v]} { return [format %.4g $v] }
    return "-"
}

# Valor de uma traça no índice dado, no modo do gráfico.
proc plot_value_at {p name idx} {
    set d [plot_raw [dict get $p data]]
    set ys [raw_column $d $name]
    if {$idx < 0 || $idx >= [llength $ys]} { return "" }
    return [trace_value [lindex $ys $idx] [dict get $p mode]]
}

proc plot_x_at {p idx} {
    set d [plot_raw [dict get $p data]]
    set xs [raw_column $d [lindex [dict get $d vars] 0]]
    set v [lindex $xs $idx]
    return [expr {[llength $v] == 2 ? [lindex $v 0] : $v}]
}

proc plot_csv {p} {
    set d [plot_raw [dict get $p data]]
    if {![dict size $d]} { return "" }
    set xname [lindex [dict get $d vars] 0]
    set names [dict get $p traces]
    set lines [list [join [list $xname {*}$names] ,]]
    set xs [raw_column $d $xname]
    set cols {}
    foreach t $names {
        set ys [raw_column $d $t]
        set vals {}
        foreach y $ys { lappend vals [trace_value $y [dict get $p mode]] }
        lappend cols $vals
    }
    set n [llength $xs]
    for {set i 0} {$i < $n} {incr i} {
        set row [list [expr {[llength [lindex $xs $i]] == 2 ? [lindex [lindex $xs $i] 0] : [lindex $xs $i]}]]
        foreach c $cols { lappend row [lindex $c $i] }
        lappend lines [join $row ,]
    }
    return [join $lines \n]\n
}

# Zoom em X centrado em x (fator < 1 aproxima). Limita à faixa completa.
# Zoom por giro: cada passo muda a faixa em 10%. A faixa vai de 1/200 da faixa dos dados
# (zoom máximo) até 4 vezes essa faixa (afastar além dos dados). O ponto x fica sob o ponteiro.
set ::PLOT_ZSTEP 0.9
set ::PLOT_ZMIN 0.005
set ::PLOT_ZMAX 4.0

proc plot_zoom {i x dir} {
    set p [lindex [plot_list] $i]
    lassign [plot_full_range $p] fa fb
    lassign [plot_xrange $p] a b
    set full [expr {double($fb - $fa)}]
    if {$full <= 0} return
    set span [expr {double($b - $a)}]
    set f [expr {$dir > 0 ? $::PLOT_ZSTEP : 1.0 / $::PLOT_ZSTEP}]
    set novo [expr {$span * $f}]
    set novo [expr {max($full * $::PLOT_ZMIN, min($full * $::PLOT_ZMAX, $novo))}]
    set r [expr {($x - $a) / $span}]
    set na [expr {$x - $r * $novo}]
    dict set p xr [list $na [expr {$na + $novo}]]
    plot_set_at $i $p
}

# Valor X (no eixo do gráfico) sob um pixel, sem arredondar para o grid.
proc plot_x_of_px {p px} {
    lassign [plot_xrange $p] a b
    lassign [plot_inner $p] ax0 ay0 ax1 ay1
    set ox [expr {$::OX + [side_w]}]
    set sch [expr {($px - $ox) / double($::Z)}]
    return [expr {$a + ($sch - $ax0) / double($ax1 - $ax0) * ($b - $a)}]
}

proc plot_full_range {p} {
    dict set p xr {}
    return [plot_xrange $p]
}

# Área útil do gráfico {ax0 ay0 ax1 ay1} em unidades do esquemático. As margens em pixel
# viram unidades pelo zoom atual, então textos e traços ficam alinhados em qualquer escala.
proc plot_inner {p} {
    set z [expr {double($::Z)}]
    set x0 [dict get $p x]
    set y0 [dict get $p y]
    return [list [expr {$x0 + $::PLOT_ML / $z}] [expr {$y0 + $::PLOT_MT / $z}] \
        [expr {$x0 + [dict get $p w] - $::PLOT_MR / $z}] [expr {$y0 + [dict get $p h] - $::PLOT_MB / $z}]]
}

# Mapeamento X do gráfico em unidades do esquemático.
proc plot_sx_of {p x} {
    lassign [plot_xrange $p] a b
    lassign [plot_inner $p] ax0 ay0 ax1 ay1
    set span [expr {$b - $a}]
    if {$span == 0} { return $ax0 }
    return [expr {$ax0 + ($x - $a) / $span * ($ax1 - $ax0)}]
}

proc plot_x_of_sch {p sx_val} {
    lassign [plot_xrange $p] a b
    lassign [plot_inner $p] ax0 ay0 ax1 ay1
    return [expr {$a + ($sx_val - $ax0) / double($ax1 - $ax0) * ($b - $a)}]
}

# Parte do gráfico sob o ponto em pixel: {índice move} no cabeçalho, {índice resize} no canto
# inferior direito, ou vazio (o clique é do cursor).
proc plot_hit {px py} {
    if {$::SCREEN ne "schem"} { return {} }
    set i 0
    foreach p [plot_list] {
        set bx0 [sx [dict get $p x]]
        set by0 [sy [dict get $p y]]
        set bx1 [sx [expr {[dict get $p x] + [dict get $p w]}]]
        set by1 [sy [expr {[dict get $p y] + [dict get $p h]}]]
        if {$px >= $bx0 && $px <= $bx1 && $py >= $by0 && $py <= $by1} {
            if {$px >= $bx1 - $::PLOT_GRIP && $py >= $by1 - $::PLOT_GRIP} { return [list $i resize] }
            if {$py <= $by0 + $::PLOT_MT} { return [list $i move] }
            return {}
        }
        incr i
    }
    return {}
}

# Tamanho mínimo em unidades: a área útil precisa de pelo menos 120 x 80 px.
proc plot_min_size {} {
    set z [expr {double($::Z)}]
    set mw [expr {int(ceil(($::PLOT_ML + $::PLOT_MR + 120) / $z / $::G)) * $::G}]
    set mh [expr {int(ceil(($::PLOT_MT + $::PLOT_MB + 80) / $z / $::G)) * $::G}]
    return [list $mw $mh]
}

# Início do arraste (mover ou redimensionar). O cursor já está no ponto do clique.
proc plot_drag_start {i parte} {
    set p [lindex [plot_list] $i]
    push_undo
    set ::PDRAG [dict create i $i parte $parte sx0 $::CX sy0 $::CY \
        x0 [dict get $p x] y0 [dict get $p y] w0 [dict get $p w] h0 [dict get $p h]]
}

# Cada movimento reposiciona o gráfico pelo deslocamento do cursor, em múltiplos do grid.
proc plot_drag_step {} {
    set d $::PDRAG
    set i [dict get $d i]
    set p [lindex [plot_list] $i]
    set dx [expr {$::CX - [dict get $d sx0]}]
    set dy [expr {$::CY - [dict get $d sy0]}]
    if {[dict get $d parte] eq "move"} {
        dict set p x [expr {[dict get $d x0] + $dx}]
        dict set p y [expr {[dict get $d y0] + $dy}]
    } else {
        lassign [plot_min_size] mw mh
        dict set p w [expr {max($mw, [dict get $d w0] + $dx)}]
        dict set p h [expr {max($mh, [dict get $d h0] + $dy)}]
    }
    plot_set_at $i $p
}

proc need_schem_screen {} {
    if {$::SCREEN eq "schem"} { return 1 }
    set ::MSG "gráficos ficam no esquemático (use :schem)"
    return 0
}

# Comandos de gráfico (chamados pelo editor).
proc plot_cmd_trace {names} {
    if {![need_schem_screen]} return
    set i [plot_target]
    if {$i < 0} { set ::MSG "crie um gráfico com :plot"; return }
    set p [lindex [plot_list] $i]
    if {![llength $names]} {
        set vars [plot_vars $p]
        set ::MSG [expr {[llength $vars] ? "variáveis: [join $vars {, }]" : "sem dados: rode :run antes"}]
        return
    }
    set vars [plot_vars $p]
    set faltam {}
    foreach n $names {
        if {[llength $vars] && ![plot_has_var $vars $n]} { lappend faltam $n }
    }
    if {[llength $faltam]} {
        set ::MSG "sinal inexistente: [join $faltam {, }] (variáveis: [join $vars {, }])"
        return
    }
    push_undo
    foreach n $names {
        if {$n ni [dict get $p traces]} { dict lappend p traces $n }
    }
    plot_set_at $i $p
    set ::MSG "traços: [join [dict get $p traces] {, }]"
}

proc plot_cmd_mode {m} {
    if {![need_schem_screen]} return
    if {[lsearch -exact {lin db phase} $m] < 0} { set ::MSG "modos: lin, db, phase"; return }
    set i [plot_target]
    if {$i < 0} { set ::MSG "crie um gráfico com :plot"; return }
    set p [lindex [plot_list] $i]
    dict set p mode $m
    plot_set_at $i $p
    set ::MSG "modo: $m"
}

proc plot_cmd_xlim {a b} {
    if {![need_schem_screen]} return
    if {![string is double -strict $a] || ![string is double -strict $b] || $a >= $b} {
        set ::MSG "uso: :xlim INICIO FIM"
        return
    }
    set i [plot_target]
    if {$i < 0} { set ::MSG "crie um gráfico com :plot"; return }
    set p [lindex [plot_list] $i]
    dict set p xr [list $a $b]
    plot_set_at $i $p
}

proc plot_cmd_csv {path} {
    if {![need_schem_screen]} return
    set i [plot_target]
    if {$i < 0} { set ::MSG "crie um gráfico com :plot"; return }
    set text [plot_csv [lindex [plot_list] $i]]
    if {$text eq ""} { set ::MSG "sem dados para exportar"; return }
    if {[catch {open $path w} f]} { set ::MSG "erro: $f"; return }
    puts -nonewline $f $text
    close $f
    set ::MSG "csv: $path"
}

proc set_cursor {i which x} {
    dict set ::PLOTCUR "$i$which" $x
}

proc get_cursor {i which} {
    if {[dict exists $::PLOTCUR "$i$which"]} { return [dict get $::PLOTCUR "$i$which"] }
    return ""
}

proc plot_readout {i} {
    set p [lindex [plot_list] $i]
    set out {}
    set xa [get_cursor $i A]
    set xb [get_cursor $i B]
    set xname [lindex [plot_vars $p] 0]
    if {$xa ne ""} {
        set ia [plot_nearest $p $xa]
        lappend out "A $xname=[format %.4g [plot_x_at $p $ia]]"
        foreach t [dict get $p traces] { lappend out "$t=[fmt_plot_value [plot_value_at $p $t $ia]]" }
    }
    if {$xb ne ""} {
        set ib [plot_nearest $p $xb]
        lappend out "B $xname=[format %.4g [plot_x_at $p $ib]]"
    }
    if {$xa ne "" && $xb ne ""} { lappend out "dX=[format %.4g [expr {$xb - $xa}]]" }
    return [join $out "  "]
}

}
