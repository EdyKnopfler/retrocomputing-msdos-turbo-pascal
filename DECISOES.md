# Lojinha em Turbo Pascal 5.5: decisões e ponto de retomada

Registrado em 2026-12-25. Fase: implementação; prontos: unit de testes e red-black.

Antecessor em QBasic: https://github.com/EdyKnopfler/retrocomputing-qbasic
(docs com regras de negócio e histórico; protótipos em `testes/`).

## Como retomar

- `fontes/`: units do sistema. `testes/`: um programa `T_*.PAS` por módulo.
- Disquete: `ferramentas/disquete.sh saida.img fontes/*.PAS testes/*`
- No 286, com o disquete em B: `testa t_rb` compila e roda todos os casos;
  depois, `t_rb 5` roda só o quinto. O resultado também fica em `T_RB.LOG`.

Ciclo de trabalho: o usuário dá o objetivo de cada etapa, os dois planejam e o
Claude implementa. O Claude edita e gera imagens de disquete; o usuário roda na
página do 286 (PCjs) e devolve disquete ou captura. O Claude também compila e
testa sozinho com `ferramentas/roda.js`.

## Ambiente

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

- Dados e índice em arquivos separados (a B+Tree guarda chave e RRN).
- Remoção simples na B+Tree: tirar a chave da folha, sem fundir nós; a reindexação
  compacta. Necessária para corrigir uma chave digitada errada.
- Marca de "alteração em andamento" no cabeçalho do índice: se estiver ligada ao
  abrir, houve queda no meio de um split, e o sistema oferece reindexar.
- Durante a reindexação, não forçar cada gravação; só ao final.
- Config: mínimo de 8 páginas; se não couber na memória, reduzir e avisar.
- Sugestões do cache, primeira versão: contadores simples (acertos, leituras,
  trocas, máximo de páginas ocupadas). Nunca encheu: pode diminuir. Cheio e
  trocando muito: pode aumentar.
- Descarte do cache pelo algoritmo do relógio, com marca de página presa
  (evita descartar o nó que está sendo dividido).
- Ordenar ponteiros para os registros, em vez de mover registros.
- Forçar a gravação com INT 21h, AH=68h (DOS 3.3 ou mais novo), pois o Pascal só
  tem `Flush` para arquivos `Text`. Ainda não testado.

## Medições (TP 5.5 na página do 286; fontes em `medicoes/`)

| O quê | Resultado | Fonte |
|---|---|---|
| Busca em árvore binária em RAM, 5041 chaves, balanceada | 1,68 ms | MEDE |
| Idem, degenerada, última chave | 681 ms | MEDE |
| Comparação sem estado: direta / ponteiro / virtual | 12,3 / 14,8 / 15,9 us | CHAMA |
| Com estado da instância: record + ponteiro / virtual | 22,7 / 21,6 us | M1 |
| Shell sort de 3500 registros de 17 bytes: ponteiro / virtual | 5,82 / 5,71 s | M2 |
| Achar 1 página entre 700: linear / binária em sequência / binária embaralhada / hash | 2,91 / 2,86 / 0,38 / 0,28 ms | ACHA |

Na ordenação são uns 78 us por comparação, e só uns 22 são da chamada: o resto é
principalmente mover registros e calcular posições.

`GEN` e `INST` são exemplos: ordenação genérica com objetos e com record + `Ctx`.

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
- `testes/vendas.csv`: 20.848 linhas, em UTF-8 com acentos; converter antes de usar no DOS.

## Armadilhas do Turbo Pascal

- Primeiro registro do arquivo é `Seek(f, 0)`.
- `Eof` avisa antes da leitura (no QBasic, depois).
- `Integer` estoura em 32767; cada `New`/`GetMem` vai até 64 KB.
- Objeto com virtuais exige o construtor antes do uso; `{$R+}` nos testes.
- Linha de fonte: até 126 caracteres (erro 11).
- Não copiar instâncias: as cópias dividem o mesmo buffer.
- `var R` sem tipo não é conferido pelo compilador; converter só dentro dos métodos.
- `TVenda(Buf^[i])` não compila (erro 61: tamanhos diferentes); usar `Move` ou parâmetro `var`.

## Plano

Cada etapa termina com um teste que roda sozinho e grava o resultado em texto.

1. Base: unit de testes (pronta), comparação de chaves (pronta), red-black (pronta), dinheiro
2. Arquivo de registros e cache de páginas (testar também com cache de 3 páginas)
3. B+Tree
4. External sort e agregação com red-black (testar também com memória limitada)
5. Reconstrução dos índices
6. Cadastros e telas
7. Vendas
8. Relatórios

## Em aberto

- Venda: quantidade, desconto, cancelamento, forma de pagamento? Controla estoque?
- Volume de itens por mês.
- Acentos: página 850 ou texto sem acento (a 437 não tem ã nem õ).
