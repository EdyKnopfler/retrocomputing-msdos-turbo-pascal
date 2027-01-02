# Lojinha em Turbo Pascal 5.5: decisões e ponto de retomada

Iniciado em 2026-12-25.

Antecessor em QBasic: https://github.com/EdyKnopfler/retrocomputing-qbasic
(docs com regras de negócio e histórico; protótipos em `testes/`).

## Passos

Cada etapa termina com testes que rodam sozinhos e gravam o resultado em texto.

- [x] Framework
  - [x] Unit de testes
  - [x] Árvore red-black
  - [x] Cache de páginas e gravação forçada em disco
  - [x] B+Tree, com repetição opcional e leitura nos dois sentidos
  - [x] External merge sort
  - [x] Agregação (map-reduce)
  - [x] Tabela: registros + índices, reindexação e compactação
  - [x] Busca textual: collate configurável
  - [x] Campos e formulário
  - [x] Lista rolável e tela de busca
  - [x] Arquivo de configuração
- [x] Cadastros
  - [x] Clientes
  - [x] Produtos
  - [x] Busca por nome
  - [x] Menu, manutenção e instalador
- [x] Vendas
  - [x] Arquivo por mês, com recuperação de queda
  - [x] Total por dia em tempo real
  - [x] Tela de venda
  - [x] Semeadura da base a partir de CSV
- [x] Relatórios
  - [x] Vendas por dia
  - [x] Faturamento por produto e por cliente
  - [ ] Fechamento do mês (opcional: só faria falta para somar muitos meses)
- [ ] Portar para Free Pascal
  - [ ] Windows
  - [x] Linux
  - [ ] Mac (por conta de quem pegar o código!)

## Como retomar

- `fontes/`: units do sistema. `testes/`: um programa `T_*.PAS` por módulo.
- Disquete: `ferramentas/disquete.sh saida.img fontes/*.PAS testes/*`
- No 286, com o disquete em B: `testa t_rb` compila e roda todos os casos;
  `testa t_rb 5` roda só o quinto. O resultado também fica em `T_RB.LOG`.

Ciclo de trabalho: o usuário dá o objetivo de cada etapa, os dois planejam e o
Claude implementa. O Claude edita e gera imagens de disquete; o usuário roda na
página do 286 (PCjs) e devolve disquete ou captura. O Claude também compila e
testa sozinho com `ferramentas/roda.js`.
- Entrega ao usuário: um disquete só, sempre `testes.img`, com tudo; cada um substitui o
  anterior. Junto, dizer quais testes rodar: o novo e os das units que mudaram.
- O usuário copia o disquete para `C:\BUILD` e compila lá. Os CSVs de vendas (`dados/`) estão em
  `C:\LOJDADOS` (foram uma vez, em disquete próprio): não mandar mais nos discos de fontes.

## Ambiente

- Página do 286 em `pagina/` (online) e `pagina/offline/` (`monta.py` baixa PCjs e ROMs para
  `assets/`, fora do git). ROMs, DOS, Turbo Pascal e imagens de HD nunca vão para o repositório.
- 286, 1 MB, HD de 20 MB, PC DOS 3.30, Turbo Pascal 5.5 em `C:\TP`.
- Programa pequeno: 572 KB livres. O DOS 3.3 não tem HMA.
- Fontes em ASCII puro com CRLF; nomes 8.3.

## Decisões

