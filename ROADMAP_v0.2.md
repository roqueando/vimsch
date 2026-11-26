# vimsch v0.2: roadmap

> **Status: concluído na versão 0.2.0.** Veja [CHANGELOG.md](CHANGELOG.md) para o resumo e as limitações conhecidas.

## Objetivo da versão

A v0.2 transforma o MVP em uma ferramenta de trabalho completa para um ciclo de projeto:

1. criar os próprios símbolos sem editar arquivos à mão;
2. simular com ngspice e ver os resultados dentro do próprio esquemático, em gráficos interativos.

Premissa: o ngspice continua sendo o motor de simulação. O vimsch gera o netlist, executa o ngspice e interpreta a saída.

## Estado de partida (v0.1)

- Editor de esquemático com modos estilo vim, mouse para fios, nets nomeadas, rótulos e avisos.
- Biblioteca de símbolos em `lib/symbols/*.tcl` (R, C, L, V, I, GND, VDD, OPAMP, NMOS, PMOS).
- Exportação de netlist SPICE (`:export`) e diretivas com `:sim`.
- Validação do netlist com `ngspice -b` e `.meas`, em 97 testes automatizados.

Limitações que a v0.2 precisa resolver: símbolos só podem ser criados editando arquivos; o resultado da simulação só aparece como número no terminal; não há como ver formas de onda.

## Visão geral das fases

| Fase | Tema | Depende de | Estimativa (1 pessoa) |
|---|---|---|---|
| 0 | Fundação da v0.2 | v0.1 | 1 semana |
| A | Editor de símbolos (item 1) | Fase 0 | 3 a 4 semanas |
| B | Integração com ngspice (base do item 2) | Fase 0 | 2 a 3 semanas |
| C | Gráfico interativo no esquemático (item 2.1) | Fase B | 4 a 5 semanas |
| D | Estabilização e lançamento | A, B, C | 1 a 2 semanas |

A e B são independentes e podem ser feitas em paralelo. C só começa quando B estiver pronta.

---

## Fase 0: fundação

Objetivo: preparar o código para duas telas e para a integração com um programa externo.

- **Telas**: separar o estado da aplicação em "tela de esquemático" e "tela de símbolo", cada uma com seu modo, seleção e histórico de desfazer.
- **Formato de arquivo**: adicionar um campo de versão ao `.vsch` (`version 2`) e um leitor que aceita arquivos da v0.1 sem perda.
- **Versão**: número de versão exibido na janela e em `:version`.
- **Testes**: manter a suíte de 97 testes verde e acrescentar testes de migração de arquivo.

Critério de saída: as duas telas abrem a partir da mesma janela, e um arquivo v0.1 abre e salva em v2 sem alterações de conteúdo.

---

## Fase A: editor de símbolos (item 1)

Objetivo: uma tela parecida com a do esquemático, para desenhar e configurar símbolos.

Entrada: `:symbol` abre a tela de símbolo. `:schem` volta. Também é possível abrir um símbolo existente pelo nome.

### A1. Desenho

- Grid, zoom e pan iguais aos do esquemático (reuso do código de render).
- Ferramentas de desenho: linha, retângulo, círculo e arco. Seleção, mover e apagar.
- Origem do símbolo marcada no canvas.

### A2. Pinos

- Colocar um pino em um ponto do grid, com nome e número. Por padrão, o número do pino segue a ordem em que foi criado.
- Direção visual do pino (lado de onde sai o fio), que serve para o roteamento.
- Pinos com nome repetido geram aviso.

### A3. Propriedades

- Nome do tipo (`OPAMP`), prefixo de referência (`U`), valor padrão, flag de alimentação.
- Modelo SPICE: linha de elemento com `@R`, `@V` e `@1..@n` (mesmo formato da biblioteca atual) e, para transistores, o cartão `.model`.
- Validação: o prefixo SPICE do elemento precisa começar com a letra correta, e os pinos citados no template precisam existir.

### A4. Salvar e usar

- Salvar em `lib/symbols/NOME.tcl` no mesmo formato dos símbolos atuais. Símbolos de usuário ficam em uma pasta própria, para não serem sobrescritos ao atualizar o programa.
- Recarregar a biblioteca sem reiniciar. Símbolos já colocados no esquemático são atualizados.
- Pré-visualização: o símbolo aparece no esquemático com a mesma geometria, rotação e pinos.

Critério de saída: criar um op-amp novo com pinos `IN+`, `IN-`, `OUT`, colocá-lo num esquemático, exportar o netlist e simular no ngspice, com o resultado igual ao do símbolo nativo.

Riscos: símbolos com geometria complexa podem ficar difíceis de editar só com o mouse. A entrada por coordenada (`:pin x y`) deve existir como alternativa.

---

## Fase B: integração com ngspice (base do item 2)

Objetivo: o vimsch roda o ngspice, interpreta o resultado e mostra erros de forma útil.

### B1. Execução

- Comando `:run` gera o netlist, executa `ngspice -b` com saída de log e um arquivo `.raw` (`write` no bloco de controle).
- Execução em segundo plano, para a interface não travar. Cancelamento com `Esc`.
- Tempo limite configurável.

