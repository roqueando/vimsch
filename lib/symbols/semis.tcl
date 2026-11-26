# Amplificador operacional e transistores MOS.

::vs::def_symbol OPAMP {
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

::vs::def_symbol NMOS [list prefix M default {value NMOS} spice {@R @2 @1 @3 @3 @V} \
    mkind NMOS mparams {vto=0.7 kp=100u} \
    pins {{G -40 0} {D 20 -40} {S 20 40}} \
    lines $mos_lines]

::vs::def_symbol PMOS [list prefix M default {value PMOS} spice {@R @2 @1 @3 @3 @V} \
    mkind PMOS mparams {vto=-0.7 kp=50u} \
    pins {{G -40 0} {D 20 -40} {S 20 40}} \
    lines [concat $mos_lines {{-14 -2 -10 -2} {-14 2 -10 2}}]]
