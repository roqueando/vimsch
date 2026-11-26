# Fontes independentes de tensão e corrente.

set src_leads {{0 -40 0 -16} {0 16 0 40}}

::vs::def_symbol V [list desc {fonte de tensão contínua (valor em volts)} key v prefix V default {value 5} spice {@R @1 @2 DC @V} \
    pins {{+ 0 -40} {- 0 40}} \
    lines [concat $src_leads [::vs::circle_lines 0 0 16 12] \
        {{-4 -8 4 -8} {0 -12 0 -4} {-4 8 4 8}}]]

::vs::def_symbol I [list desc {fonte de corrente contínua (valor em amperes)} key i prefix I default {value 1m} spice {@R @1 @2 DC @V} \
    pins {{+ 0 -40} {- 0 40}} \
    lines [concat $src_leads [::vs::circle_lines 0 0 16 12] \
        {{0 12 0 -10} {-4 -6 0 -10} {0 -10 4 -6}}]]
