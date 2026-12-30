program T_BPTree;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes da B+Tree. Cria e apaga C:\T_BPT1.TMP e C:\T_BPT2.TMP.
  Paginas pequenas de proposito: poucas chaves ja dao varios niveis. }
{$I-}

uses Maquina, Dos, Testes, Chaves, RBTree, Disco, Cache, Collate, BPTree;

const
  Nome1 = Raiz + 'T_BPT1.TMP';
  Nome2 = Raiz + 'T_BPT2.TMP';

type
  TCh = array[0..1] of Byte;
  TEan = array[1..13] of Char;

var
  A, B: TIndice;
  Semente: LongInt;
  Defeito: string[60];              { usados por Verifica }
  NivelFolha: Integer;
  Contadas, UltimaChave, FolhaAnterior, Nos: LongInt;

{ ---------------- apoio ---------------- }

function Sorteia(N: Word): Word;
begin
  Semente := (Semente * 75 + 74) mod 65537;
  Sorteia := Semente mod N;
end;

procedure Apaga(Nome: string);
var
  F: file;
begin
  Assign(F, Nome);
  Erase(F);
  if IOResult <> 0 then;
end;

procedure Ch(K: Word; var C: TCh);
begin
  C[0] := Hi(K);
  C[1] := Lo(K);
end;

function Poe(var T: TIndice; K: Word): Boolean;      { dado = K * 3 }
var
  C: TCh;
begin
  Ch(K, C);
  Poe := T.Insere(C, LongInt(K) * 3);
end;

function Tira(var T: TIndice; K: Word): Boolean;
var
  C: TCh;
begin
  Ch(K, C);
  Tira := T.Remove(C);
end;

function Tem(var T: TIndice; K: Word): Boolean;      { e com o dado certo }
var
  C: TCh;
  D: LongInt;
begin
  Ch(K, C);
  D := -1;
  Tem := T.Acha(C, D);
  if (D <> -1) and (D <> LongInt(K) * 3) then Confere('dado trocado', False);
end;

{ Cabem Cap chaves de 2 bytes por no }
procedure Cria(var T: TIndice; Nome: string; Cap, Max: Word);
begin
  Apaga(Nome);
  Confere('cria', T.Abre(Nome, 2, 8 + Cap * 6, Max));
end;

procedure Encerra(var T: TIndice; Nome: string);
begin
  Confere('fecha', T.Fecha);
  Apaga(Nome);
end;

{ Confere o no Num e tudo abaixo. Chaves tem que estar em Min <= k < Max }
procedure Percorre(var T: TIndice; Num: LongInt; Nivel: Integer;
                   Min, Max: LongInt);
var
  P: PPagina;
  Q, i: Word;
  K, Lim, Filho, Ant: LongInt;
  C: ^TCh;
  EhFolha: Boolean;
begin
  if Defeito <> '' then Exit;
  P := T.Paginas.Pega(Num);
  if P = nil then
  begin
    Defeito := 'pagina que nao existe';
    Exit;
  end;
  Inc(Nos);
  Q := PNodo(P)^.Qtd;
  if Q > T.Capacidade then Defeito := 'no acima da capacidade';
  EhFolha := PNodo(P)^.Tipo = 1;
  if not EhFolha and (PNodo(P)^.Tipo <> 2) then Defeito := 'tipo de no';
  if not EhFolha and (Q = 0) then Defeito := 'interno sem chave';
  Ant := Min - 1;
  for i := 1 to Q do
  begin
    C := T.Entrada(P, i - 1);
    K := C^[0] * LongInt(256) + C^[1];
    if (K <= Ant) or (K >= Max) then Defeito := 'chave fora de ordem ou faixa';
    Ant := K;
    if EhFolha then
    begin
      Inc(Contadas);
      if T.DadoDe(P, i - 1) <> K * 3 then Defeito := 'dado trocado';
    end;
  end;
  if EhFolha then
  begin
    if NivelFolha = -1 then NivelFolha := Nivel;
    if NivelFolha <> Nivel then Defeito := 'folhas em niveis diferentes';
    if (FolhaAnterior <> 0) and (FolhaAnterior <> Num) then
      Defeito := 'corrente de folhas';
    FolhaAnterior := PNodo(P)^.Extra;
    if FolhaAnterior = 0 then FolhaAnterior := -1;
  end;
  T.Paginas.Solta(P);
  if EhFolha then Exit;

  { solta entre um filho e outro: cache pequeno nao segura a recursao }
  for i := 0 to Q do
  begin
    P := T.Paginas.Pega(Num);
    if i = 0 then
    begin
      Filho := PNodo(P)^.Extra;
      Ant := Min;
    end
    else
    begin
      Filho := T.DadoDe(P, i - 1);
      C := T.Entrada(P, i - 1);
      Ant := C^[0] * LongInt(256) + C^[1];
    end;
    Lim := Max;
    if i < Q then
    begin
      C := T.Entrada(P, i);
      Lim := C^[0] * LongInt(256) + C^[1];
    end;
    T.Paginas.Solta(P);
    Percorre(T, Filho, Nivel + 1, Ant, Lim);
  end;