### B2. Leitor de resultados

- Ler o `.raw`: cabeçalho texto (variáveis, número de pontos, tipo de análise) e dados em binário (`double` ou `float`) ou ASCII.
- Suporte a análise `.op`, `.tran` e `.ac` (dados complexos). `.dc` pode ficar para depois.
- Medidas de `.meas` capturadas da saída do log e expostas como lista de pares nome/valor.

### B3. Erros e avisos do ngspice

- Mensagens do log classificadas em erro, aviso e informação.
- Erros que citam um elemento ou nó são ligados ao componente ou à net no esquemático (ex.: "singular matrix" aponta para nós flutuantes).

Critério de saída: `:run` em um divisor resistivo termina em menos de 1 segundo, com tensões lidas do `.raw`, e um netlist com nó flutuante mostra o aviso ligado ao nó.

Riscos: diferenças entre versões do ngspice no formato da saída. A suíte deve testar o leitor com arquivos `.raw` reais gerados pela versão instalada, e guardar exemplos no repositório.

---

## Fase C: gráfico interativo no esquemático (item 2.1)

Objetivo: colocar um gráfico dentro do esquemático, com as formas de onda vindas do ngspice, como o xschem faz com os gráficos de simulação.

Os detalhes do xschem devem ser confirmados antes de implementar (como o gráfico guarda o caminho do arquivo e se os dados ficam salvos no esquemático). Esta fase assume o comportamento descrito abaixo e deve ser revisada com ele.

### C1. Elemento gráfico

- Um tipo novo de elemento no esquemático: retângulo com título, eixos, lista de traços e referência à simulação.
- Criado com `:plot` no cursor, com tamanho ajustável pelo mouse.
- Armazena: sinais a mostrar (ex.: `v(OUT)`), eixos (linear ou log), faixa e nome do arquivo `.raw` de origem.

### C2. Desenho

- Eixos com marcas automáticas, grade opcional e legenda com cor por traço.
- Traços com decimação para não desenhar milhares de pontos a cada movimento de mouse (o canvas Tk fica lento acima de alguns milhares de segmentos).
- Modo de exibição para `.ac`: magnitude em dB e fase.

### C3. Interação

- Zoom com a roda do mouse, zoom por retângulo e pan com `Ctrl+hjkl`, seguindo a convenção do editor.
- Cursores A e B para ler valores e a diferença entre eles.
- Adicionar um sinal com `:trace v(OUT)`, com autocompletar a partir das variáveis do `.raw`.

### C4. Importar o gráfico gerado

- Ao rodar `:run`, os gráficos do esquemático são atualizados com os dados novos.
- Os dados ficam salvos junto do esquemático, para o gráfico abrir sem precisar rodar a simulação de novo. Ao mesmo tempo, o gráfico guarda o nome da simulação para atualizar quando ela mudar.
- Gráficos antigos são marcados como desatualizados quando o esquemático muda depois da última simulação.

### C5. Saída

- Exportar o gráfico como PNG ou SVG.
- Exportar os dados em CSV.

Critério de saída: um filtro RC com `:sim .tran`, um gráfico colocado no esquemático e `:trace v(OUT)`. A curva exibida coincide com a exponencial teórica (diferença menor que 1 % no pico e no tempo de 63 %), e os cursores A/B leem o valor de t = RC com precisão de um passo de tempo.

Riscos: desempenho com simulações longas (muitos pontos), e tamanho do arquivo `.vsch` se os dados forem salvos dentro dele. Mitigação: decimação na exibição e armazenamento compacto dos dados (binário em arquivo separado, referenciado pelo `.vsch`).

---

## Fase D: estabilização e lançamento

- Documentação de uso: tutorial de criar um símbolo e de fazer uma simulação com gráfico.
- Três circuitos de exemplo com resultados conhecidos (divisor, inversor, RC), usados como teste de regressão.
- Revisão de desempenho com um esquemático de 500 componentes e uma simulação de 100 mil pontos.
- Changelog e tag `v0.2.0`.

Critério de saída: os três exemplos passam na suíte completa e o tutorial é seguido do início ao fim por alguém que não escreveu o código.

---

## Decisões em aberto

1. **Dados do gráfico**: salvar os dados dentro do `.vsch` ou em arquivo separado? Recomendação: arquivo separado, referenciado pelo `.vsch`.
2. **Compatibilidade com xschem**: a v0.2 precisa abrir o `.sch` do xschem, ou o formato próprio basta? Isso muda o escopo da Fase C4 e o trabalho de importação que ficou fora da v0.1.
3. **Símbolos de usuário**: pasta própria (`~/.vimsch/symbols`) ou dentro do projeto? Recomendação: pasta do usuário, com a biblioteca padrão no programa.
4. **Ferramenta externa**: o ngspice precisa estar no PATH, ou o vimsch pede o caminho na primeira execução?

## Fora da v0.2

- Importação completa do `.sch` do xschem.
- Hierarquia (símbolo de subcircuito).
- Simulações além de `.op`, `.tran` e `.ac` (`.dc`, `.noise`, `.tf`).
- Layout de PCB.
