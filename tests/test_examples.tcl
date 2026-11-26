tcltest::testConstraint ngspice [expr {[auto_execok ngspice] ne ""}]

set ::EXDIR [file join [file dirname [file normalize [info script]]] .. examples]
set ::EXTMP /tmp/opencode/examples_test

# Carrega um exemplo e roda a simulação, sem gravar nada dentro de examples/.
proc th_run_example {name} {
    ::vs::reset
    file mkdir $::EXTMP
    ::vs::load_doc [file join $::EXDIR $name.vsch]
    set ::FILE [file join $::EXTMP $name.vsch]
    ::vs::sim_start
    if {$::SIMBUSY} { vwait ::SIMBUSY }
}

tcltest::test examples-validos {os exemplos têm documento válido e netlist sem avisos} -body {
    set out {}
    foreach name {divisor inversor rc} {
        ::vs::reset
        ::vs::load_doc [file join $::EXDIR $name.vsch]
        lappend out [::vs::validate_doc $::DOC] [::vs::netlist_warnings]
    }
    set out
} -result {{} {} {} {} {} {}}

tcltest::test examples-divisor {divisor resistivo: 2,5 V} -constraints ngspice -body {
    th_run_example divisor
    th_close [th_meas_last vout] 2.5 0.001
} -cleanup {
    file delete -force $::EXTMP
} -result 1

tcltest::test examples-inversor {inversor com op-amp: -5 V} -constraints ngspice -body {
    th_run_example inversor
    th_close [th_meas_last vout] -5.0 0.01
} -cleanup {
    file delete -force $::EXTMP
} -result 1

tcltest::test examples-rc {filtro RC: 3,16 V em t = 1 ms, com gráfico atualizado} -constraints ngspice -body {
    th_run_example rc
    set p [lindex [::vs::plot_list] 0]
    list [th_close [th_meas_last vt] 3.16 0.05] [::vs::plot_outdated $p] \
         [file exists [::vs::plot_data_path [dict get $p data]]]
} -cleanup {
    file delete -force $::EXTMP
} -result {1 0 1}

