# Changelog

## Não lançado (0.3a)

### Adicionado

- Janelas móveis (ajuda, log, diretivas) agora usam a área real da janela: podem ir até a borda
  em tela cheia, e são puxadas para dentro quando a janela diminui.
- `:sim` sem texto abre um formulário de diretivas (modal): escolha o tipo (`op`, `tran`, `ac`, `dc`,
  `meas`), preencha os campos com padrão e unidade, veja a explicação e a linha gerada. `Esc` grava,
  `q` cancela. Em `:sims`, `a` ou `n` abrem o mesmo formulário. `:sim DIRETIVA` continua valendo
  para quem já sabe a sintaxe.
- `:unsim DIRETIVA`: remove a diretiva com exatamente aquele texto.
- `:sims`: janela móvel com as diretivas SPICE. `j`/`k` escolhe, Enter edita (abre `:simset N` pronto),
  `x` apaga, `a` acrescenta e `Esc` fecha. `:simset N DIRETIVA` troca o texto de uma diretiva.
- `:fit`: ajusta o zoom e a posição para mostrar todos os componentes, fios, rótulos e gráficos.
  Use quando se perder na vista; funciona mesmo com conteúdo longe da origem.
- **Gerador de sinal** (`:gen NOME`): modal centralizado com a forma de onda em formulário.
  Formas: senoide (`SIN`), pulso (`PULSE`) e triângulo (`TRI`), com a prévia de 2 períodos e o
  cartão SPICE na tela. `t` troca a forma; Enter ou `:set PARÂMETRO VALOR` edita um valor; `Esc`
  guarda. O símbolo `G` (`s G` ou `:add G`) usa o gerador pelo nome no campo de valor, e o netlist
  grava a fonte com a forma, por exemplo `V1 n1 n2 SIN(0 1 2k 0 0)`. Gerador ausente vira `DC 0`
  e aparece nos avisos. Formato do arquivo: 4 (ganha `gens`; arquivos antigos são migrados).
- **Gráfico movível e redimensionável**: arrastar o cabeçalho (título e legenda) move o gráfico;
  arrastar o canto inferior direito muda o tamanho. Os valores dos eixos e o readout do cursor
  ficam fora da área do traço, e as margens são fixas em pixels, então não se sobrepõem com o zoom.
- **Painel de ajuda flutuante**: `?` abre e fecha. Fica sobre o esquemático, arrasta pelo cabeçalho
  e rola com a roda do mouse. Lista os comandos com uso e descrição.
- `:help [TEXTO]`: abre a ajuda, filtrando por nome ou descrição quando TEXTO é informado.
- Foco no painel de ajuda: `Tab` foca o painel; com ele focado, `j`/`k` rolam, `J`/`K` rolam
  mais rápido, `/` pesquisa dentro do painel, e `Esc` ou `Tab` devolve o foco ao editor.
- Biblioteca lateral de símbolos (`B` ou `:lib` alterna): lista os símbolos com atalho e descrição.
  Clicar numa linha escolhe o símbolo; o contorno segue o cursor e um clique no esquemático coloca
  (clique direito ou Esc cancela). Pelo teclado, `s` + atalho coloca no cursor: `s r` resistor,
  `s c` capacitor, `s v` fonte de tensão, `s p` VDD, `s m` NMOS, `s M` PMOS, e assim por diante.
  Símbolos sem atalho (do usuário) são escolhidos digitando o início do nome e Enter.
- O help lista os símbolos da biblioteca junto com os comandos: nome (o mesmo de `:add`),
  descrição, valor padrão e pinos. A pesquisa `:help TEXTO` também casa com esses símbolos.
- Pan com o botão do meio do mouse: arrastar desloca a vista pelo mesmo valor do ponteiro
  (não funciona com o modal de modelo aberto).
- Seção "agora" no topo da ajuda: mostra a descrição da última tecla ou comando, e, na linha de
  comando, os comandos que casam com o que foi digitado.

- **Modelos SPICE** (modal centralizado, `:model NOME TIPO`): formulário com os parâmetros de
  diodo (`D`), transistores bipolares (`NPN`, `PNP`) e MOSFET nível 1 (`NMOS`, `PMOS`), com valor
  padrão, unidade e descrição. `:set PARÂMETRO VALOR` e `:unset` alteram os valores; `Enter`
  prepara o `:set` do parâmetro selecionado.
- `:w` no modal grava o modelo em `~/.vimsch/models/NOME.lib` (cartão `.model` válido, que
  pode ser usado em outros projetos). `:model NOME` reabre o modelo da biblioteca.
- `:schem` guarda o modelo no esquemático. O netlist inclui o cartão de cada modelo usado.
- `:model test` roda o ngspice em um circuito de teste (diodo: Vf a 1 mA; MOS e BJT: corrente no
  último ponto), mostra a curva numa caixa sobre o modal (diodo em escala log; `Esc` ou `q` fecha)
  e grava os pontos em `~/.vimsch/sim/NOME_test.csv`.
- Símbolos de diodo (`D`) e transistores bipolares (`NPN`, `PNP`), com o modelo como valor.
  Modelo não definido gera aviso na exportação.

- `:spice`: formulário SPICE do símbolo (prefixo, valor padrão, template, modelo fixo), com a prévia
  da linha SPICE e a contagem de problemas. Enter edita, `x` limpa.
