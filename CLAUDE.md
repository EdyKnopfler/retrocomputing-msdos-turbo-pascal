# Instruções para o Claude

Sistema de vendas em Turbo Pascal 5.5 para MS-DOS, num PC AT 286 emulado no navegador (PCjs).
Também compila no Linux com o Free Pascal, a partir dos mesmos fontes. O [README.md](README.md)
explica o uso; o [DECISOES.md](DECISOES.md) guarda as decisões, com o motivo de cada uma, as
medições e as armadilhas do Turbo Pascal. Leia o DECISOES.md antes de mudar um módulo.

## Ciclo de trabalho

- O usuário dá o objetivo de cada etapa, os dois planejam, e o Claude implementa.
- Detalhar um item por vez e dar só um resumo dos outros.
- O Claude edita os fontes e gera as imagens de disquete. O usuário roda na página do 286 e
  devolve um disquete ou uma captura de tela.
- Entrega: um disquete só, sempre `testes.img`, com tudo, gerado por
  `ferramentas/disquete.sh testes.img fontes/*.PAS testes/*`. Cada um substitui o anterior.
  Junto, dizer quais testes rodar: o novo e os das units que mudaram.
- O usuário copia o disquete para `C:\BUILD` e compila lá. Os CSVs de vendas (`dados/`) já estão
  em `C:\LOJDADOS`: não mandar de novo nos disquetes de fontes.
- Commit só quando o usuário pedir, normalmente depois de os testes passarem no 286. Mensagens
  curtas, em português sem acentos, como as do histórico.

## Testes

- Um programa `testes/T_*.PAS` por módulo, com a unit `fontes/TESTES.PAS`.
- No 286, com o disquete em B: `testa t_rb` compila e roda todos os casos; `testa t_rb 5` roda
  só o quinto. O resultado também fica em `T_RB.LOG`.
- No Linux: `linux/testa.sh` roda tudo, `linux/testa.sh t_rb 5` um caso só. Os casos que
  desviam a INT 21h (queda de luz simulada) são pulados.
- `ferramentas/roda.js` compila e roda um programa na página offline do 286, sem ninguém
  olhando (Node e Playwright).
- Defeito que um teste deveria pegar: primeiro o teste que reproduz, depois a correção.

## Regras dos fontes

- ASCII puro, fim de linha CRLF, nomes de arquivo 8.3, linhas de até 126 caracteres (erro 11
  do TP). Editar sem perder o CRLF.
- Toda unit começa com `{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}`.
- O que depende do sistema fica em `MAQUINA.PAS` (e `DISCO.PAS`, para o disco).
- Objetos nativos; métodos virtuais só onde o comportamento varia. Estado sempre na instância,
  nunca em variável de unit. Só criar a coleção que uma etapa for usar.
- ROMs, DOS, Turbo Pascal e imagens de HD nunca vão para o repositório.

## Princípios do usuário

- Proteção contra queda de energia só precisa valer no DOS. O Linux é uma curiosidade.
- Recuperar de uma queda guardando o original e recomeçando do zero, nunca retomando do meio.
- Não refinar demais o projeto: melhoria grande vira sugestão registrada no DECISOES.md.
- Registrar no DECISOES.md quem tomou cada decisão, o usuário ou o Claude. Proposta do Claude
  ainda não confirmada vai na seção própria.