end;

{ Todas as regras; Qtd = chaves esperadas }
{ Do fim para o comeco: todas, e em ordem }
procedure DeTras(var T: TIndice; Qtd: LongInt);
var
  C: TCursor;
  K, Antes: array[1..255] of Byte;
  D, N: LongInt;
begin
  FillChar(Antes, SizeOf(Antes), 255);
  N := 0;
  while (N <= Qtd) and T.AntesDe(C, Antes) do
  begin
    if not T.Proximo(C, K, D) or (ComparaBytes(K, Antes, T.TamChave) >= 0) then
      Defeito := 'de tras para a frente: ordem';
    Move(K, Antes, SizeOf(K));
    Inc(N);
  end;
  if (Defeito = '') and ((N <> Qtd) or (T.Erro <> 0)) then
    Defeito := 'de tras para a frente: total';
end;

procedure Verifica(var T: TIndice; Onde: string; Qtd: LongInt);
var
  P: PPagina;
  i: Word;
begin
  Defeito := '';
  NivelFolha := -1;
  Contadas := 0;
  FolhaAnterior := 0;
  Nos := 0;
  Percorre(T, T.Raiz, 0, 0, 65536);
  if (Defeito = '') and (FolhaAnterior <> -1) then
    Defeito := 'a ultima folha aponta para outra';
  if (Defeito = '') and (Contadas <> Qtd) then Defeito := 'total de chaves';
  if Defeito = '' then DeTras(T, Qtd);
  for i := 1 to T.Paginas.Ocupadas do
    if T.Paginas.Quadros^[i - 1]^.Presa <> 0 then
      Defeito := 'pagina esquecida presa';
  ConfereTxt(Onde, '', Defeito);
end;

{$IFNDEF FPC}
{ ---- simulacao de queda: as gravacoes do DOS passam a falhar ---- }

var
  Desvio: array[0..39] of Byte;     { rotina no lugar do INT 21h }
  Antigo: Pointer;

{ Deixa passar N gravacoes (funcao 40h) e recusa as seguintes }
procedure ComecaQueda(N: Word);
const
  Codigo: array[0..31] of Byte = (
    $80, $FC, $40,                  {  0 cmp ah,40h           }
    $75, $0D,                       {  3 jne 18               }
    $2E, $83, $3E, 0, 0, 0,         {  5 cmp cs:[Resta],0     }
    $74, $0A,                       { 11 je 23                }
    $2E, $FF, $0E, 0, 0,            { 13 dec cs:[Resta]       }
    $EA, 0, 0, 0, 0,                { 18 jmp far antigo       }
    $B8, $05, $00,                  { 23 mov ax,5             }
    $FB, $F9,                       { 26 sti; stc             }
    $CA, $02, $00,                  { 28 retf 2, com carry    }
    0);
var
  R: Word;
begin
  Move(Codigo, Desvio, SizeOf(Codigo));
  R := Ofs(Desvio) + 36;            { Resta fica no fim do vetor }
  Move(R, Desvio[8], 2);
  Move(R, Desvio[16], 2);
  GetIntVec($21, Antigo);
  Move(Antigo, Desvio[19], 4);
  Move(N, Desvio[36], 2);
  SetIntVec($21, @Desvio);
end;