| Tema | Decisão | Motivo |
|---|---|---|
| Repositório | Novo, separado do QBasic | Decisão do usuário |
| Polimorfismo | Objetos nativos; virtuais só onde o comportamento varia (hoje, a ordenação) | Mesma velocidade de record + ponteiros, menos amarração |
| Estado | Sempre na instância, nunca em variável de unit | Várias instâncias ao mesmo tempo |
| Índice, arquivo, cache | Objetos sem virtuais | Chamadas diretas |
| Herança | Rasa: motor, relatório, variação da ordem | Simplicidade |
| Índices | B+Tree, páginas de 512 bytes, tamanho da chave parametrizado e gravado no cabeçalho | Ordem de inserção deixa de importar |
| Chaves | Bytes de tamanho fixo, comparáveis byte a byte | CPF 11, EAN-13 13; número exigiria inverter os bytes |
| Cache | Um por índice, com nº de páginas em arquivo de configuração do app; padrão 32 (16 KB) para cada | O usuário ajusta conforme a memória e o volume de buscas |
| Memória em processos longos | Relatório e reindexação podem tomar a memória do cache; as buscas seguintes o repovoam | Simplicidade |
| Ordenação | External merge sort genérico; se tudo couber, termina na primeira passada sem arquivo temporário | Não contar com a RAM |
| Agregação | Map-reduce sem paralelismo: agrega em árvore red-black na memória; quando enche, grava um bloco ordenado de agregados parciais e esvazia; no fim, intercala os blocos combinando chaves iguais | A memória guarda grupos, não vendas; datas chegam em ordem e degenerariam uma binária simples |
| Red-black | Completa, com remoção; usada na agregação e para localizar páginas no cache | Uma estrutura só para os dois usos |
| Gravação | Toda alteração vai para o disco na hora, de forma síncrona; o cache nunca guarda algo que só exista na memória | É um banco de dados |
| Páginas descartadas | Vetor circular com os números das últimas descartadas (4 bytes cada, busca linear só quando a página não está no cache) | Distingue "um cache maior ajudaria" de "as buscas são espalhadas" |
| Limites | Nenhum limite nem ajuste baseado em volume de dados presumido; o que varia fica na config | O programa é agnóstico |
| Estatísticas | O sistema mantém as do cache e, numa tela, sugere aumentar ou diminuir cada um | Ajuste orientado, decidido pelo usuário |
| Coleções | Só criar a que uma etapa for usar | Não recriar o `java.util` |
| Reindexação | Opção de menu, sem gatilho automático; reinsere na B+Tree tudo que não foi excluído, a partir dos dados | Uso da época; recupera índice corrompido |
| Vendas | Um arquivo por mês, denormalizado | Mantido do projeto anterior |
| Dinheiro | Centavos inteiros: `LongInt` em preços; totais em `Real` com centavos inteiros | `SINGLE` perde centavos; `LongInt` vai até R$ 21,4 milhões |
| Validação de CPF e código de barras | Fica para a etapa dos cadastros | O foco são as estruturas |

### Propostas do Claude, ainda sem confirmação explícita do usuário

- Config: mínimo de 8 páginas; se não couber na memória, reduzir e avisar.

## Medições (TP 5.5 na página do 286; fontes em `medicoes/`)

| O quê | Resultado | Fonte |
|---|---|---|
| Busca em árvore binária em RAM, 5041 chaves, balanceada | 1,68 ms | MEDE |
| Idem, degenerada, última chave | 681 ms | MEDE |
| Comparação sem estado: direta / ponteiro / virtual | 12,3 / 14,8 / 15,9 us | CHAMA |
| Com estado da instância: record + ponteiro / virtual | 22,7 / 21,6 us | M1 |
| Shell sort de 3500 registros de 17 bytes: ponteiro / virtual | 5,82 / 5,71 s | M2 |
| Achar 1 página entre 700: linear / binária em sequência / binária embaralhada / hash | 2,91 / 2,86 / 0,38 / 0,28 ms | ACHA |
| Cache: página na memória / fora / Grava síncrona / sem esperar | 0,29 / 3,84 / 3,30 / 1,10 ms | T_CACHE |
| B+Tree, 2000 EANs, cache de 32: inserir em lote / buscar / inserir esperando o disco | 6,87 / 5,99 / 6,59 ms | T_BPTREE |
| Relatório de 10.000 vendas, 1.899 produtos: toda a memória / 60.000 bytes / 8.000 bytes | 24,4 / 30,2 / 40,5 s | RELAT |
| Tabela com 1000 registros: cadastrar / achar / reindexar / compactar com metade excluída, por registro | 16,92 / 5,93 / 7,41 / 7,41 ms | T_TABELA |
| Tabela de 500 com 2 secundários: cadastrar / listar por nome / reindexar os 3 | 33,28 / 5,27 / 17,91 ms | T_TABELA |

O PCjs não imita a demora mecânica do HD: num disco real da época, os tempos com
disco seriam bem maiores.

