# AGENTS.md

Editor de esquemáticos em Tcl/Tk com modos estilo vim. Simula com ngspice. Versão 0.2.0.
Este é o repositório git (`projects/vimsch`); o diretório pessoal acima dele não é um repositório.

## Comandos

- Rodar: `wish vimsch.tcl [arquivo.vsch]`. Não há build. `wish` precisa de um display X.
- Suíte completa: `tclsh tests/all.tcl`. Sem ngspice, os testes de simulação são pulados (`Skipped`), não falham.
- Um teste ou grupo: `tclsh tests/all.tcl -match 'ops-rotacao*'` (padrão `tcltest`, aplicado ao nome do teste). Confira a linha final: `Passed` deve ser maior que zero.
- Benchmark (fora da suíte): `tclsh tests/bench.tcl`.
- Não há lint, formatador nem CI neste repositório.

## Antes de terminar uma mudança

- Rode `tclsh tests/all.tcl` e confirme `Failed 0`.
- Mudança visual (canvas, teclas, mouse): não há teste automatizado. Faça um script `wish` que faz `source vimsch.tcl`, dispara as ações com `on_key`/`on_press` etc., e captura a janela com `import -window [winfo id .c] arquivo.png` (`winfo id` dentro do script).

## Arquitetura

- `vimsch.tcl`: entrada Tk. Liga teclado, mouse e roda aos handlers `on_*`, que chamam `vs::*` e depois `after_event` (redesenho). Só aqui há `bind`.
- `lib/*.tcl`: namespace `::vs`, sem Tk, exceto `render.tcl`. Teste a lógica com `tclsh`, não com `wish`.
- Ordem de carga é a mesma em `vimsch.tcl`, `tests/all.tcl` e `tests/bench.tcl`: `model geom nets ops editor netlist symedit devmodels spice plot render`. Mantenha `model.tcl` primeiro: ele define `def_symbol` e `circle_lines`, que a biblioteca usa ao ser carregada.
- `lib/symbols/*.tcl`: biblioteca padrão. Cada arquivo chama `::vs::def_symbol NOME {spec}`. Símbolos do usuário (`~/.vimsch/symbols`) são carregados só por `vimsch.tcl`, não pelos testes.
- Estado de cada tela (esquemático ou símbolo) é a lista `SCREEN_VARS` em `model.tcl`. Variável nova de tela precisa entrar ali, ou a troca de tela a perde.
- Documento (`DOC`) é um dicionário Tcl gravado como texto: chaves `syms`, `wires`, `labels`, `sim`, `models`, `plots`, `version`. Mudou o formato? Atualize `new_doc`, `validate_doc` e `migrate_doc` (em `model.tcl`), e acrescente um teste de migração. `FORMAT` é 3.
- Formulário de modelo é um modal (`::MODELOPEN` = 1, dados em `::MODEL`), não uma tela: o esquemático e seu `DOC` ficam intactos. `model_leave` fecha e grava em `DOC models`. Com o modal aberto, `run_cmd` bloqueia os comandos que não são dele (lista em `run_cmd`), e os cliques são ignorados.
- Símbolo com campo `model` (D, NPN, PNP) tem o valor como nome de modelo. `spice_element` não aplica `spice_value` nesse valor, porque `1N4148` viraria `1.4148N`.
- Gerador de sinal (`:gen`) é outro modal (`GENOPEN` = 1, dados em `::GEN`), guardado em `DOC gens` por `gen_leave`. Os handlers de mouse e teclas usam `modal_open` (modelo ou gerador), não `MODELOPEN` direto.
- Gráfico: as margens são em pixels (`PLOT_ML`, `PLOT_MT`...). Converta com `plot_inner`, nunca com margens em unidades. Arrastar o cabeçalho move e o canto redimensiona (`plot_hit`, `plot_drag_step`).
- Nets e avisos são recalculados só quando `DOC` muda (`ensure_nets`, cache por valor). Não crie estado paralelo que dependa de ordem de cálculo.
- A biblioteca lateral (`SIDE`) desloca o esquemático: `sx`, `from_px` e o centro do zoom usam `side_w`. Qualquer conversão entre pixel e coordenada do esquemático deve passar por essas funções, nunca por `OX` direto.
- Gráficos guardam o caminho do `.raw` relativo à pasta do `.vsch` (`plot_data_path`). Não grave caminho absoluto.

## Armadilhas já encontradas (não repita)

- **Testes rodam no momento em que o arquivo é lido.** Um `tcltest::test` executa o corpo ali mesmo, então todo proc usado por um teste precisa estar em `tests/helpers.tcl` ou acima do teste no mesmo arquivo. Helper definido no fim do arquivo quebra.
- **Chaves não fazem substituição.** Em `def_symbol NOME { ... }`, `$var` e `[comando]` dentro de chaves não são avaliados. Use `[list ...]` quando o spec precisar de variável ou `concat`.
- **Símbolo em `lib/symbols` precisa de `spice`** para entrar no netlist. `power 1` vale só para GND/VDD (um pino, sem linha SPICE).
- **`file normalize ~` não expande o til** e cria um diretório literal `~` no cwd. Use `file home`.
- **Template SPICE começa com `@R`, não com a letra do tipo.** `@R` já vale `D1`; escrever `D@R` gera `DD1`.
- **`ngspice -r` desliga `.meas` no modo batch.** O `.raw` é gravado por um bloco `.control` (`run` / `write`) em `spice.tcl`.
- **Callbacks de `trace` recebem argumentos extras** (nome, índice, operação). Um callback que só aceita um argumento quebra o fluxo (ver `on_sim_state`).
- **`switch` do Tcl trata `-` isolado como fall-through.** Em `zoom_key` (`editor.tcl`) isso foi reescrito com `if`.
- **`min`/`max` de `expr` recebem argumentos separados**, não uma string com vírgulas (`expr {min([join $xs ,])}` falha). Use `lsort -integer` e pegue o primeiro ou o último elemento.
- **Coordenadas são sempre múltiplas de `G` (10)** no esquemático. Pontos fora do grid não se encontram em `seg_points` nem em `pin_at`, e um teste sem essa regra falha sem motivo aparente.

## Testes

- Os testes de simulação gravam em `/tmp/opencode/...` (`SIMDIR` e `PLOTTMP`). Não aponte um teste para `~` nem para o cwd. A suíte não deve criar arquivos na raiz; confira com `ls -a` antes e depois.
- Expectativas numéricas com ponto flutuante usam tolerância (`th_close`). Não compare `0.0` com `0` como string.
- Três exemplos em `examples/` são regressão: `test_examples.tcl` carrega cada um e confere o valor da medida. Mudou o comportamento do netlist ou da biblioteca? Esses testes avisam.
- Mensagens de teste e de status estão em português; manter o padrão.

## Repositório

- Os arquivos `esquema.vsch`, `esquema.vdata/`, `esquema.cir` e `curva.csv` na raiz são rascunhos do usuário. Não apague, não mova e não os inclua em commits sem pedido.
- O histórico tem o commit `vimsch 0.2.0`, feito pelo usuário. Não faça commit, tag, amend ou push sem pedido explícito.
- A licença não está definida (README diz "A definir"). Não escolha uma.
- Documentação de usuário está em `README.md`, `docs/TUTORIAL.md` e `CHANGELOG.md`. Atualize o `CHANGELOG.md` em mudanças visíveis ao usuário.
