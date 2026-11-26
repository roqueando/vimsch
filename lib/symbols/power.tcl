# Símbolos de alimentação: criam nets globais pelo nome.

::vs::def_symbol GND {
    desc {terra: nó de referência 0 V} key g
    power 1
    pins {{1 0 0}}
    lines {{0 0 0 6} {-8 6 8 6} {-5 10 5 10} {-2 14 2 14}}
}

::vs::def_symbol VDD {
    desc {alimentação positiva (net global)} key p
    power 1
    pins {{1 0 0}}
    lines {{0 0 0 -8} {-8 -8 8 -8}}
}
