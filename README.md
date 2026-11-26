# vimsch

Editor de esquemáticos elétricos com navegação no estilo vim e ligações com mouse.
Simula com o [ngspice](https://ngspice.sourceforge.io/) e mostra as formas de onda dentro do próprio esquemático.

Versão atual: **0.2.0** (veja [CHANGELOG.md](CHANGELOG.md)).

## Requisitos

- **Tcl/Tk 8.6 ou superior.** Testado com Tcl/Tk 9.0.4.
  - `tclsh` roda a suíte de testes.
  - `wish` (Tk) abre a interface gráfica.
- **ngspice** (opcional, mas necessário para `:run`). Os testes de simulação são pulados se ele não estiver instalado.

Instalação dos pacotes:

```sh
# Fedora
sudo dnf install tcl tk ngspice

# Debian / Ubuntu
sudo apt install tcl tk ngspice
```

## Rodar

Não há etapa de build: o vimsch é um programa Tcl/Tk.

```sh
wish vimsch.tcl                 # abre um esquemático novo
wish vimsch.tcl examples/rc.vsch   # abre um arquivo existente
```

Tutorial de uso: [docs/TUTORIAL.md](docs/TUTORIAL.md).

## Testes

```sh
tclsh tests/all.tcl
```

A saída termina com uma linha `all.tcl: Total N Passed N Skipped N Failed N`. Antes de abrir um pull request, todos os testes devem passar.

Medição de desempenho (não faz parte da suíte):

```sh
tclsh tests/bench.tcl
```

## Estrutura do projeto

```
vimsch.tcl          entrada: janela Tk, teclado, mouse e roda do mouse
lib/                código sem Tk (exceto render.tcl)
  model.tcl         estado, telas, formato do arquivo e migração
  geom.tcl          grade, símbolos com rotação e espelhamento, roteamento
  nets.tcl          nets, nomes, avisos, junções automáticas e busca
  ops.tcl           mover, girar, apagar, seleção, copiar e colar, zoom
  editor.tcl        modos de edição, teclas, comandos e mouse
  netlist.tcl       exportação do netlist SPICE
  symedit.tcl       editor de símbolos: validação e salvamento
  devmodels.tcl     modelos SPICE: catálogo de parâmetros, cartões, biblioteca e teste
  spice.tcl         execução do ngspice, leitura do .raw e do log
  plot.tcl          gráficos: dados, decimação, cursores e CSV
  render.tcl        desenho no canvas Tk
  symbols/          biblioteca padrão de símbolos (um arquivo por grupo)
tests/              suíte de testes (tcltest) e benchmark
examples/           circuitos de exemplo com resultado conhecido
docs/               tutorial
```

## Onde ficam os arquivos do usuário

| Caminho | Conteúdo |
|---|---|
| `<esquema>.vsch` | o esquemático (formato 2, texto Tcl) |
| `<esquema>.vdata/run.raw` | dados da última simulação dos gráficos |
| `<esquema>.cir` | netlist exportado com `:export` |
| `~/.vimsch/symbols/*.tcl` | símbolos criados pelo usuário (`:save`) |
| `~/.vimsch/models/*.lib` | modelos SPICE gravados na tela de modelo (`:w`) |
| `~/.vimsch/sim/` | arquivos temporários da simulação |

## Contribuir

1. Faça um fork e crie uma branch a partir de `main`.
2. Adicione ou ajuste testes em `tests/test_*.tcl` junto com a mudança. Cada teste começa com `::vs::reset` ou com um dos auxiliares de `tests/helpers.tcl`.
3. Rode `tclsh tests/all.tcl` e confira que todos passam.
4. Abra um pull request descrevendo o que mudou e como foi testado.

Convenções do código:

- Tudo fica no namespace `::vs`. Procs de `lib/` não devem depender de Tk, exceto as de `render.tcl`, para que a lógica seja testável com `tclsh`.
- Estado de tela (documento, seleção, zoom) vai em `SCREEN_VARS` (`model.tcl`), para que a troca entre esquemático e símbolo funcione.
- Comentários explicam o que não é óbvio no código, em português, como o resto do projeto.
- Símbolos novos da biblioteca padrão entram em `lib/symbols/` como `def_symbol` no formato já usado nos arquivos existentes, com um campo `desc` (aparece no help). Um símbolo de usuário criado com `:save` pode ser copiado para lá depois de revisado.

Dúvidas e ideias: abra uma issue no repositório.

## Licença

A definir.
