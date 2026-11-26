# vimsch v0.3a: roadmap

> **Status: concluída.** Fases H (help), S (modelos SPICE, com gráfico do teste) e o pan com o botão do meio estão prontas. Vídeo tutorial em `docs/tutorial_divisor.mp4`.

## Objetivo

1. Um help que o usuário consiga pesquisar, que explique cada comando enquanto ele é usado, e
   que não fique desatualizado.
2. Criar modelos `.model` (diodo, BJT, MOSFET) preenchendo um formulário, sem escrever SPICE na mão.

Fora do escopo desta versão: importar `.subckt`/`.lib` de fabricante, macromodelo de op-amp a
partir de especificações, parser de `.sch` do xschem, exportação PNG/SVG.

## Decisões tomadas

- **Painel de help dentro do canvas**, não `toplevel`. Mesma janela, sem disputa de foco, arrasta
  com o mouse como os outros elementos.
- **SPICE 0.3a: só formulário de `.model`.** `.subckt` e macromodelo vão para 0.3b.
- **Comandos e teclas viram tabelas com descrição.** O help é gerado a partir delas, não escrito à mão.

## Fase H: help (itens 1, 1.1 e 1.2)

### H1. Tabelas de comandos e teclas — **concluída**
- `::CMDS` (em `lib/editor.tcl`): para cada comando, nome, aliases, uso e descrição (uma frase). Cada nome tem um proc `ex_NOME`. Testes em `tests/test_commands.tcl`.
- A tabela de teclas (`::KEYS`) foi feita na H3.
- `::vs::KEYS`: por modo (normal, visual, zoom, fio, mover, comando, busca), tecla, descrição.
- `run_cmd` passa a despachar por `CMDS`, no lugar do `switch` atual. Comportamento igual.
- Teste: todo comando de `CMDS` tem descrição não vazia; todo nome do `switch` antigo está em `CMDS`.

### H2. Painel flutuante — **concluída**
- Desenhado em `render.tcl` sobre o canvas. Estado em variável de interface (`HELPOPEN`, `HX`, `HY`,
  `HW`, `HH`, `HFILTER`, `HSCROLL`, `HFOCUS`), fora de `SCREEN_VARS`.
- `?` abre e fecha. `:help` abre; `:help TEXTO` abre filtrado.
- Mouse: arrastar o cabeçalho move o painel. Roda sobre o painel rola o texto.
- Não rouba teclas: com o painel aberto, o editor continua recebendo as teclas normalmente.

### H3. Descrição ao vivo (1.1) — **concluída**
- `::KEYS` (em `lib/editor.tcl`) descreve as teclas por modo. A tabela é mantida à mão: nada garante
  que uma tecla nova em `normal_key` entre nela. Os testes só checam o formato da tabela.
- Seção "agora" no topo do painel: descrição da última tecla ou comando executado.
- Enquanto `:` está digitado, a seção mostra os comandos que casam com o texto digitado.
- Teste (tclsh): a função que calcula a seção "agora" a partir de `CMDS` e `KEYS` retorna a
  descrição esperada para `:add`, `r` e `:run`.

### H4. Pesquisa (1.2) — **concluída**
- `Tab` passa o foco ao painel (tecla livre hoje). No foco do painel: `j`/`k` rolam, `/` pesquisa,
  `Esc` volta ao editor.
- Pesquisa casa com nome, aliases e descrição, sem diferenciar maiúsculas.
- Teste: filtro por "fio" retorna `i` e `:label`.

### Critérios de aceite da fase H
- Abrir `?`, arrastar o painel, digitar `:add r` e ver a descrição de `:add` atualizada.
- `:help grid` lista `:grid`. `:help` sem argumento lista todos os comandos.
- Suíte com `Failed 0`. Captura de tela do painel conferida manualmente (AGENTS.md, seção de mudança visual).
- CHANGELOG com a mudança de `?` (antes mostrava uma dica na linha de status).

## Fase S: formulário de `.model` (item 2, escopo 0.3a) — **concluída**

### S1. Catálogo de parâmetros — **concluída**
- `lib/devmodels.tcl`: `::MTYPES` com D, NPN, PNP, NMOS e PMOS (nível 1). Padrões conferidos no manual do ngspice 47 (PDF em `/usr/share/doc/ngspice`).
- Tabela por tipo: `D` (diodo), `NPN`/`PNP`, `NMOS`/`PMOS` (nível 1 e 3). Cada parâmetro com
  nome SPICE, valor padrão do ngspice, unidade, e uma frase explicando o que é.
