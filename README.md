# Lojinha em Turbo Pascal 5.5

Um sistema de vendas para MS-DOS, escrito em Turbo Pascal 5.5 com objetos, rodando num PC AT 286
emulado no navegador. Os dados são guardados e recuperados na raça: B+Tree em disco, cache de
páginas, ordenação externa e agregação, tudo feito aqui.

![A página do 286, com a busca de clientes da lojinha rodando](pagina/pagina.png)

É a continuação de um projeto em QBasic:
[retrocomputing-qbasic](https://github.com/EdyKnopfler/retrocomputing-qbasic). As decisões de
projeto e o andamento estão em [DECISOES.md](DECISOES.md).

**Pronto:** cadastros de clientes e produtos, busca por nome, vendas com total do dia, relatórios
(vendas por dia, faturamento por produto e por cliente), manutenção (compactar e reindexar).
Também [roda no Linux](#rodar-no-linux), com o Free Pascal, a partir dos mesmos fontes.

## O que você precisa

- Um navegador atual. A página é testada no Chromium.
- Os seus disquetes, em imagens brutas (`.img`), do **DOS 3.30** e do **Turbo Pascal 5.5**. Eles não
  estão neste repositório: são programas de terceiros.
- Para gerar disquetes com os fontes: `bash` e [mtools](https://www.gnu.org/software/mtools/).

## Preparar a máquina

### 1. Abrir a página do 286

A máquina tem 1 MB de memória, vídeo EGA, dois drives de 1,44 MB e um HD de 20 MB. Embaixo da
tela ficam os painéis para trocar os disquetes e guardar o HD.

Há duas versões da página, e qualquer uma abre com dois cliques, sem servidor:

| Versão | Arquivo | Antes de abrir |
|---|---|---|
| Online | `pagina/index.html` | Nada; baixa o emulador e as ROMs a cada abertura |
| Offline | `pagina/offline/index.html` | Rode uma vez o comando abaixo, com internet (Python 3) |

```bash
python3 pagina/offline/monta.py
```

### 2. Instalar o DOS no HD

Só na primeira vez: o HD nasce vazio. Se você já tem uma imagem dele (exatamente 21.411.840 bytes),
use **Enviar imagem…** no painel do HD e pule para o passo 4.

1. Ponha o disquete do DOS no drive A: e clique em **Reiniciar a máquina**.
2. Rode `fdisk` e crie uma partição primária ocupando o disco inteiro. A máquina reinicia, ainda
   pelo disquete.
3. Formate com o sistema e copie o DOS:

```bat
format c: /s
md c:\dos
copy a:*.* c:\dos
```

4. Se o DOS vier em mais de um disquete, troque o disco e repita a cópia.
5. Crie os dois arquivos de configuração. `^Z` é Ctrl+Z, seguido de Enter:

```bat
copy con c:\config.sys
FILES=20
BUFFERS=20
^Z
copy con c:\autoexec.bat
@echo off
path c:\dos
prompt $p$g
^Z
```

6. Ejete o disquete e reinicie. A máquina deve parar em `C:\>`.

O `FILES=20` é necessário: a lojinha mantém nove arquivos abertos, e o padrão do DOS não chega.

### 3. Instalar o Turbo Pascal

Instale em **`C:\TP`**, onde os arquivos `.BAT` deste projeto o procuram. Devem ficar lá o `TPC.EXE`
(compilador), o `TURBO.EXE` (editor) e o `TURBO.TPL`.

### 4. Levar os fontes para a máquina

Gere o disquete no seu computador:

```bash
ferramentas/disquete.sh lojinha.img fontes/*.PAS testes/* exemplos/*.PAS instala/*
```

Ponha `lojinha.img` no drive B: e, no DOS, copie para o HD. É mais rápido e poupa o
disquete, que gasta a cada leitura; e nele não sobra espaço para compilar tudo.

```bat
md c:\build
copy b:*.* c:\build
```

### 5. Instalar a lojinha

```bat
c:
cd \build
instala
c:\lojinha\lojinha
```

O `instala` compila e copia o programa para `C:\LOJINHA`. Rodar de novo atualiza o programa sem
tocar nos cadastros nem na configuração.

### Guardar o HD

O HD é salvo sozinho no **IndexedDB** do navegador. A cada segundo a página confere se o DOS gravou
algo e guarda só os pedaços que mudaram; com a máquina parada, não grava nada. Fechar a aba ou
desligar o computador não apaga o HD, e ao reabrir a página ele volta como estava.

Mas ele só existe naquele navegador. Limpar os dados do site apaga essa cópia, e a página aberta de
outro endereço ou de outra pasta pode não enxergá-la. Use **Baixar imagem** de vez em quando.

Já os disquetes não são salvos: o que for gravado neles só fica se você baixar a imagem.

## O que dá para fazer na máquina

### Usar a lojinha

- **Cadastros:** digite o CPF ou o código de barras. Se existir, mostra e oferece editar ou remover;
  se não, oferece inserir. Nos campos, as setas navegam, F10 confirma e Esc desiste. O CPF tem o
  dígito verificador conferido; para experimentar, use `123.456.789-09`.
- **Buscas:** digite o começo do nome e tecle Enter. Escolha na lista e o cadastro abre.
- **Venda:** CPF, ou só Enter para consumidor; código, ou F2 para buscar pelo nome; quantidade, ou só
  Enter para 1. Seta para cima entra nos itens, e Del tira um. F10 fecha a venda.
- **Relatórios:** digite o mês, como `102026`, ou só Enter para o atual. Saem em arquivo texto, na
  pasta dos dados. Para ler: `type c:\lojdados\fp202610.txt | more`.

  | Arquivo | Relatório |
  |---|---|
  | `VD202610.TXT` | Vendas por dia |
  | `FP202610.TXT` | Faturamento por produto, do maior para o menor |
  | `FC202610.TXT` | Faturamento por cliente, do maior para o menor |

- **Manutenção:** retira os excluídos e refaz os índices. Precisa de espaço livre no disco do
  tamanho do maior cadastro; se faltar, ou se a luz cair no meio, nada se perde: basta rodar de
  novo.

A configuração fica em `C:\LOJINHA\LOJINHA.CFG`:

| Linha | O que é |
|---|---|
| `Dados` | Pasta dos cadastros (`C:\LOJDADOS`) |
| `Pagina` | Página de código do DOS; com 850, a busca ignora acentos |
| `CacheClientes`, `CacheProdutos` | Páginas de memória para cada arquivo, no mínimo 8 |

### Encher a base de dados

O `SEMEIA` enche a base com dois meses de vendas, como se tivessem sido digitadas: cadastra clientes
e produtos, registra cada venda e soma no dia. O `instala` já o põe em `C:\LOJINHA`.

As vendas estão em `dados/`. Gere um disquete com elas:

```bash
ferramentas/disquete.sh vendas.img dados/*.csv
```

Ponha no drive B:, copie para a pasta dos dados (a lojinha a cria na primeira vez que abre) e rode uma
vez para cada mês:

```bat
copy b:*.csv c:\lojdados
c:\lojinha\semeia c:\lojdados\vendas1.csv 202610
c:\lojinha\semeia c:\lojdados\vendas2.csv 202611
```

Leva uns 2 minutos por mês, para cerca de 9.000 vendas. No fim, o programa
compara a soma do CSV com a dos dias.

- O segundo parâmetro é o mês (`AAAAMM`), que precisa estar sem vendas. O que já existe em outros
  meses e nos cadastros é mantido.
- O CSV só traz nome do cliente, código do produto e valor. CPF, descrição e quantidade são
  inventados; o valor de cada item é exatamente o do arquivo.
- Se for interrompido, o mês fica pela metade. Se a base só tem o que foi semeado, apague tudo e
  comece de novo; os CSVs ficam:

```bat
del c:\lojdados\*.dat
del c:\lojdados\*.idx
del c:\lojdados\*.ix1
```

- Para manter o resto, apague só `v202610.dat` (o mês interrompido) e `dias.*`, abra a lojinha, rode
  a Manutenção se ela pedir, e semeie de novo.

### Rodar os testes

Em `C:\BUILD`, `testa` compila e roda. Com um número, roda só aquele caso. O resultado fica também
num arquivo `.LOG`.

```bat
testa t_bptree
testa t_bptree 5
```

| Teste | O que confere |
|---|---|
| `t_rb` | Árvore red-black |
| `t_cache` | Cache de páginas e gravação em disco |
| `t_bptree` | B+Tree, inclusive com queda de luz simulada |
| `t_ordena` | Ordenação externa e agregação |
| `t_tabela` | Registros com índices, reindexação e compactação |
| `t_form` | Campos e formulários |
| `t_cadast` | Telas de cadastro |
| `t_busca` | Lista e busca por nome |
| `t_venda` | Vendas, total do dia, recuperação de queda e a tela |
| `t_semeia` | Semeadura a partir de um CSV |
| `t_relat` | Relatórios em arquivo e a tela deles |

### Ver uma agregação de verdade

O exemplo `RELAT` soma por produto as 10.000 vendas de `vendas1.csv`, copiado como
[acima](#encher-a-base-de-dados):

```bat
testa relat c:\lojdados\vendas1.csv
testa relat c:\lojdados\vendas1.csv 8000
```

O segundo comando limita a memória a 8.000 bytes, para obrigar o uso de arquivos temporários. O
resultado sai em `RELAT.TXT`.

### Programar

`c:\tp\turbo` abre o editor do Turbo Pascal; `c:\tp\tpc /m programa` compila pela linha de comando.
Para trazer um arquivo de volta, copie para um disquete e use **Baixar** no painel do drive.

A máquina continua rodando com a aba escondida: dá para deixar um teste demorado processando.

## Rodar no Linux

Os fontes são os mesmos do DOS, e os arquivos de dados também: uma base criada num abre no outro.
Precisa do Free Pascal (testado com o 3.2.2) e de um terminal com pelo menos 80 × 25.

```bash
sudo apt install fp-compiler
```

```bash
linux/compila.sh
```

```bash
linux/lojinha/lojinha
```

Os cadastros ficam em `linux/lojinha/lojdados`, e a configuração em `linux/lojinha/LOJINHA.CFG`.

**Encher a base**, com as vendas de `dados/`. Leva menos de um segundo:

```bash
linux/lojinha/semeia dados/vendas1.csv 202610
```

```bash
linux/lojinha/semeia dados/vendas2.csv 202611
```

**Trazer a base do DOS:** copie os arquivos de `C:\LOJDADOS` para `linux/lojinha/lojdados`, com os
nomes em maiúsculas, e ponha em `Pagina` o mesmo valor do DOS.

**Configuração**, em `linux/lojinha/LOJINHA.CFG`. Compilar de novo não mexe nela:

| Linha | O que é |
|---|---|
| `Dados` | Pasta dos cadastros; sem ela, `lojdados`, ao lado do programa |
| `Pagina` | Página de código em que os cadastros são gravados, um byte por letra. Vem com 850, a única em que a busca ignora acentos |
| `Terminal` | Codificação do seu terminal: `UTF-8`, que é o padrão, ou um número |
| `CacheClientes`, `CacheProdutos` | Como no DOS |

`Pagina` e `Terminal` aceitam 437, 850, 860, 1252, 28591 (ISO-8859-1) e 28605 (ISO-8859-15); o
programa converte de uma para a outra. Quem mudar `Pagina` com a base cheia deve rodar a Manutenção,
porque a ordem dos índices muda; os acentos já gravados não são convertidos.

**Ler os relatórios:** eles também saem na página de `Pagina`. Num terminal em UTF-8:

```bash
iconv -f CP850 -t UTF-8 linux/lojinha/lojdados/FC202610.TXT | less
```

**Cuidado:** `linux/lojinha` está no `.gitignore`, com os cadastros dentro. Um `git clean -X` apaga
tudo. Para uma base que importa, aponte `Dados` para outra pasta.

**Teclas:** as mesmas. Se o seu terminal usa F10 para o menu dele, Ctrl+S faz o papel de F10.

**Testes:** `linux/testa.sh` roda todos; `linux/testa.sh t_bptree 5`, um caso só. São pulados os que
dependem do DOS, como a queda de luz simulada, que desvia a INT 21h.

## O que ficou de fora, de propósito

Este é um estudo de estruturas de dados numa máquina antiga, não um sistema para uma loja de verdade.
Estas regras de negócio foram omitidas:

- **Unidade de medida:** o sistema só faz preço × quantidade. Se o produto é vendido fracionado, a
  unidade faz parte da descrição: "Peito de frango (kg)". Outra unidade é outro produto.
- **Desconto**
- **Forma de pagamento**
- **Estoque**

São só cálculos em cima dos dados de uma linha, ou outras aplicações dos mesmos algoritmos. Para o
estudo basta o mínimo de cada coisa: cadastro, recuperação, registro dos fatos e agregação.

## O que tem em cada pasta

| Pasta | Conteúdo |
|---|---|
| `fontes/` | As units e o programa `LOJINHA.PAS` |
| `testes/`, `exemplos/` | Programas de teste e de demonstração |
| `dados/` | Dois meses de vendas em CSV, para encher a base |
| `instala/` | Instalador e configuração inicial |
| `linux/` | O que só o Linux usa: a tela e o teclado, a configuração e os scripts |
| `medicoes/` | Medições de velocidade que embasaram decisões |
| `pagina/` | A página do 286 |
| `ferramentas/` | `disquete.sh` gera disquetes de 720 KB; `roda.js` roda um programa no emulador sem ninguém olhando (Node e Playwright; `npm install` nessa pasta) |

## Créditos

O emulador é o [PCjs](https://www.pcjs.org/), de Jeff Parsons, com licença MIT.

As ROMs do BIOS do AT e da placa EGA são da IBM, e a licença do PCjs não as cobre: ele as mantém para
fins de arquivo e demonstração. Este repositório não as distribui. A página online e o `monta.py` as
buscam no repositório do PCjs.

O DOS e o Turbo Pascal também são de terceiros e ficam por conta de cada um.

O código deste repositório está sob a licença MIT (arquivo `LICENSE`).