- `:symbol ARQUIVO.tcl` abre um símbolo salvo direto; `:schem ARQUIVO.vsch` abre um esquemático.

### Alterado

- Formato de arquivo versão 3: o documento tem a lista `models`. Arquivos v2 são migrados ao abrir.
- `?` abre o painel de ajuda em vez de mostrar uma linha de atalhos na barra de status.
- Os comandos `:` são descritos numa tabela (`::CMDS`), e cada um tem um proc `ex_NOME`.

- `:symbol` sem argumento abre uma tela de símbolo vazia (antes reabria o último símbolo). `:schem` sem
  argumento volta ao esquemático como estava.
- A grade começa desligada e `:grid` a liga e desliga. Ela cobre a janela inteira, inclusive maximizada.

### Corrigido

- Zoom do gráfico com a roda: cada giro muda a faixa em 10% (antes 20%), o centro do zoom segue o
  ponteiro exato (antes arredondado para o grid) e há limite: zoom máximo de 1/200 da faixa dos dados.
  Afastar com a roda vai até 4 vezes a faixa dos dados; `:xfit` volta à faixa completa.
- Gráfico com sinal inexistente no `.raw` (por exemplo `v(out)` quando o nó é `f_out`) não derruba
  mais o desenho nem a simulação. O readout mostra `-` para esse sinal, e `:trace` avisa o nome
  errado e lista as variáveis disponíveis.
- `:val` depois de colocar um símbolo (por exemplo `s G` seguido de `:val SQR`) passa a afetar o
  símbolo sob o cursor, e não a uma seleção antiga que ainda estava ativa.
- Fontes com referência repetida (por exemplo `V1` duas vezes) não acontecem mais: a próxima
  referência considera todos os símbolos com o mesmo prefixo, e `:warn` avisa se houver repetição.

## 0.2.0

Primeira versão com simulação e gráficos integrados.

### Adicionado

- **Editor de símbolos** (tela de símbolo, `:symbol NOME` / `:schem`).
  Ferramentas de linha, retângulo, círculo e pino; `:meta` para nome, prefixo, valor padrão,
  alimentação, template SPICE e modelo de transistor; `:check` para validar; `:save` para gravar
  em `~/.vimsch/symbols`.
- **Biblioteca de símbolos** ampliada: indutor (L), fontes de tensão (V) e corrente (I),
  op-amp (OPAMP), transistores NMOS e PMOS.
- **Execução do ngspice** em segundo plano: `:run`, cancelamento com `Esc` e tempo limite.
  Medidas `.meas` aparecem na linha de status.
- **Leitor de `.raw`** (ASCII e binário, análises reais e complexas).
- **Log do ngspice ligado ao esquemático**: erros e avisos aparecem como marcadores na posição
  do nó ou componente citado.
- **Gráficos no esquemático**: `:plot`, `:unplot`, `:trace`, `:mode lin|db|phase`, `:xlim`,
  `:xfit`, `:csv`. Zoom com a roda do mouse, cursores A (clique) e B (botão direito), leitura
  dos cursores e decimação por faixas que preserva picos.
- **Dados de simulação ao lado do esquemático** (`<esquema>.vdata/run.raw`), com caminho relativo.
  Gráficos mostram `(desatualizado)` quando o circuito muda depois da última simulação.
- **Exemplos** em `examples/`: divisor resistivo, inversor com op-amp e filtro RC com gráfico.
  Cada um tem teste de regressão com resultado conhecido.
- **Formato de arquivo versão 2**, com migração automática de arquivos sem versão e validação
  na carga. Arquivo malformado é recusado sem alterar o documento aberto.
- Comandos `:version`, `:grid`, `:export`, `:sim`, `:simclear`, `:warn`.
- Documentação: `README.md`, `docs/TUTORIAL.md`, este changelog.
- Benchmark em `tests/bench.tcl` (não faz parte da suíte).

### Alterado

- Lógica separada da interface: os módulos em `lib/` não dependem de Tk, exceto `render.tcl`.
  A suíte de testes roda com `tclsh tests/all.tcl`.

### Corrigido

- O cálculo de nets é feito só quando o documento muda (o redesenho continua a cada evento).
- Ids de símbolos não se repetem depois de abrir um arquivo.
- Um símbolo colado não substitui outro existente.
- `:export` sem argumento: uma expressão mal formada impedia o comando de rodar. Agora usa o nome do esquemático com extensão `.cir`.
- Simulações com `-r` no ngspice perdiam as medidas `.meas`: o raw agora é gravado por bloco de controle.

### Conhecido

- Não há exportação em PNG ou SVG; só CSV.
- Escala logarítmica nos eixos do gráfico ainda não existe.
- Não há como mover ou redimensionar um gráfico (só criar e remover).
- Não há como remover um sinal de um gráfico.
- Análises `.ac` com gráfico ainda não foram testadas de ponta a ponta (os modos dB e fase já estão prontos).
- Não há importação do formato `.sch` do xschem.

## 0.1.0

Primeiro MVP, sem interface de símbolo nem gráficos.

- Editor de esquemático com modos estilo vim (normal, fio, mover, visual, comando, busca) e
  mouse para ligações.
- Fios com junção automática, nets calculadas, busca por net e por pino.
- Biblioteca de símbolos em `lib/symbols/` (R, C, GND, VDD).
- Exportação de netlist SPICE e validação com `ngspice -b`.