Na ordenação são uns 78 us por comparação, e só uns 22 são da chamada: o resto é
principalmente mover registros e calcular posições.

`GEN` e `INST` são exemplos: ordenação genérica com objetos e com record + `Ctx`.

## Telas (2026-12-27)

- `TECLADO.PAS`: teclas por um objeto (`TTeclado`); nos testes, uma subclasse digita um roteiro.
- `CAMPOS.PAS`: `TCampo` edita um valor (setas esquerda/direita, Home, End, Ins, Del).
  Subclasses: `TCampoDigitos` (com máscara) e `TCampoDinheiro` (centavos).
- `FORMULAR.PAS`: `TFormulario` navega (cima/baixo, Tab, Enter) e desiste com Esc. Enter no
  último campo pergunta se confirma (pedido do usuário); F10 confirma direto, sem obrigar. O mesmo serve para incluir e editar. Não grava: o registro vai inteiro para a
  tabela só depois de confirmado.
- Nada disso conhece a lojinha. `exemplos/FORM.PAS` experimenta a digitação.
- `CADASTRO.PAS`: `TCadastro` abstrata, com o fluxo do projeto em QBasic: digita a chave;
  achou, mostra e oferece editar, remover ou voltar; não achou, oferece inserir. Depois
  volta para a chave. A chave não é editável e é completada com zeros à esquerda.
- `CLIENTES.PAS` e `PRODUTOS.PAS`: a tabela e a tela de cada um. CPF com verificador errado é
  recusado; código de barras errado avisa e pode ser aceito (código interno da loja).
- `LOJINHA.PAS`: menu e manutenção (compacta e reindexa tudo). `LOJINHA.CFG`: `Dados`,
  `Pagina`, `CacheClientes`, `CacheProdutos`. `instala/INSTALA.BAT` compila e copia para
  `C:\LOJINHA`.
- Os cadastros ficam separados do programa, na pasta `Dados` da configuração (padrão
  `C:\LOJDADOS`; pedido do usuário). O `.CFG` é lido da pasta do `.EXE`, então o programa abre
  de qualquer lugar. Se a pasta não existe, pergunta antes de criar.
- Busca por nome (desenho do usuário): nada de lista completa para navegar. Opção do menu;
  primeiro o campo de texto, depois do Enter a lista só dos que combinam. Enter abre no
  cadastro, Esc volta ao campo, Esc no campo volta ao menu. Depois do cadastro, volta ao campo
  com o texto. "Combinar" é começar com o texto, na forma canônica do índice.
- `LISTA.PAS`: `TLista` abstrata, rolável. Cada item é uma linha de texto livre, sem colunas, e
  um número. Só as linhas visíveis ficam na memória. `BUSCA.PAS`: `TListaTabela` (registros de
  uma tabela por um índice secundário; a subclasse dá `TextoLinha`) e `TBusca` (a tela).
- Andar para trás no índice: as folhas só apontam para a frente, e o formato não mudou.
  `AntesDe` desce da raiz e volta pela trilha (a recursão) até um filho à esquerda. Na tabela,
  `PrimeiroPor` e `VizinhoPor` andam nos dois sentidos a partir da posição do registro.
- Campos (do projeto anterior): cliente com CPF, nome,
  telefone, endereço (60), complemento (40), CEP, cidade, UF; produto com código de barras,
  descrição (50) e preço. Estoque fica para as vendas.

## Tabela: registros + índice (`fontes/TABELA.PAS`, 2026-12-26)

- `TTabela` é classe abstrata que integra o `.DAT` com o seu `.IDX`. Cada cadastro é uma
  subclasse; o programa só chama a subclasse, que faz os casts num lugar só.
- A subclasse sobrescreve `PegaChave`, `Excluido` e `MarcaExcluido`: a base não impõe
  convenção de onde ficam. Esquecer um para em `Abre` com o erro 211.
- `.DAT` sem cabeçalho, só registros crus (o cache usa uma página por registro).
- Dados vão ao disco antes do índice. `Acha` confere se o registro bate com a chave; se
  não bater, exige reindexar. Índice perdido: abre, avisa e exige reindexar.