{ Devolve quantas ainda passariam }
function TerminaQueda: Word;
var
  R: Word;
begin
  SetIntVec($21, Antigo);
  Move(Desvio[36], R, 2);
  TerminaQueda := R;
end;
{$ENDIF}

{ Toda pagina no cache e identica a que esta no disco }
procedure IgualAoDisco(var T: TIndice; Nome: string);
var
  F: file;
  Buf: array[0..63] of Byte;
  i, j, L: Word;
  Ok: Boolean;
begin
  Assign(F, Nome);
  Reset(F, T.Paginas.TamPagina);
  Ok := IOResult = 0;
  for i := 1 to T.Paginas.Ocupadas do
    with T.Paginas.Quadros^[i - 1]^ do
      if Numero >= 0 then
      begin
        Seek(F, Numero);
        BlockRead(F, Buf, 1, L);
        if (IOResult <> 0) or (L <> 1) then Ok := False;
        for j := 0 to T.Paginas.TamPagina - 1 do
          if Buf[j] <> Dados[j] then Ok := False;
      end;
  Close(F);
  if IOResult <> 0 then;
  Confere('memoria igual ao disco', Ok);
end;

{ Todos os nos do caminho mais a esquerda estao cheios, e ha N niveis }
function EsquerdaCheia(var T: TIndice; N: Integer): Boolean;
var
  P: PPagina;
  Num: LongInt;
  Niveis: Integer;
  Cheios, EraFolha: Boolean;
begin
  Num := T.Raiz;
  Niveis := 0;
  Cheios := True;
  repeat
    P := T.Paginas.Pega(Num);
    Inc(Niveis);
    if PNodo(P)^.Qtd < T.Capacidade then Cheios := False;
    EraFolha := PNodo(P)^.Tipo = 1;
    Num := PNodo(P)^.Extra;
    T.Paginas.Solta(P);
  until EraFolha;
  EsquerdaCheia := Cheios and (Niveis = N);
end;

{ Arvore em que a proxima chave (a 5) divide todos os 3 niveis. As chaves
  sao multiplos de 10, de Menor em diante; devolve quantas sao }
function PreparaCascata(var Menor: Word): Integer;
var
  K: Word;
begin
  Cria(A, Nome1, 3, 8);
  A.Paginas.Sincrono := False;
  K := 1000;
  while (K > 10) and not EsquerdaCheia(A, 3) do
  begin
    Confere('prepara', Poe(A, K));
    Dec(K, 10);
  end;
  Confere('conseguiu encher', K > 10);
  A.Paginas.Sincrono := True;
  Confere('sincroniza', A.Paginas.Sincroniza);
  Menor := K + 10;
  PreparaCascata := (1000 - K) div 10;
end;

{$F+}
{ ---------------- casos ---------------- }

procedure CriaEReabre;
var
  F: file;
  Lixo: array[0..99] of Byte;
begin
  Cria(A, Nome1, 5, 8);
  Verifica(A, 'vazio', 0);
  Confere('nao acha', not Tem(A, 1));
  ConfereInt('sem erro', 0, A.Erro);
  Confere('nao remove', not Tira(A, 1));
  Confere('insere', Poe(A, 7));
  Confere('fecha', A.Fecha);
  Confere('reabre', A.Abre(Nome1, 2, 38, 8));
  Confere('a chave ficou', Tem(A, 7));
  Confere('nao danificado', not A.Danificado);
  Confere('fecha', A.Fecha);
  Confere('outra chave: recusa', not A.Abre(Nome1, 3, 38, 8));
  ConfereInt('erro', ErOutroFormato, A.Erro);
  Confere('outra pagina: recusa', not A.Abre(Nome1, 2, 44, 8));
  Confere('no pequeno demais', not A.Abre(Nome1, 13, 40, 8));
  FillChar(Lixo, 100, 65);
  Assign(F, Nome1);
  Rewrite(F, 100);
  BlockWrite(F, Lixo, 1);
  Close(F);
  Confere('nao e indice: recusa', not A.Abre(Nome1, 2, 38, 8));
  { queda logo depois de criar }
  FillChar(Lixo, 100, 0);
  Rewrite(F, 38);
  BlockWrite(F, Lixo, 1);
  Close(F);
  Confere('so uma pagina zerada: recomeca', A.Abre(Nome1, 2, 38, 8));
  Confere('e funciona', Poe(A, 1));
  Verifica(A, 'recomecado', 1);
  Encerra(A, Nome1);
