# Tutorial do vimsch

Este tutorial monta um divisor resistivo, simula, cria um filtro RC com gráfico e
mostra como criar um símbolo novo. Assume que você já instalou o Tcl/Tk e o ngspice
(veja o [README](../README.md)).

## 1. Conhecer a tela

```sh
wish vimsch.tcl
```

- O cursor é um quadrado colorido. A cor indica o modo: verde (normal), laranja (fio),
  rosa (mover), roxo (comando), azul (busca), amarelo (visual).
- A linha de baixo mostra o modo, a posição, a net sob o cursor e a última mensagem.
- `?` abre a ajuda flutuante com a lista de comandos. Arraste o cabeçalho para mover, e use
  a roda do mouse para rolar. `:help TEXTO` filtra a lista por nome ou descrição.
  `Tab` foca o painel: `j`/`k` rolam, `/` pesquisa dentro dele, e `Esc` volta ao editor.

## 2. Movimentar e colocar componentes

| Tecla | Ação |
|---|---|
| `h` `j` `k` `l` | move o cursor um passo de grade (`H J K L` andam cinco passos) |
| `r` / `c` | coloca resistor / capacitor no cursor |
| `:add TIPO` | coloca qualquer símbolo da biblioteca, como `:add opamp` |
| `w` / `b` | pula para o próximo / anterior símbolo |
| `m` | move o símbolo sob o cursor (`hjkl` move, `Enter` confirma, `Esc` cancela) |
| `R` / `F` | gira / espelha o símbolo |
| `x` | apaga o símbolo ou a seleção |
| `u` / `Ctrl-r` | desfaz / refaz |

Os componentes têm referência automática (`R1`, `C1`...) e valor padrão (`1k`, `1u`...).
Para trocar o valor, posicione o cursor sobre o componente e digite `:val 4k7`.

Para colocar componentes, use a biblioteca lateral: `B` (ou `:lib`) abre a lista com o atalho e a
descrição de cada símbolo. Clique numa linha para escolher, e clique no esquemático para colocar (o
contorno segue o cursor; clique direito ou Esc cancela). Pelo teclado, `s` seguido do atalho coloca
direto no cursor: `s r` (resistor), `s c` (capacitor), `s v` (fonte de tensão), `s g` (terra),
`s p` (VDD), `s o` (op-amp), `s m` / `s M` (NMOS / PMOS).

Para descobrir os símbolos disponíveis e os nomes usados em `:add`, abra a ajuda com `?` e
digite `/` seguido de parte do nome ou da descrição (por exemplo `/resistor` ou `/opamp`). Os
símbolos aparecem em verde, com o comando `:add NOME` pronto para usar.

## 3. Fazer o divisor resistivo

Monte um divisor com 5 V, dois resistores de 10k e o terra:

1. `:add v` e depois `:val 5`. Isso coloca a fonte no cursor.
2. Mova o cursor e coloque `r` para o primeiro resistor, depois `:val 10k`.
3. Coloque o segundo resistor com `:add r`, gire com `R` e use `:val 10k`.
4. Coloque dois terras com `:gnd`, um em cada ponta de referência.
5. Ligue os pinos com fios: posicione o cursor sobre um pino e digite `i`
   (ou clique no pino com o mouse). Use `hjkl` e `Enter` para dobrar o fio, e `Enter`
   num outro pino para concluir. Com o mouse, clique em cada ponto de dobra.

Quando dois fios se encontram no meio de um terceiro, o vimsch divide o fio e
cria a junção sozinho. Você também pode usar rótulos: `:label OUT` com o cursor sobre
um fio dá o nome `OUT` à net. Nets com o mesmo nome são a mesma net.

Confira a montagem:

- `:warn` lista avisos (pino não conectado, curto entre nets com nomes diferentes).
- `*` procura a net sob o cursor e `n` / `N` andam pelos pontos dela.
- `/S1.1` leva o cursor ao pino `S1.1`.

## 4. Simular

Defina a análise e a medida:

```
:sim .tran 1u 1u
:sim .meas tran vout find v(OUT) at=0
:run
```

Depois da simulação, a linha de status mostra as medidas e a contagem de erros, por exemplo
`simulação: 1 medida(s) vout=2.5, 0 erro(s)`. Erros do ngspice aparecem como um X vermelho
no esquemático, na posição do nó ou componente citado.

Para exportar o netlist sem simular, use `:export divisor.cir`.

## 5. Gráfico de uma simulação RC

Abra o exemplo pronto:

```sh
wish vimsch.tcl examples/rc.vsch
```

O arquivo já traz a fonte, o resistor e o capacitor, as diretivas de simulação e um gráfico
(retângulo com o título `plot 1`). Para ver a curva:

1. `:trace v(OUT)` escolhe o sinal. Use `:trace v(OUT) v(IN)` para mais de um.
2. `:run` simula e atualiza o gráfico. O título ganha `(desatualizado)` se o circuito mudar depois.
3. Clique com o botão esquerdo dentro do gráfico para colocar o cursor A, e com o botão direito
   para o cursor B. A leitura na parte de baixo mostra os valores e a diferença entre os cursores.