- `Reindexa` vai do fim para o começo: havendo chave repetida, vale o registro mais novo,
  e o outro é marcado excluído.
- Espaço de excluídos volta só com `Compacta` (decisão do usuário: custo jogado para fora
  do expediente, como na época). Copia os que valem para um `.NOV` e o força ao disco; só
  então marca o índice e troca os nomes (`.DAT` vira `.ANT`, `.NOV` vira `.DAT`, `.ANT` sai),
  esvaziando os buffers do DOS a cada passo; depois reindexa. Precisa de espaço livre para
  os registros que valem; disco cheio só custa o `.NOV`.
- Queda na compactação (princípio do usuário): guardar o original e recomeçar do zero, nunca
  retomar do meio. A `Abre` arruma as sobras: sem `.DAT`, o `.ANT` volta a ser ele; com ele,
  o `.ANT` sai; o `.NOV` é sempre apagado.
- A primeira versão, escolha do Claude, compactava no próprio arquivo com gravação adiada. O
  cache gravava as páginas pendentes fora de ordem, e uma queda podia perder registros: o
  `T_TABELA` reproduziu no 286 (14 de 55 quedas, com um excluído no começo do arquivo).
- `testes/QUEDA.PAS`: a queda simulada, agora uma unit, recusa as gravações (40h), exclusões
  (41h) e trocas de nome (56h) a partir da N-ésima. O `T_TABELA` compacta com a luz caindo
  em cada uma delas.
- Melhoria sugerida, não feita (o usuário não quer refinar tanto o projeto): registro gravado
  pela metade. No `.DAT`, um registro cujo tamanho não divide 512 pode atravessar a divisa de
  dois setores; o *commit* do DOS grava os dois um depois do outro, e uma queda entre eles
  deixa metade nova e metade velha. O pior caso é o `TDia` (21 bytes, regravado a cada venda):
  na posição 48 o corte cai no meio do `Total`, e o dia pode somar a venda duas vezes ou
  perdê-la, sem aviso. Em clientes (225) e produtos (69), mistura campos e pode criar uma chave
  que nunca existiu. Correção: a `TTabela` arredonda a página do `.DAT` para a potência de 2
  seguinte (32, 128 e 256 bytes), com enchimento zero, como a B+Tree já faz com os 512 bytes;
  os tipos dos registros não mudam. Teste: nenhuma posição atravessa setor (roda no Linux). O
  formato muda, então uma base antiga tem de ser semeada de novo.
- Índices secundários (até 8, `.IX1` em diante, com repetição): a subclasse declara cada um
  com `Secundario` no construtor e tira a chave em `PegaSecundaria`. Declarar um novo em
  tabela que já tem dados só exige reindexar.
- Ordem: dados, secundários, principal. `ProximoPor` confere o registro com o índice e
  exige reindexar se não baterem. Queda no meio de um cadastro pode deixar o registro
  visível por nome e não pela chave, até reindexar.
- Busca textual com collate (ideia do usuário, `fontes/COLLATE.PAS`): tabela de 256 trocas
  que leva à forma canônica, maiúscula sem diacrítico. Opcional e por índice: `Secundario`
  recebe um `PCollate`, ou `nil` para códigos, que ficam exatos. O índice aplica ao gravar
  e ao procurar; o registro guarda o texto original. `Troca` faz
  ajustes. Mudar o collate exige reindexar (a leitura percebe).
- Página de código (decisão do usuário): configurável no sistema (irá para o arquivo de
  configuração, via `ParaPagina`). Na 850, a busca ignora acentos; na 437 ou outra, só
  ignora maiúsculas. Acentos em português são assunto da 850; sem mapa para a 437.
- O HD do usuário (cópia de 2026-12-24) usa a página 437, sem ã e õ. O DOS dele tem
  `DISPLAY.SYS` e `EGA.CPI` para ativar a 850; ativar ainda não foi testado nem decidido.
- Erro de programação falhar alto na execução basta; não precisa ser pego na compilação.

## Ordenação externa e agregação (2026-12-25)

- `fontes/BLOCOS.PAS`: motor comum (blocos ordenados em disco, intercalação de até
  16 por vez, quantas passadas a memória exigir). `ORDENA.PAS` (`TOrdenacao`) e
  `AGREGA.PAS` (`TAgregacao`) herdam dele. Quem usa herda e define `Compara` ou
  `Combina`, e `Entrega`.