end;

procedure Repetida;
var
  i: Integer;
begin
  Cria(A, Nome1, 3, 8);
  for i := 1 to 12 do Confere('insere', Poe(A, i));
  for i := 1 to 12 do
  begin
    Confere('repetida recusada', not Poe(A, i));
    ConfereInt('erro', ErChaveRepetida, A.Erro);
  end;
  Verifica(A, 'nada mudou', 12);
  Encerra(A, Nome1);
end;

{ Todas as 120 ordens de inserir 5, com nos de 3 }
procedure Permutacoes;
var
  V: array[1..5] of Word;
  i: Integer;

  procedure Permuta(K: Integer);
  var
    j: Integer;
    X: Word;
  begin
    if K = 6 then
    begin
      Confere('zera', A.ComecaLote(True));
      for j := 1 to 5 do Confere('insere', Poe(A, V[j]));
      Verifica(A, 'permutacao', 5);
    end
    else
      for j := K to 5 do
      begin
        X := V[K]; V[K] := V[j]; V[j] := X;
        Permuta(K + 1);
        X := V[K]; V[K] := V[j]; V[j] := X;
      end;
  end;

begin
  Cria(A, Nome1, 3, 8);
  for i := 1 to 5 do V[i] := i;
  Permuta(1);
  Confere('termina', A.TerminaLote);
  Encerra(A, Nome1);
end;

{ Crescente, decrescente e pelas pontas }
procedure EmSequencia;
var
  Ordem, i, K: Integer;
  S, T: string[10];
begin
  Cria(A, Nome1, 5, 8);
  for Ordem := 0 to 2 do
  begin
    Confere('zera', A.ComecaLote(True));
    for i := 1 to 300 do
    begin
      case Ordem of
        0: K := i;
        1: K := 301 - i;
        2: if Odd(i) then K := (i + 1) div 2 else K := 301 - i div 2;
      end;
      Confere('insere', Poe(A, K));
      if i mod 60 = 0 then Verifica(A, 'crescendo', i);
    end;
    Str(Nos, S);
    Str(NivelFolha + 1, T);
    Nota('300 chaves, nos de 5: ' + S + ' nos, ' + T + ' niveis');
    { em ordem crescente as folhas ficam cheias: 60 + internos }
    if Ordem = 0 then Confere('compacta', Nos < 80);
  end;
  Confere('termina', A.TerminaLote);
  Encerra(A, Nome1);
end;

procedure LeituraEmOrdem;
var
  C: TCursor;
  K: TCh;
  D: LongInt;
  i: Integer;

  procedure Espera(Onde: string; V: Integer);        { -1 = fim }
  begin
    if A.Proximo(C, K, D) then ConfereInt(Onde, V, D div 3)
    else ConfereInt(Onde, V, -1);
  end;

begin
  Cria(A, Nome1, 4, 6);
  Confere('inicio do vazio', A.Inicio(C));
  Espera('vazio', -1);
  A.Paginas.Sincrono := False;
  for i := 0 to 99 do Confere('insere', Poe(A, (i * 37 mod 100) * 2 + 10));
  Confere('inicio', A.Inicio(C));
  for i := 0 to 99 do Espera('em ordem', i * 2 + 10);
  Espera('fim', -1);
  Espera('continua no fim', -1);
  ConfereInt('sem erro', 0, A.Erro);

  Ch(50, K);
  Confere('de uma que existe', A.APartirDe(C, K));
  Espera('ela mesma', 50);
  Espera('a seguinte', 52);
  Ch(61, K);
  Confere('de uma que nao existe', A.APartirDe(C, K));
  Espera('a proxima maior', 62);
  Ch(0, K);
  Confere('antes de todas', A.APartirDe(C, K));
  Espera('a primeira', 10);
  Ch(9000, K);
  Confere('depois de todas', A.APartirDe(C, K));
  Espera('nada', -1);

  { esvazia folhas no meio: a leitura pula }
  for i := 20 to 80 do Confere('remove', Tira(A, i * 2 + 10));
  Ch(48, K);
  Confere('antes do buraco', A.APartirDe(C, K));
  Espera('ultima antes', 48);
  Espera('primeira depois', 172);
  Verifica(A, 'com folhas vazias', 39);
  Encerra(A, Nome1);
