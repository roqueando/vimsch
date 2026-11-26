# Integração com o ngspice: execução em segundo plano, leitura do .raw, medidas e log. Sem Tk.

namespace eval ::vs {

set ::SIMDIR [file join [file home] .vimsch sim]
set ::SIMTIMEOUT 30000
set ::SIMBUSY 0
set ::SIMCH ""
set ::SIMOUT ""
set ::SIMRAW ""
set ::SIMCANCEL 0
set ::SIMTIMER ""
set ::SIMDATA [dict create]
set ::SIMRES [dict create]
set ::SIMLOG {}

# Lê um arquivo .raw (ASCII ou binário). Retorna dict com plotname, flags, vars,
# npoints e cols (nome -> lista de valores). Valores complexos viram pares {re im}.
proc raw_parse {bytes} {
    set mb "Binary:\n"
    set ma "Values:\n"
    set ib [string first $mb $bytes]
    set ia [string first $ma $bytes]
    if {$ib >= 0 && ($ia < 0 || $ib < $ia)} {
        set kind binary
        set i $ib
        set mlen [string length $mb]
    } elseif {$ia >= 0} {
        set kind ascii
        set i $ia
        set mlen [string length $ma]
    } else {
        error "arquivo raw sem seção de dados"
    }
    set head [string range $bytes 0 [expr {$i - 1}]]
    set body [string range $bytes [expr {$i + $mlen}] end]

    set plotname ""
    set flags ""
    set nvars 0
    set npoints 0
    set vars {}
    set inVars 0
    foreach line [split $head \n] {
        if {[regexp {^Plotname:\s*(.*)$} $line -> v]} {
            set plotname $v
        } elseif {[regexp {^Flags:\s*(.*)$} $line -> v]} {
            set flags $v
        } elseif {[regexp {^No\. Variables:\s*(\d+)} $line -> v]} {
            set nvars $v
        } elseif {[regexp {^No\. Points:\s*(\d+)} $line -> v]} {
            set npoints $v
        } elseif {$line eq "Variables:"} {
            set inVars 1
        } elseif {$inVars && [regexp {^\s+\d+\s+(\S+)\s+\S+} $line -> name]} {
            lappend vars $name
        }
    }
    if {[llength $vars] != $nvars || $nvars == 0} { error "cabeçalho do raw inconsistente" }
    set complex [expr {[string first complex $flags] >= 0}]
    set cpv [expr {$complex ? 2 : 1}]

    array set col {}
    foreach v $vars { set col($v) {} }
    if {$kind eq "binary"} {
        set total [expr {$npoints * $nvars * $cpv}]
        set nums {}
        binary scan $body d* nums
        if {[llength $nums] < $total} { error "dados binários incompletos" }
        set k 0
        for {set p 0} {$p < $npoints} {incr p} {
            foreach v $vars {
                if {$complex} {
                    lappend col($v) [list [lindex $nums $k] [lindex $nums [expr {$k+1}]]]
                    incr k 2
                } else {
                    lappend col($v) [lindex $nums $k]
                    incr k
                }
            }
        }
    } else {
        set toks [regexp -all -inline {\S+} $body]
        set k 0
        for {set p 0} {$p < $npoints} {incr p} {
            incr k
            foreach v $vars {
                set t [lindex $toks $k]
                incr k
                if {$complex} {
                    lassign [split $t ,] re im
                    lappend col($v) [list $re $im]
                } else {
                    lappend col($v) $t
                }
            }
        }
    }
    return [dict create plotname $plotname flags $flags vars $vars npoints $npoints cols [array get col]]
}

proc wave_name {name} {
    foreach v [dict get $::SIMDATA vars] {
        if {[string tolower $v] eq [string tolower $name]} { return $v }
    }
    return ""
}

# Valores de uma variável do último resultado (ex.: v(OUT)). Vazio se não existe.
proc sim_wave {name} {
    set v [wave_name $name]
    if {$v eq ""} { return {} }
    return [dict get [dict get $::SIMDATA cols] $v]
}

# Medidas .meas: linhas "nome = valor". Retorna dict nome -> valor.
proc meas_parse {text} {
    set out [dict create]
    foreach line [split $text \n] {
        if {[regexp {^\s*([A-Za-z_][\w.]*)\s*=\s*([-+]?[0-9.]+(?:[eE][-+]?[0-9]+)?)\s*$} $line -> n v]} {
            dict set out $n $v
        }
    }
    return $out
}

# Posição (x y) de um elemento citado numa mensagem: net ou referência de componente.
proc log_link {line} {
    ensure_nets
    foreach tok [regexp -all -inline {[A-Za-z_][A-Za-z0-9_]*} $line] {
        if {[dict exists $::NETPTS $tok]} {
            return [split [lindex [dict get $::NETPTS $tok] 0] ,]
        }
        dict for {id d} [dict get $::DOC syms] {
            if {[dict exists $d ref] && [dict get $d ref] eq $tok} {
                return [list [dict get $d x] [dict get $d y]]
            }
        }
    }
    return {}
}

# Mensagens de erro e aviso do log, com posição quando citam uma net ou componente.
# Cada entrada: {nível mensagem x y}; x e y ficam vazios se não houver ligação.
proc log_entries {text} {
    set out {}
    set seen [dict create]
    foreach line [split $text \n] {
        set trim [string trim $line]
        if {$trim eq ""} continue
        if {[regexp -nocase {error|singular|timestep too small|no such} $trim]} {
            set level erro
        } elseif {[regexp -nocase {warning} $trim]} {
            set level aviso
        } else {
            continue
        }
        if {[dict exists $seen $level$trim]} continue
        dict set seen $level$trim 1
        set pos [log_link $trim]
        if {[llength $pos] == 2} {
            lappend out [list $level $trim {*}$pos]
        } else {
            lappend out [list $level $trim "" ""]
        }
    }
    return $out
}

proc sim_readable {ch} {
    if {[catch {read $ch} data]} { set data "" }
    append ::SIMOUT $data
    if {[eof $ch]} {
        fileevent $ch readable {}
        after cancel $::SIMTIMER
        catch {close $ch} err
        sim_finish
        set ::SIMBUSY 0
    }
}

proc sim_start {} {
    if {$::SIMBUSY} { set ::MSG "simulação já em andamento"; return }
    if {![llength [sim_lines]]} { set ::MSG "defina uma diretiva de simulação com :sim"; return }
    if {[catch {file mkdir $::SIMDIR} err]} { set ::MSG "erro: $err"; return }
    set cir [file join $::SIMDIR run.cir]
    set raw [file join $::SIMDIR run.raw]
    # -r desliga .meas no modo batch; o raw é gravado por um bloco de controle.
    set control ".control\nrun\nwrite $raw\n.endc\n.end\n"
    set deck [regsub {\.end\n$} [netlist_text] $control]
    if {[catch {open $cir w} f]} { set ::MSG "erro: $f"; return }
    puts -nonewline $f $deck
    close $f
    catch {file delete -force $raw}
    set ::SIMSTAMP [doc_stamp]
    set cmd [list ngspice -b $cir]
    if {[catch {open "|$cmd 2>@1" r} ch]} { set ::MSG "erro ao iniciar ngspice: $ch"; return }
    fconfigure $ch -blocking 0
    fileevent $ch readable [list ::vs::sim_readable $ch]
    set ::SIMCH $ch
    set ::SIMBUSY 1
    set ::SIMOUT ""
    set ::SIMRAW $raw
    set ::SIMCANCEL 0
    set ::SIMTIMER [after $::SIMTIMEOUT [list ::vs::sim_cancel tempo]]
    set ::MSG "simulando..."
}

proc sim_cancel {why} {
    if {!$::SIMBUSY} return
    set ::SIMCANCEL 1
    foreach p [pid $::SIMCH] { catch {exec kill $p} }
    set ::MSG "cancelando ($why)"
}

proc sim_finish {} {
    if {$::SIMCANCEL} {
        set ::SIMLOG {}
        set ::MSG "simulação cancelada"
        return
    }
    set ::SIMLOG [log_entries $::SIMOUT]
    set ::SIMRES [meas_parse $::SIMOUT]
    set ::SIMDATA [dict create]
    if {[file exists $::SIMRAW]} {
        if {[catch {
            set fh [open $::SIMRAW rb]
            set bytes [read $fh]
            close $fh
            set ::SIMDATA [raw_parse $bytes]
        } err]} {
            lappend ::SIMLOG [list erro "raw ilegível: $err" "" ""]
        } else {
            plots_after_run
        }
    }
    set nerr 0
    foreach e $::SIMLOG { if {[lindex $e 0] eq "erro"} { incr nerr } }
    set pares {}
    dict for {n v} $::SIMRES {
        lappend pares "$n=[format %.4g $v]"
        if {[llength $pares] == 4} break
    }
    set ::MSG "simulação: [dict size $::SIMRES] medida(s)[expr {[llength $pares] ? " [join $pares {, }]" : ""}], $nerr erro(s)"
}

}