- Memória é parâmetro da instância (0 = toda a livre). Se couber, não usa disco.
- Ordena ponteiros, não registros; iguais saem na ordem de chegada.
- `Combina` também junta parciais: para média, guardar soma e contagem.
- `exemplos/RELAT.PAS`: mais vendidos, com a agregação alimentando a ordenação.
  Mesmo resultado, byte a byte, com 8.000 bytes, 60.000 ou toda a memória.
- Nível de detalhe (pedido do usuário): caminho feliz e poucas exceções simples.
  Robustez é revista na etapa do arquivo de registros e da reindexação.

## B+Tree (`fontes/BPTREE.PAS`, 2026-12-25)

- `TIndice` é uma instância por índice, com o seu `TCache`. Chave de 1 a 255 bytes,
  sem repetição, apontando para um `LongInt` (a posição do registro).
- Página de 512 bytes: 33 CPFs ou 29 EANs por nó.
- Remoção tira a chave da folha, sem fundir nós. Folha vazia é reaproveitada;
  refazer o índice compacta.
- Divisão de nó: reserva antes todas as páginas novas (disco cheio não estraga
  nada), marca o cabeçalho como "em andamento", grava, desmarca. Queda no meio:
  `Danificado = True` ao abrir; buscas permitidas, alterações recusadas.
- Reindexar: `ComecaLote(True)`, `Insere` de cada registro ativo, `TerminaLote`.
  Dentro do lote, não espera o disco a cada gravação.
- Chaves chegando em ordem crescente deixam as folhas cheias, não pela metade.
- Inserção sem divisão grava uma página só, sem marca. Com 512 bytes ela é um setor
  do disco; páginas maiores perderiam essa garantia.
- Repetição é opcional: `TIndiceRepetido` (subclasse) guarda chave + dado como chave, que
  assim nunca se repete na árvore. Custa 4 bytes por entrada; `Remove` recebe também o
  dado, para saber qual tirar. É o índice secundário da `TTabela`.
- 15 casos em `testes/T_BPTREE.PAS`, incluindo queda simulada em cada uma das 13
  gravações de uma divisão em 3 níveis (INT 21h interceptado). Oito defeitos
  plantados, todos acusados.

## Cache de páginas (`fontes/CACHE.PAS`, 2026-12-25)

- `TCache` é uma instância por arquivo: arquivo, memória, relógio e estatísticas
  próprios. Tamanho da página e número de páginas são parâmetros de `Abre`.
- `Pega`/`Nova` prendem a página; `Solta` libera; `Grava` vai ao disco na hora.
- Descarte pelo algoritmo do relógio; página presa nunca sai.
- Memória pedida aos poucos. Se acabar antes do limite, usa as que couberam.
- Gravação forçada em `fontes/DISCO.PAS`: INT 21h AH=68h no DOS 3.30 ou mais novo;
  antes disso, duplica e fecha o handle. As duas testadas no PC DOS 3.30.
- `Nova` já grava a página zerada: disco cheio aparece antes de alterar as outras.
- Gravação que falha: a página sai do cache ao ser solta e volta a valer o disco.
- `Sugestao`: nunca encheu = diminuir; pelo menos 10% das buscas são de páginas
  recém-descartadas = aumentar; o resto = manter. Mínimo de 100 buscas.
- Custo por página, além do conteúdo: 38 bytes.
- 18 casos em `testes/T_CACHE.PAS`; oito defeitos plantados, todos acusados.

## Red-black: como foi testada (2026-12-25)

- 16 casos em `testes/T_RB.PAS`, todos passando no TP 5.5.
- Comparada com uma tradução da `java.util.TreeMap` (OpenJDK, GPLv2 com Classpath
  Exception) em 6.000 operações sorteadas: mesmo conteúdo, formato e cores. A
  tradução **não fica neste repositório**; o usuário guarda à parte.
- Oito defeitos plantados de propósito na unit: os testes acusaram todos.
- Cada nó gasta 14 bytes além da chave e do valor.

## Do projeto anterior