end;

procedure RemoveEReusa;
var
  Volta, i: Integer;
  Tam: LongInt;
begin
  Cria(A, Nome1, 4, 6);
  A.Paginas.Sincrono := False;
  for i := 1 to 100 do Confere('insere', Poe(A, i * 37 mod 101));
  Tam := A.Paginas.NumPaginas;
  for Volta := 1 to 3 do
  begin
    for i := 1 to 100 do
    begin
      Confere('remove', Tira(A, i * Volta mod 101));
      Confere('sumiu', not Tem(A, i * Volta mod 101));
      Confere('nao remove de novo', not Tira(A, i * Volta mod 101));
      if i mod 10 = 0 then Verifica(A, 'esvaziando', 100 - i);
    end;
    for i := 1 to 100 do Confere('insere de novo', Poe(A, i));
    Verifica(A, 'cheia de novo', 100);
  end;
  Confere('reusa folhas vazias', A.Paginas.NumPaginas < Tam * 2);
  Encerra(A, Nome1);
end;

procedure CorrigeChave;
var
  C: TCh;
  D: LongInt;
begin
  Cria(A, Nome1, 5, 6);
  Ch(1234, C);
  Confere('errada', A.Insere(C, 55));
  Confere('acha o registro', A.Acha(C, D));
  Confere('tira a errada', A.Remove(C));
  Ch(4321, C);
  Confere('poe a certa', A.Insere(C, D));
  D := 0;
  Confere('acha pela certa', A.Acha(C, D));
  ConfereInt('mesmo registro', 55, D);
  Ch(1234, C);
  Confere('a errada nao existe', not A.Acha(C, D));
  Encerra(A, Nome1);
end;

{ Operacoes sorteadas contra um vetor, com o menor cache possivel }
procedure Sorteio;
var
  V: array[0..299] of Boolean;
  i, K, Total: Integer;
begin
  Cria(A, Nome1, 4, MinPaginasIndice);
  A.Paginas.Sincrono := False;
  Semente := 9;
  Total := 0;
  for K := 0 to 299 do V[K] := False;
  for i := 1 to 1000 do
  begin
    K := Sorteia(300);
    if (Sorteia(3) = 0) = ((i div 250) mod 2 = 0) then
    begin
      Confere('remove', Tira(A, K) = V[K]);
      if V[K] then Dec(Total);
      V[K] := False;
    end
    else
    begin
      Confere('insere', Poe(A, K) = not V[K]);
      if not V[K] then Inc(Total);
      V[K] := True;
    end;
    K := Sorteia(300);
    Confere('acha', Tem(A, K) = V[K]);
    if i mod 200 = 0 then Verifica(A, 'sorteio', Total);
  end;
  Encerra(A, Nome1);
end;

{ Sem fechar, outra instancia ja ve tudo }
procedure JaEstaNoDisco;
var
  i: Integer;
begin
  Cria(A, Nome1, 3, 8);
  for i := 1 to 40 do
  begin
    Confere('insere', Poe(A, i * 7 mod 41));
    if i mod 4 = 0 then
    begin
      Confere('outra abre', B.Abre(Nome1, 2, 26, 8));
      Confere('sem marca de queda', not B.Danificado);
      Verifica(B, 'pela outra', i);
      Confere('outra fecha', B.Fecha);
    end;
  end;
  Encerra(A, Nome1);
end;

{ Uma insercao que divide ate a raiz, interrompida em cada gravacao }
{$IFDEF FPC}
procedure QuedaNoMeio;
begin
  Nota('pulado: a queda simulada so existe no DOS');
end;
{$ELSE}
procedure QuedaNoMeio;
var
  N, Passou, Intactas, Marcadas, i, Base: Integer;
  Menor: Word;
  Ok, Inseriu: Boolean;
  S, T: string[10];