4. Roda do mouse sobre o gráfico faz zoom no eixo X. `:xlim 0 2m` fixa a janela, `:xfit` volta
   à faixa completa.
5. `:mode db` mostra a magnitude em dB (para análises `.ac`), e `:mode lin` volta ao normal.
6. `:csv curva.csv` exporta o gráfico para uma planilha.

Os dados da simulação ficam em `rc.vdata/run.raw`, ao lado do `.vsch`. Esse caminho é
relativo, então a pasta do projeto pode ser movida.

Para criar um gráfico novo: posicione o cursor onde quer o gráfico e digite `:plot`.
Para remover, posicione o cursor sobre ele e digite `:unplot`.

## 6. Criar um símbolo

Símbolos são desenhados na tela de símbolo, com as mesmas teclas do esquemático.

```
:symbol NOVO
:meta name MEUOP
:meta prefix U
:meta spice E@R @3 0 @1 @2 100000
:tool pin           (depois clique no mouse nos pontos de conexão)
:tool line          (arraste para desenhar linhas)
:tool rect          (arraste para desenhar um retângulo)
:check
:save
:schem
```

Explicando os campos:

- `name` é o nome do símbolo, usado por `:add`.
- `prefix` é a letra da referência (`U` gera `U1`, `U2`...).
- `spice` é a linha do elemento no netlist. `@R` é a referência, `@V` o valor,
  e `@1`, `@2`... são os nós dos pinos na ordem em que foram colocados.
  O exemplo acima é um op-amp como fonte controlada de tensão: saída no pino 3,
  entradas nos pinos 1 e 2.
- `:check` confere o símbolo antes de salvar: nome, pinos repetidos, referência
  a pino que não existe e letra de elemento SPICE válida.
- `:save` grava em `~/.vimsch/symbols/MEUOP.tcl`. Depois do `:schem`, `:add meuop`
  coloca o símbolo no esquemático.

Para editar um símbolo existente, use `:symbol NOME`. Os símbolos da biblioteca padrão
podem ser abertos assim, mas `:save` cria uma cópia no seu diretório, que passa a ter
prioridade sobre a versão embutida.

## 6b. Criar um modelo SPICE

Modelos de componentes (diodo, transistor, MOSFET) são feitos num formulário, sem escrever `.model`.

1. No esquemático, digite `:model 1N4148 D`. Abre um modal centralizado com os parâmetros do diodo.
   O modal não se move, e o esquemático fica escurecido atrás dele.
2. Preencha só o que tem na folha de dados. `j`/`k` escolhem o parâmetro, `Enter` prepara
   `:set NOME ` na linha de comando, e você digita o valor. Ou use direto: `:set IS 2.52e-9`.
   Valores aceitam sufixos SPICE: `1.5k`, `10u`, `4.7n`, `1meg`.
3. `:unset IS` (ou `x` sobre a linha) volta o parâmetro ao padrão.
4. `:model test` roda o ngspice num circuito de teste, mostra a tensão direta a 1 mA e desenha a
   curva I-V numa caixa (escala log para o diodo). `Esc` ou `q` fecha a caixa.
5. `:w` grava o modelo na biblioteca (`~/.vimsch/models/1N4148.lib`), que pode ser reaberta em outro
   projeto com `:model 1N4148`. `Esc` ou `:schem` fecham o modal e guardam o modelo no esquemático.
6. No esquemático, `:add d` coloca um diodo. Digite `:val 1N4148` para usar o modelo. Se o nome não
   existir, `:export` avisa: "modelo 1N4148 não definido".

Tipos disponíveis: `D` (diodo), `NPN` e `PNP` (transistores bipolares), `NMOS` e `PMOS`
(MOSFET nível 1). Os padrões são os do manual do ngspice 47.

## 6c. Gerador de sinal

1. No esquemático, digite `:gen ENTRADA`. Abre um modal centralizado com a forma de onda.
2. `t` (ou Enter na linha `forma`) troca entre senoide, pulso e triângulo. Os parâmetros que as
   duas formas têm em comum são mantidos.
3. Use `j`/`k` para escolher uma linha e Enter para editar o valor. Também dá para digitar
   `:set AMPLITUDE VALOR` (por exemplo `:set VA 2`). A linha `cartão` mostra o que vai para o SPICE,
   e a prévia desenha 2 períodos.
4. `Esc` guarda o gerador. Depois coloque o símbolo `G` com `s G` e mude o valor para o nome do
   gerador com `:val ENTRADA`. Sem `:sim`, o netlist só tem a fonte.

## 7. Atalhos do mouse

- Clique num pino: começa um fio. Clique em outros pontos para dobrar, e num pino para concluir.
- Arraste um símbolo: move. Arraste em área vazia: seleciona o que estiver dentro do retângulo.
- Clique no gráfico: cursor A. Botão direito no gráfico: cursor B. Roda: zoom.
- Botão do meio arrastado: pan (desloca a vista).

## 8. Salvar e sair

- `:w` salva o esquemático. `:w outro.vsch` salva com outro nome.
- `:e arquivo.vsch` abre outro arquivo.
- `:q` sai sem perguntar, então salve antes. `:wq` salva e sai. `:q!` sai sem salvar.
- `:version` mostra a versão e o formato do arquivo.