- A lógica de merge do `EXMRGSRT.BAS`, transcrita para Python e com a gravação
  completada, ordenou todos os casos testados, preservando empates. O `.BAS` não foi executado.
- `BPTREE1.BAS` serve de base para inserção e split.
- As vendas em CSV, em UTF-8 com acentos, estão agora em `dados/`, com CRLF; o `SEMEIA` converte os
  nomes para a página de código.

## Armadilhas do Turbo Pascal

- Variável de `for` tem que ser local ao procedimento; parâmetro de método não pode ter
  o nome de um campo do objeto.
- O heap não é compactado: `MemAvail` pode ser grande e `MaxAvail` pequeno.
- Primeiro registro do arquivo é `Seek(f, 0)`.
- `Eof` avisa antes da leitura (no QBasic, depois).
- `Integer` estoura em 32767; cada `New`/`GetMem` vai até 64 KB.
- Objeto com virtuais exige o construtor antes do uso; `{$R+}` nos testes.
- Linha de fonte: até 126 caracteres (erro 11).
- Não copiar instâncias: as cópias dividem o mesmo buffer.
- `var R` sem tipo não é conferido pelo compilador; converter só dentro dos métodos.
- `Real` guarda uns 11 dígitos: não serve para montar EAN de 13.
- `TVenda(Buf^[i])` não compila (erro 61: tamanhos diferentes); usar `Move` ou parâmetro `var`.

## Porte para Free Pascal (Linux, 2026-12-30)

- Fontes únicos. Toda unit começa com uma linha de `{$IFDEF FPC}`, que o Turbo Pascal pula:
  `{$MODE TP}` (`Integer` de 16 bits), `{$PACKRECORDS 1}` (registros sem buracos) e
  `{$MINFPCONSTPREC 64}`.
- A última veio de um erro de verdade, achado pelos testes: no x86_64, `1.0 * Preco * Milesimos` era
  feito em `Single`, com uns 7 dígitos, e valores altos saíam errados.
- `MAQUINA.PAS` junta o que depende do sistema: relógio, barra dos caminhos, memória livre. Sem
  `MemAvail` no Free Pascal, a memória é um limite nosso: 32 MB, ou 450.000 bytes nos testes, para
  os casos de pouca memória continuarem valendo.
- A página de código é a de `Pagina`, como no DOS; a do terminal, que só o Linux lê, é a de `Terminal`,
  em geral UTF-8. A conversão passa por Unicode e usa as tabelas que vêm com o Free Pascal (unit
  `charset`).
- `linux/crt.pas` substitui a `Crt` do Free Pascal: faz essa conversão e guarda a tela
  80 × 25 num vetor, que os testes conferem no lugar da memória de vídeo.
- `DISCO.PAS` usa `fsync`.
- Prova: semear os dois meses no Linux gera os mesmos 10 arquivos que o 286, byte a byte. Abrindo a
  base do 286 no Linux, os relatórios de faturamento só diferem no fim de linha.
- Pulados no Linux: a queda de luz simulada (2 casos, desviam a INT 21h) e as duas formas de forçar o
  disco.
- Windows: nada testado. Falta a tela e o teclado, e trocar o `fsync` por `FlushFileBuffers`.

## Vendas (`fontes/VENDAS.PAS` e `TELAVEND.PAS`, 2026-12-28)

- Regras de negócio omitidas (decisão do usuário; motivo no README): unidade de medida, desconto,
  forma de pagamento, estoque. Também não há trava de quantidade fracionária por produto.
- Um arquivo por mês, `VAAAAMM.DAT`, que só cresce: um registro binário de tamanho fixo por item,
  denormalizado (CPF e nome do cliente, código e descrição, preço do momento). É a fonte da
  verdade. Cada item leva o número da venda e o total de itens: venda pela metade é descartada.
- Quantidade em milésimos, `LongInt`. O total do item é arredondado para o centavo uma vez, na
  venda, e gravado; os relatórios não recalculam.
- Total por data em tempo real, numa tabela com B+Tree: um registro por dia, somado a cada venda.
  Ele guarda até que linha do arquivo já somou; ao abrir, soma o que faltar depois de uma queda.