begin
  N := 0;
  Intactas := 0;
  Marcadas := 0;
  repeat
    Base := PreparaCascata(Menor);
    ComecaQueda(N);
    Inseriu := Poe(A, 5);
    Passou := TerminaQueda;
    { a maquina morre: so vale o que esta no disco }
    if A.Paginas.Fecha then;
    Confere('reabre', A.Abre(Nome1, 2, 26, 8));
    if Inseriu then
    begin
      Confere('completa, sem marca', not A.Danificado);
      Verifica(A, 'completa', Base + 1);
    end
    else if A.Danificado then
    begin
      Inc(Marcadas);
      Confere('nao deixa inserir', not Poe(A, 1000));
      ConfereInt('erro', ErPrecisaReindexar, A.Erro);
      Confere('nem remover', not Tira(A, Menor));
      { reindexar conserta }
      Confere('refaz', A.ComecaLote(True));
      for i := 1 to Base do Confere('reinsere', Poe(A, Menor + (i - 1) * 10));
      Confere('termina', A.TerminaLote);
      Verifica(A, 'reindexada', Base);
      Confere('fecha', A.Fecha);
      Confere('abre de novo', A.Abre(Nome1, 2, 26, 8));
      Confere('marca saiu', not A.Danificado);
    end
    else
    begin
      Inc(Intactas);
      Verifica(A, 'sem marca tem que estar inteira', Base);
      Confere('e aceita a insercao', Poe(A, 5));
      Verifica(A, 'agora sim', Base + 1);
    end;
    Encerra(A, Nome1);
    Inc(N);
  until Inseriu or (N > 40);
  Confere('uma hora completa', Inseriu);
  ConfereInt('gravacoes de uma divisao em 3 niveis', 13, N - 1);
  Confere('houve queda com marca', Marcadas > 0);
  Confere('e queda antes da marca', Intactas > 0);
  Str(Intactas, S);
  Str(Marcadas, T);
  Nota('quedas: ' + S + ' sem estrago, ' + T + ' marcadas e refeitas');
end;
{$ENDIF}

{ Sem reabrir: quem continua com o indice aberto tambem fica sabendo }
{$IFDEF FPC}
procedure FalhaSemSair;
begin
  Nota('pulado: a queda simulada so existe no DOS');
end;
{$ELSE}
procedure FalhaSemSair;
var
  i, N, Base: Integer;
  Menor: Word;
  Inseriu: Boolean;
begin
  N := 0;
  repeat
    Base := PreparaCascata(Menor);
    ComecaQueda(N);
    Inseriu := Poe(A, 5);
    if TerminaQueda = 0 then;
    if Inseriu then Verifica(A, 'completa', Base + 1)
    else
    begin
      Confere('erro informado', A.Erro <> 0);
      IgualAoDisco(A, Nome1);
      Confere('busca continua possivel', Tem(A, 1000) or A.Danificado);
      IgualAoDisco(A, Nome1);
      for i := 1 to A.Paginas.Ocupadas do
        ConfereInt('nada preso', 0, A.Paginas.Quadros^[i - 1]^.Presa);
      if not A.Danificado then
      begin
        Verifica(A, 'nada mudou', Base);
        Confere('tenta de novo', Poe(A, 5));
        Verifica(A, 'e consegue', Base + 1);
      end
      else Confere('recusa ate reindexar', not Poe(A, 7777));
    end;
    Encerra(A, Nome1);
    Inc(N);
  until Inseriu or (N > 40);
  Confere('uma hora completa', Inseriu);
end;
{$ENDIF}

procedure Lote;
var
  i: Integer;
begin
  Cria(A, Nome1, 5, 8);
  for i := 1 to 20 do Confere('antes', Poe(A, i));
  Confere('comeca sem zerar', A.ComecaLote(False));
  for i := 21 to 60 do Confere('no lote', Poe(A, i));
  { queda antes de terminar }
  if A.Paginas.Fecha then;
  Confere('reabre', A.Abre(Nome1, 2, 38, 8));
  Confere('lote interrompido fica marcado', A.Danificado);
  Confere('sem zerar nao aceita', not A.ComecaLote(False));
  Confere('zerando aceita', A.ComecaLote(True));
  Verifica(A, 'zerado', 0);
  ConfereInt('arquivo encolheu', 2, A.Paginas.NumPaginas);
  for i := 1 to 60 do Confere('refaz', Poe(A, i));
  Confere('termina', A.TerminaLote);
  Confere('volta a esperar o disco', A.Paginas.Sincrono);
  Confere('fecha', A.Fecha);
  Confere('reabre', A.Abre(Nome1, 2, 38, 8));
  Confere('sem marca', not A.Danificado);
  Verifica(A, 'refeito', 60);
  Encerra(A, Nome1);