- Os valores padrão vêm do manual do ngspice, não de memória. Conferir antes de escrever o teste.

### S2. Formulário — **concluída**
- Tela `model` com `:model NOME TIPO`, `:set`, `:unset`, `j`/`k`, `Enter`, `x`. Valores validados com sufixos SPICE.
- Tela própria (como a de símbolo), acessada por `:model NOME`. Lista os parâmetros, edita um por
  vez, só grava os que foram alterados.
- Gera `.model NOME TIPO(par=valor ...)`.
- Parâmetros inválidos (número mal formado, unidade desconhecida) são recusados na edição, com mensagem.

### S3. Biblioteca e documento — **concluída, com desvio**
- Biblioteca: `~/.vimsch/models/NOME.lib` com um cartão `.model` válido. Feita.
- **Desvio:** a lista `models` do documento guarda os parâmetros (tipo e valores), não o nome e o arquivo. Assim o `.vsch` não depende da biblioteca. O netlist escreve o cartão diretamente, então não há `.include`.
- Formato 3, com migração e teste. Modelos sem uso no netlist não entram. Modelo não definido gera aviso.
- Modelos salvos em `~/.vimsch/models/*.lib`, um arquivo por modelo, como os símbolos.
- Documento ganha a lista `models` (nome, arquivo). **Formato 3**, com `migrate_doc` e teste de migração.
- A netlist inclui os `.include` dos modelos usados pelo esquemático. Modelos não usados não entram.
- Símbolo criado ou ajustado com um modelo referencia o nome do modelo na linha `spice`.

### S4. Verificação — **concluída, com desvio**
- `:model test` roda o ngspice e mostra a medida-chave na barra de status (Vf a 1 mA para diodo; corrente no último ponto para MOS e BJT). Os pontos vão para `~/.vimsch/sim/NOME_test.csv`.
- Gráfico: a curva aparece numa caixa própria sobre o modal (`draw_model_test`), com os dados guardados em `::MTEST`. Não usa o pipeline de gráficos do esquemático, que roda sobre o documento do circuito. Escala log para diodo.
- Testes: diodo com `IS=1e-14`, `N=1` bate com `N·Vt·ln(I/IS)`, e o MOS em saturação bate com `KP/2·W/L·(Vgs−VTO)²`. Os dois rodam com o ngspice instalado.
- Comando `:model test` cria um circuito de teste em `~/.vimsch/sim` (curva I-V do diodo, ou
  `.dc` do transistor) e mostra o gráfico. Serve para conferir se o modelo está coerente.
- Teste: um diodo com `IS=1e-14`, `N=1` tem tensão direta conhecida a 1 mA (cálculo do próprio
  modelo, tolerância `th_close`).

### Critérios de aceite da fase S
- Criar um diodo 1N4148 só com os parâmetros que você digita, usar no esquemático, rodar `:run` e
  ver o resultado.
- Arquivo de versão 2 abre e vira versão 3 sem perder dados (teste de migração).
- Suíte com `Failed 0`. Simulações de teste pulam sem ngspice.

## Ordem

1. H1 (tabelas) primeiro: as fases H2 a H4 e S2 dependem delas.
2. H2 e H3.
3. H4.
4. S1 e S2.
5. S3 (formato 3) e S4.

## Riscos

- **Teclas livres**: `Tab` e os demais atalhos novos precisam ser checados contra o `normal_key` antes
  de usar. Não usar letras já ocupadas.
- **Painel sobre o desenho**: o painel cobre parte do esquemático. Ele deve começar fechado e não
  bloquear clique em componentes quando estiver fechado.
- **Parâmetros do ngspice**: a lista de parâmetros é grande. Começar só com os principais e marcar
  os demais como "avançado", sem prometer cobertura total.
- **Formato 3**: é a segunda mudança de formato depois da v2. Migração e teste precisam estar prontos
  antes de qualquer arquivo de usuário ser gravado em formato 3.

## Decisões de comando (respondidas)

- A tela de modelo é aberta com `:model NOME`.
- O circuito de teste de S4 é gerado só quando pedido (`:model test`), não é gravado com o `.lib`.