- Total do mês: soma dos dias, não é gravado.
- Por produto e por cliente: mês corrente, agrega ao pedir; mês fechado, tabelas geradas no
  fechamento, na manutenção. Agregar a cada venda foi descartado: várias gravações por venda, e
  quase não encolhe (o cliente raramente compra duas vezes no dia).
- Quantidades só se somam dentro do mesmo produto; entre produtos, só dinheiro.
- Estorno, se vier: venda com quantidade negativa.
- Tela (desenho do usuário para os campos): CPF, vazio = Consumidor; código, ou F2 que busca pelo
  nome; quantidade em campo separado, vazia = 1. Seta para cima e Del tiram um item; F10 fecha.
- Uma rotina só soma no dia (`SomaPendentes`), depois de cada venda e ao abrir o programa. Apagar
  `DIAS.*` faz refazer tudo a partir das vendas. Falha na soma não desfaz a venda: avisa.
- Medido: venda de 5 itens com a soma do dia, 24 ms; refazer os dias, 10 ms por venda. Cada item
  ocupa 158 bytes. Até 200 itens por venda.

## Semeadura (`fontes/SEMEAR.PAS` e `SEMEIA.PAS`, 2026-12-30)

- O que importa é o resultado final ser o mesmo do programa (decisão do usuário): por dentro, vai em
  lote. `LOJA.PAS` abre as tabelas para os dois programas.
- As linhas se espalham pelos dias do mês, na ordem do arquivo. As do mesmo cliente no mesmo dia
  formam uma venda. Cliente é achado pelo índice de nomes.
- Valor do item = valor da linha, exato. Quantidade de 1 a 5, só quando divide o valor sem resto; o
  preço de cada venda varia, como no CSV.
- CPF sequencial com dígitos verificadores certos; descrição sai do código do produto.
- Recusa mês que já tem vendas: rodar duas vezes não duplica.
- Conferido fora do emulador: cada item gravado contra o CSV, e os dias contra a soma dos itens.
- Carga em lote: `TTabela.ComecaLote` (índices marcados em andamento; queda obriga a reindexar) e
  `TVendas.ComecaLote` (itens em blocos de até 200, dia somado quando a data muda).
- Trabalha um dia por vez, com duas red-blacks como memória dos clientes e produtos já vistos; cada
  linha aponta para o nó. Os novos do dia são inseridos em ordem de chave. Se encher, esvazia.
- O cache, com `Sincrono = False`, só grava a página alterada quando ela sai da memória.
- `ComparaBytes` usa `REPE CMPSB` por `inline`; a versão em Pascal fica para o Free Pascal.
- `SomaPendentes` soma um dia por vez, e não uma venda: refazer os dias caiu de 10 para 4 ms por venda.
- Medido: 10.000 itens em 8.960 vendas, com os cadastros vazios, 142 s; 10.848 itens em 9.637
  vendas, com eles cheios, 104 s. Uma venda por vez, esperando o disco: 554 e 527 s. Os dois meses
  ocupam 4 MB.

## Relatórios (`fontes/RELATOR.PAS` e `TELAREL.PAS`, 2026-12-30)

- Saem em arquivo texto, `XXAAAAMM.TXT`, onde `XX` é a sigla do relatório (decisão do usuário), na
  pasta dos dados. `TRelatorio` cuida do arquivo; a subclasse dá sigla, título e linhas.
- `VD`, vendas por dia: percorre a faixa do mês na B+Tree de `DIAS`; não lê as vendas.
- Mês sem vendas não gera arquivo; erro no meio apaga o que ficou.
- `FP` e `FC`, faturamento por produto e por cliente, do maior total para o menor: o mesmo programa
  com outra chave. Lê o arquivo do mês em sequência, agrega (`TAgregacao`), e a saída alimenta a
  ordenação (`TOrdenacao`). Metade da memória livre para cada uma; o que não cabe vai para o disco.
- O nome no relatório é o da última venda do mês. Quantas vendas o cliente fez = quantos itens 1.
- Medido na lojinha, com 10.000 itens: 15,2 s cada (1.899 produtos; 1.724 clientes).
- No menu, 6 em diante são relatórios, e a manutenção foi para o 9.