end;

procedure DoisIndices;
var
  i: Integer;
  Cpf: array[1..11] of Char;
  Ean: TEan;
  S: string[13];
  D: LongInt;
begin
  Apaga(Nome1);
  Apaga(Nome2);
  Confere('CPF', A.Abre(Nome1, 11, 512, 8));
  Confere('EAN', B.Abre(Nome2, 13, 512, 8));
  ConfereInt('33 CPFs por pagina', 33, A.Capacidade);
  ConfereInt('29 EANs por pagina', 29, B.Capacidade);
  A.Paginas.Sincrono := False;
  B.Paginas.Sincrono := False;
  for i := 1 to 150 do
  begin
    Str(10000000000.0 + (LongInt(i) * 77 mod 151) * 1000.0:11:0, S);
    Move(S[1], Cpf, 11);
    Confere('poe CPF', A.Insere(Cpf, i));
    { Real nao tem 13 digitos: so o final vem de numero }
    Str(1000 + LongInt(i) * 55 mod 151, S);
    S := '789100000' + S;
    Move(S[1], Ean, 13);
    Confere('poe EAN', B.Insere(Ean, -i));
  end;
  for i := 1 to 150 do
  begin
    Str(10000000000.0 + (LongInt(i) * 77 mod 151) * 1000.0:11:0, S);
    Move(S[1], Cpf, 11);
    Confere('acha CPF', A.Acha(Cpf, D));
    ConfereInt('dado', i, D);
    { Real nao tem 13 digitos: so o final vem de numero }
    Str(1000 + LongInt(i) * 55 mod 151, S);
    S := '789100000' + S;
    Move(S[1], Ean, 13);
    Confere('acha EAN', B.Acha(Ean, D));
    ConfereInt('dado', -i, D);
  end;
  Encerra(A, Nome1);
  Encerra(B, Nome2);
end;

{ 300 registros espalhados em 6 chaves: cada chave ocupa varias folhas }
procedure ChavesRepetidas;
var
  R: TIndiceRepetido;
  C: TCursor;
  K, X: TCh;
  D: LongInt;
  i, j, Antes: Integer;
  Col: TCollate;
begin
  Apaga(Nome1);
  Confere('abre', R.Abre(Nome1, 2, 48, 8));          { nos de 4 }
  R.Paginas.Sincrono := False;
  for i := 0 to 299 do
  begin
    j := i * 7 mod 300;
    Ch(j mod 6 * 10, K);
    Confere('insere', R.Insere(K, j));
  end;
  Ch(20, K);
  Confere('mesmo par: recusa', not R.Insere(K, 2));
  ConfereInt('erro', ErChaveRepetida, R.Erro);

  for j := 0 to 5 do
  begin
    Ch(j * 10, K);
    Confere('procura', R.APartirDe(C, K));
    for i := 0 to 49 do
    begin
      D := -1;
      Confere('mais uma igual', R.ProximoIgual(C, K, D));
      ConfereInt('em ordem de dado', i * 6 + j, D);
    end;
    Confere('acabaram as iguais', not R.ProximoIgual(C, K, D));
  end;
  Ch(25, K);
  Confere('nao existe', not R.Acha(K, D));
  ConfereInt('sem erro', 0, R.Erro);

  { tira uma, e as irmas ficam }
  Ch(20, K);
  Confere('acha', R.Acha(K, D));
  ConfereInt('a primeira', 2, D);
  Confere('remove so ela', R.Remove(K, 2));
  Confere('de novo nao', not R.Remove(K, 2));
  Confere('acha a irma', R.Acha(K, D));
  ConfereInt('a seguinte', 8, D);

  Confere('fecha', R.Fecha);
  Confere('como indice sem repeticao: recusa', not A.Abre(Nome1, 2, 48, 8));
  Confere('reabre', R.Abre(Nome1, 2, 48, 8));
  Confere('inicio', R.Inicio(C));
  i := 0;
  Antes := 0;
  while R.Proximo(C, X, D) do
  begin
    Inc(i);
    Confere('em ordem de chave', X[1] >= Antes);
    Antes := X[1];
    ConfereInt('chave e dado combinam', D mod 6 * 10, X[1]);
  end;
  ConfereInt('todas', 299, i);
  Confere('fecha', R.Fecha);
  Apaga(Nome1);

  { com collate, 'ab', 'AB' e 'aB' sao a mesma chave }
  Col.Maiusculas;
  Confere('abre', R.Abre(Nome1, 2, 48, 8));
  R.Collate := @Col;
  X[0] := Ord('a'); X[1] := Ord('b');
  Confere('ab', R.Insere(X, 1));
  X[0] := Ord('A'); X[1] := Ord('B');
  Confere('AB', R.Insere(X, 2));
  X[0] := Ord('a');
  Confere('aB', R.Insere(X, 3));
  Confere('procura', R.APartirDe(C, X));
  for i := 1 to 3 do
  begin
    Confere('igual', R.ProximoIgual(C, X, D));
    ConfereInt('dado', i, D);
  end;
  Confere('acabaram', not R.ProximoIgual(C, X, D));
  Confere('chave de quem chamou nao muda', X[0] = Ord('a'));
  Confere('remove', R.Remove(X, 2));
  Confere('fecha', R.Fecha);
  Apaga(Nome1);
