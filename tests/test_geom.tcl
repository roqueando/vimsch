tcltest::test geom-snap-arredonda {snap ao grid de 10} -body {
    list [::vs::snap 14] [::vs::snap -16]
} -result {10 -20}

tcltest::test geom-px-roundtrip {from_px inverte sx/sy} -body {
    lassign [th_px 20 -20] px py
    ::vs::from_px $px $py
} -result {20 -20}

tcltest::test geom-route-reta {rota em linha reta gera um segmento} -body {
    ::vs::route 0 0 30 0
} -result {0 0 30 0}

tcltest::test geom-route-l {rota em L passa pelo canto horizontal} -body {
    ::vs::route 0 0 30 40
} -result {0 0 30 0 30 40}

tcltest::test geom-segs-of {segs_of separa pontos em segmentos} -body {
    ::vs::segs_of {0 0 30 0 30 40}
} -result {{0 0 30 0} {30 0 30 40}}

tcltest::test geom-seg-points {seg_points gera passos de grid} -body {
    ::vs::seg_points {0 0 30 0}
} -result {0,0 10,0 20,0 30,0}

tcltest::test geom-seg-points-reverso {seg_points funciona no sentido inverso} -body {
    ::vs::seg_points {30 0 0 0}
} -result {30,0 20,0 10,0 0,0}

tcltest::test geom-pins-r {pinos do resistor ficam a 40 unidades do centro} -setup {
    ::vs::reset
} -body {
    ::vs::add_sym R 0 0
    ::vs::pins_of S1
} -result {-40 0 40 0}

tcltest::test geom-sym-at {sym_at acerta o corpo do símbolo} -setup {
    ::vs::reset
    ::vs::add_sym R 100 100
} -body {
    list [::vs::sym_at 110 100] [::vs::sym_at 100 300]
} -result {S1 {}}
