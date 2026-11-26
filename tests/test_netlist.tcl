tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]

# Coloca um símbolo com valor opcional e rotação.
proc th_place {type x y {value ""} {rot 0}} {
    set id [::vs::add_sym $type $x $y]
    dict set ::DOC syms $id rot $rot
    if {$value ne ""} { dict set ::DOC syms $id props value $value }
    return $id
}

# Rótulo sobre um pino: conecta pinos sem desenhar fios.
proc th_tag {name x y} {
    ::vs::add_label $name $x $y
}

# Executa o netlist atual no ngspice em modo batch e devolve a saída.
proc th_ngspice {} {
    set f [file join [::tcltest::temporaryDirectory] vimsch_test.cir]
    set fh [open $f w]
    puts -nonewline $fh [::vs::netlist_text]
    close $fh
    set out [exec ngspice -b $f 2>@1]
    file delete -force $f
    return $out
}

proc th_meas {out name} {
    if {![regexp -line "^$name\\s*=\\s*(\\S+)" $out -> v]} { return "sem medida: $name" }
    return $v
}

proc th_close {a b tol} {
    expr {abs($a - $b) <= $tol}
}

tcltest::test netlist-divisor-linhas {netlist do divisor tem os elementos e os nós esperados} -setup {
    ::vs::reset
    th_place V 0 0 5
    th_place R 100 -40 10k
    th_place R 140 40 10k 1
    th_place GND 0 40
    th_place GND 140 80
    th_tag IN 0 -40
    th_tag IN 60 -40
    th_tag OUT 140 -40
    th_tag OUT 140 0
} -body {
    set lines [split [string trim [::vs::netlist_text]] \n]
    list [lsearch -exact $lines {V1 IN 0 DC 5}] [lsearch -exact $lines {R1 IN OUT 10k}] [lsearch -exact $lines {R2 OUT 0 10k}]
} -result {1 2 3}

tcltest::test netlist-valor-spice {valores como 4k7 viram 4.7k} -body {
    list [::vs::spice_value 4k7] [::vs::spice_value 10u] [::vs::spice_value 2M2]
} -result {4.7k 10u 2.2M}

tcltest::test netlist-modelo-mos {transistores geram o cartão .model no netlist} -setup {
    ::vs::reset
    th_place NMOS 0 0
} -body {
    set text [::vs::netlist_text]
    list [string match "*.model NMOS NMOS (vto=0.7 kp=100u)*" $text] [string match "*M1 * * * * NMOS*" $text]
} -result {1 1}

tcltest::test netlist-aviso-sem-gnd {netlist sem GND gera aviso} -setup {
    ::vs::reset
    th_place R 0 0 1k
} -body {
    expr {"sem GND: o nó 0 não existe" in [::vs::netlist_warnings]}
} -result 1

tcltest::test netlist-diretiva-sim {:sim adiciona diretivas antes de .end} -setup {
    ::vs::reset
    th_place R 0 0 1k
    th_place GND 0 40
    th_place GND 40 0
} -body {
    th_keys ":sim .op"
    th_ret
    th_keys ":sim .tran 1u 1u"
    th_ret
    set lines [split [string trim [::vs::netlist_text]] \n]
    list [lindex $lines end] [lindex $lines end-1] [lindex $lines end-2]
} -result {.end {.tran 1u 1u} .op}

tcltest::test netlist-export-cmd {:export grava o arquivo .cir} -setup {
    ::vs::reset
    th_place GND 0 0
    set path [file join [::tcltest::temporaryDirectory] vimsch_export_test.cir]
} -body {
    th_keys ":export $path"
    th_ret
    list [file exists $path] [string match "exportado*" $::MSG]
} -cleanup {
    file delete -force $path
} -result {1 1}

tcltest::test ngspice-divisor {divisor resistivo: V(out)=2.5 V} -constraints ngspice -setup {
    ::vs::reset
    th_place V 0 0 5
    th_place R 100 -40 10k
    th_place R 140 40 10k 1
    th_place GND 0 40
    th_place GND 140 80
    th_tag IN 0 -40
    th_tag IN 60 -40
    th_tag OUT 140 -40
    th_tag OUT 140 0
    dict set ::DOC sim [list {.tran 1u 1u} {.meas tran vo find v(OUT) at=0}]
} -body {
    th_close [th_meas [th_ngspice] vo] 2.5 0.001
} -result 1

tcltest::test ngspice-inversor {amplificador inversor com ganho -Rf/Rin = -10} -constraints ngspice -setup {
    ::vs::reset
    th_place V 0 0 0.5
    th_place GND 0 40
    th_place R 100 -40 1k
    th_place OPAMP 200 0
    th_place R 200 -80 10k
    th_place GND 160 -10
    th_tag VIN 0 -40
    th_tag VIN 60 -40
    th_tag VN 140 -40
    th_tag VN 160 10
    th_tag VN 160 -80
    th_tag VO 240 0
    th_tag VO 240 -80
    dict set ::DOC sim [list {.tran 1u 1u} {.meas tran vo find v(VO) at=0}]
} -body {
    th_close [th_meas [th_ngspice] vo] -5.0 0.01
} -result 1

tcltest::test ngspice-rc-carga {carga RC: V(out) em t=RC vale 63% de 5 V} -constraints ngspice -setup {
    ::vs::reset
    th_place V 0 0 5
    th_place GND 0 40
    th_place R 100 -40 1k
    th_place C 100 40 1u
    th_place GND 60 40
    th_tag IN 0 -40
    th_tag IN 60 -40
    th_tag OUT 140 -40
    th_tag OUT 140 40
    dict set ::DOC sim [list {.tran 10u 5m uic} {.ic v(OUT)=0} {.meas tran vt find v(OUT) at=1m}]
} -body {
    th_close [th_meas [th_ngspice] vt] 3.16 0.05
} -result 1