end;

procedure Tempos;
const
  N = 2000;
var
  i: Integer;
  E: TEan;
  S: string[13];
  D, T: LongInt;

  function Agora: LongInt;
  begin
    Agora := Tiques;
  end;

  procedure Diz(M: string; Qtd: Integer);
  var
    X: string[12];
  begin
    Str((Agora - T) * 54.9254 / Qtd:0:2, X);
    Nota(M + ': ' + X + ' ms');
  end;

  procedure Monta(K: LongInt);
  begin
    Str(K:7, S);
    S := '789100' + S;
    for K := 7 to 13 do if S[K] = ' ' then S[K] := '0';
    Move(S[1], E, 13);
  end;

begin
  Apaga(Nome1);
  Confere('abre', A.Abre(Nome1, 13, 512, 32));
  Confere('lote', A.ComecaLote(True));
  T := Agora;
  for i := 1 to N do
  begin
    Monta(LongInt(i) * 777 mod 2003);
    if not A.Insere(E, i) then Confere('insere', False);
  end;
  Confere('termina', A.TerminaLote);
  Diz('inserir em lote, espalhado', N);
  A.Paginas.ZeraEstatisticas;
  T := Agora;
  for i := 1 to 1000 do
  begin
    Monta(LongInt(i) * 777 mod 2003);
    if not A.Acha(E, D) then Confere('acha', False);
  end;
  Diz('buscar entre 2000, cache de 32', 1000);
  T := Agora;
  for i := 1 to 50 do
  begin
    Monta(5000 + i);
    if not A.Insere(E, i) then Confere('insere', False);
  end;
  Diz('inserir esperando o disco', 50);
  Encerra(A, Nome1);
end;
{$F-}

begin
  Inicio('T_BPTREE');
  Caso('cria, reabre e recusa', CriaEReabre);
  Caso('chave repetida', Repetida);
  Caso('todas as ordens de inserir 5', Permutacoes);
  Caso('300 em sequencia', EmSequencia);
  Caso('leitura em ordem', LeituraEmOrdem);
  Caso('remove e reaproveita', RemoveEReusa);
  Caso('corrige chave digitada errada', CorrigeChave);
  Caso('sorteio contra um vetor', Sorteio);
  Caso('ja esta no disco', JaEstaNoDisco);
  Caso('queda de luz no meio', QuedaNoMeio);
  Caso('falha sem sair do programa', FalhaSemSair);
  Caso('lote e reindexacao', Lote);
  Caso('CPF e EAN ao mesmo tempo', DoisIndices);
  Caso('chaves repetidas', ChavesRepetidas);
  Caso('tempos', Tempos);
  Fim;
end.
