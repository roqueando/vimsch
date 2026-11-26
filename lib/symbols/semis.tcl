# Amplificador operacional e transistores MOS.

::vs::def_symbol OPAMP {
    desc {amplificador operacional (fonte controlada de tensão, ideal)} key o
    prefix U
    spice {E@R @3 0 @1 @2 100000}
    pins {{+ -40 -10} {- -40 10} {OUT 40 0}}
    lines {{-40 -10 -20 -10} {-40 10 -20 10} {40 0 20 0} \
        {-20 -20 -20 20} {-20 20 20 0} {20 0 -20 -20} \
        {-18 -10 -14 -10} {-16 -12 -16 -8} {-18 10 -14 10}}
}

set mos_lines {
    {-40 0 -8 0} {-8 -12 -8 12} {-4 -12 -4 12}
    {-4 -10 12 -10} {12 -10 12 -40} {12 -40 20 -40}
    {-4 10 12 10} {12 10 12 40} {12 40 20 40}
}

# Diodo e transistores bipolares: o valor do símbolo é o nome do modelo (ver :model).
::vs::def_symbol D [list desc {diodo (modelo em :model)} key d prefix D default {value DMOD} spice {@R @1 @2 @V} model D \
    pins {{A 0 -40} {K 0 40}} \
    lines {{0 -40 0 -10} {0 10 0 40} {-10 -10 10 -10} {-10 -10 0 10} {10 -10 0 10} {-10 10 10 10}}]

set bjt_lines {
    {-40 0 -8 0} {-8 -12 -8 12} {-8 -6 20 -40} {-8 6 20 40}
}

::vs::def_symbol NPN [list desc {transistor bipolar NPN (modelo em :model)} key n prefix Q default {value QNPN} spice {@R @2 @1 @3 @V} model NPN \
    pins {{B -40 0} {C 20 -40} {E 20 40}} \
    lines [concat $bjt_lines {{20 40 12 40} {20 40 16 34}}]]

::vs::def_symbol PNP [list desc {transistor bipolar PNP (modelo em :model)} key q prefix Q default {value QPNP} spice {@R @2 @1 @3 @V} model PNP \
    pins {{B -40 0} {C 20 -40} {E 20 40}} \
    lines [concat $bjt_lines {{-8 6 -2 6} {-8 6 -4 12}}]]

::vs::def_symbol NMOS [list desc {MOSFET de canal N, nível 1} key m prefix M default {value NMOS} spice {@R @2 @1 @3 @3 @V} \
    mkind NMOS mparams {vto=0.7 kp=100u} \
    pins {{G -40 0} {D 20 -40} {S 20 40}} \
    lines $mos_lines]

::vs::def_symbol PMOS [list desc {MOSFET de canal P, nível 1} key M prefix M default {value PMOS} spice {@R @2 @1 @3 @3 @V} \
    mkind PMOS mparams {vto=-0.7 kp=50u} \
    pins {{G -40 0} {D 20 -40} {S 20 40}} \
    lines [concat $mos_lines {{-14 -2 -10 -2} {-14 2 -10 2}}]]
