program T_RB;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes da arvore red-black. T_RB roda todos os casos; T_RB 5, so o quinto. }

uses Maquina, Testes, RBTree;

type
  TCh = array[0..1] of Byte;        { numero com o byte alto primeiro }
  PCh = ^TCh;
  PLong = ^LongInt;

var
  A, B: TArvore;
  Semente: LongInt;
  Anterior: LongInt;                { usados por Verifica }
  Contados: LongInt;
  Defeito: string[60];

{ ---------------- apoio ---------------- }

function Sorteia(N: Word): Word;    { 0..N-1, sempre a mesma sequencia }
begin
  Semente := (Semente * 75 + 74) mod 65537;
  Sorteia := Semente mod N;
end;

procedure Ch(K: Word; var C: TCh);
begin
  C[0] := Hi(K);
  C[1] := Lo(K);
end;

function Num(N: PNo; var T: TArvore): Word;
var
  P: PCh;
begin
  P := T.ChaveDe(N);
  Num := P^[0] * Word(256) + P^[1];
end;

function Poe(var T: TArvore; K: Word; V: LongInt): Boolean;
var
  C: TCh;
  P: PLong;
  Criou: Boolean;
begin
  Ch(K, C);
  P := T.Insere(C, Criou);
  if P <> nil then P^ := V;
  Poe := Criou;
end;

function Tira(var T: TArvore; K: Word): Boolean;
var
  C: TCh;
begin
  Ch(K, C);
  Tira := T.Remove(C);
end;

function Pega(var T: TArvore; K: Word): LongInt;     { -1 = nao existe }
var
  C: TCh;
  P: PLong;
begin
  Ch(K, C);
  P := T.Acha(C);
  if P = nil then Pega := -1 else Pega := P^;
end;

{ Percorre a subarvore e devolve quantos pretos ha ate os nil }
function Pretos(var T: TArvore; N, Pai: PNo): Integer;
var
  E, D: Integer;
begin
  Pretos := 0;
  if N = nil then Exit;
  if N^.Pai <> Pai then Defeito := 'ponteiro para o pai errado';
  if N^.Vermelho and (Pai <> nil) then
    if Pai^.Vermelho then Defeito := 'vermelho com filho vermelho';
  E := Pretos(T, N^.Esq, N);
  if Num(N, T) <= Anterior then Defeito := 'fora de ordem';
  Anterior := Num(N, T);
  Inc(Contados);
  D := Pretos(T, N^.Dir, N);
  if E <> D then Defeito := 'caminhos com numero diferente de pretos';
  if not N^.Vermelho then Inc(E);
  Pretos := E;
end;

{ Confere todas as regras da arvore }
procedure Verifica(var T: TArvore; Onde: string);
begin
  Defeito := '';
  Anterior := -1;
  Contados := 0;
  if T.Raiz <> nil then
    if T.Raiz^.Vermelho then Defeito := 'raiz vermelha';
  if Pretos(T, T.Raiz, nil) = 0 then;      { so pelo Defeito }
  if Contados <> T.Qtd then Defeito := 'Qtd nao bate com os nos';
  ConfereTxt(Onde, '', Defeito);
end;

function Altura(N: PNo): Integer;
var
  E, D: Integer;
begin
  if N = nil then Altura := 0
  else
  begin
    E := Altura(N^.Esq);
    D := Altura(N^.Dir);
    if D > E then E := D;
    Altura := E + 1;
  end;
end;

{ Ordem de insercao: 0 crescente, 1 decrescente, 2 alternando as pontas }
function Posicao(Ordem, i, N: Integer): Integer;
begin
  case Ordem of
    0: Posicao := i;
    1: Posicao := N + 1 - i;
    2: if Odd(i) then Posicao := (i + 1) div 2 else Posicao := N + 1 - i div 2;
  end;
end;

{$F+}

{ ---------------- casos ---------------- }

procedure Vazia;
begin
  A.Inicia(2, 4);
  Verifica(A, 'vazia');
  ConfereInt('Qtd', 0, A.Qtd);
  ConfereInt('Acha', -1, Pega(A, 1));
  Confere('Remove devolve False', not Tira(A, 1));
  Confere('Primeiro devolve nil', A.Primeiro = nil);
  A.Esvazia;
  Verifica(A, 'Esvazia sem nada');
end;

procedure UmNo;
begin
  A.Inicia(2, 4);
  Confere('insere', Poe(A, 7, 70));
  Verifica(A, 'com um no');
  ConfereInt('acha', 70, Pega(A, 7));
  ConfereInt('nao acha menor', -1, Pega(A, 6));
  ConfereInt('nao acha maior', -1, Pega(A, 8));
  Confere('proximo do unico', A.Proximo(A.Primeiro) = nil);
  Confere('nao remove outro', not Tira(A, 8));
  Confere('remove', Tira(A, 7));
  Verifica(A, 'vazia de novo');
  Confere('raiz nil', A.Raiz = nil);
  Confere('nao remove duas vezes', not Tira(A, 7));
  A.Esvazia;
end;

procedure Repetida;
var
  C: TCh;
  P, Q: PLong;
  Criou: Boolean;
begin
  A.Inicia(2, 4);
  Ch(5, C);
  P := A.Insere(C, Criou);
  Confere('primeira vez cria', Criou);
  ConfereInt('valor nasce zerado', 0, P^);
  Inc(P^, 10);
  Q := A.Insere(C, Criou);
  Confere('segunda vez nao cria', not Criou);
  Confere('mesmo endereco', P = Q);
  Inc(Q^, 5);                       { o uso no agrupamento: soma no no }
  ConfereInt('valor acumulado', 15, Pega(A, 5));
  ConfereInt('Qtd', 1, A.Qtd);
  { no reaproveitado tambem precisa nascer zerado }
  Confere('remove', A.Remove(C));
  Ch(6, C);
  P := A.Insere(C, Criou);
  ConfereInt('zerado ao reaproveitar', 0, P^);
  A.Esvazia;
end;

{ Todas as 720 ordens de inserir 6 chaves }
procedure Permutacoes;
var
  V: array[1..6] of Word;
  i: Integer;

  procedure Permuta(K: Integer);
  var
    j: Integer;
    X: Word;
  begin
    if K = 7 then
    begin
      A.Esvazia;
      for j := 1 to 6 do Confere('insere', Poe(A, V[j], V[j]));
      Verifica(A, 'permutacao');
    end
    else
      for j := K to 6 do
      begin
        X := V[K]; V[K] := V[j]; V[j] := X;
        Permuta(K + 1);
        X := V[K]; V[K] := V[j]; V[j] := X;
      end;
  end;

begin
  A.Inicia(2, 4);
  for i := 1 to 6 do V[i] := i;
  Permuta(1);
  A.Esvazia;
end;

{ Arvores de 1 a 14 nos, em 3 ordens: remove cada um dos nos possiveis }
procedure RemoveCadaUm;
var
  Ordem, N, K, i: Integer;
begin
  A.Inicia(2, 4);
  for Ordem := 0 to 2 do
    for N := 1 to 14 do
      for K := 1 to N do
      begin
        A.Esvazia;
        for i := 1 to N do if Poe(A, Posicao(Ordem, i, N), i) then;
        Confere('remove', Tira(A, K));
        Verifica(A, 'apos remover');
        ConfereInt('sumiu', -1, Pega(A, K));
      end;
  A.Esvazia;
end;

{ Insere 60 e remove ate esvaziar, conferindo a cada passo }
procedure RemoveTudo;
var
  OI, OD, i: Integer;
begin
  A.Inicia(2, 4);
  for OI := 0 to 2 do
    for OD := 0 to 2 do
    begin
      for i := 1 to 60 do if Poe(A, Posicao(OI, i, 60), i) then;
      Verifica(A, 'cheia');
      for i := 1 to 60 do
      begin
        Confere('remove', Tira(A, Posicao(OD, i, 60)));
        Verifica(A, 'esvaziando');
      end;
      Confere('acabou vazia', A.Raiz = nil);
    end;
  A.Esvazia;
end;

{ A ordem que degenera a arvore binaria simples }
procedure EmSequencia;
var
  Ordem, i, H: Integer;
  S: string[10];
begin
  A.Inicia(2, 4);
  for Ordem := 0 to 2 do
  begin
    A.Esvazia;
    for i := 1 to 2000 do if Poe(A, Posicao(Ordem, i, 2000), i) then;
    Verifica(A, '2000 nos');
    H := Altura(A.Raiz);
    Confere('altura ate 2*log2(n+1) = 21', H <= 21);
    Str(H, S);
    Nota('altura com 2000 nos: ' + S);
  end;
  A.Esvazia;
end;

procedure EmOrdem;
var
  i: Integer;
  N: PNo;
begin
  A.Inicia(2, 4);
  for i := 0 to 499 do if Poe(A, (LongInt(i) * 37 mod 500) * 2, i) then;
  N := A.Primeiro;
  for i := 0 to 499 do
    if N = nil then Confere('acabou antes', False)
    else
    begin
      ConfereInt('ordem', i * 2, Num(N, A));
      ConfereInt('valor pelo no', Pega(A, i * 2), PLong(A.ValorDe(N))^);
      N := A.Proximo(N);
    end;
  Confere('acabou no fim', N = nil);
  for i := 0 to 499 do ConfereInt('impar nao existe', -1, Pega(A, i * 2 + 1));
  A.Esvazia;
end;

{ O cache guarda ponteiros para dentro dos nos: nao podem mudar de lugar }
procedure EnderecoFixo;
var
  P: array[0..99] of Pointer;
  C: TCh;
  i: Integer;
  Criou: Boolean;
begin
  A.Inicia(2, 4);
  for i := 0 to 99 do
  begin
    Ch(i, C);
    P[i] := A.Insere(C, Criou);
    PLong(P[i])^ := i * 3;
  end;
  for i := 0 to 99 do if i mod 3 <> 0 then Confere('remove', Tira(A, i));
  for i := 0 to 33 do
  begin
    Ch(i * 3, C);
    Confere('mesmo endereco', A.Acha(C) = P[i * 3]);
    ConfereInt('valor intacto', i * 9, PLong(P[i * 3])^);
  end;
  A.Esvazia;
end;

{ Operacoes sorteadas, comparadas com um vetor simples }
procedure ContraVetor;
var
  V: array[0..63] of LongInt;       { -1 = nao existe }
  i, K, Total: Integer;
  N: PNo;
begin
  A.Inicia(2, 4);
  Semente := 7;
  Total := 0;
  for K := 0 to 63 do V[K] := -1;
  for i := 1 to 1500 do
  begin
    K := Sorteia(64);
    if (Sorteia(3) = 0) = ((i div 300) mod 2 = 0) then
    begin
      Confere('remove', Tira(A, K) = (V[K] >= 0));
      if V[K] >= 0 then Dec(Total);
      V[K] := -1;
    end
    else
    begin
      Confere('insere', Poe(A, K, i) = (V[K] < 0));
      if V[K] < 0 then Inc(Total);
      V[K] := i;
    end;
    ConfereInt('Qtd', Total, A.Qtd);
    Verifica(A, 'regras');
    K := Sorteia(64);
    ConfereInt('acha', V[K], Pega(A, K));
  end;
  N := A.Primeiro;
  for K := 0 to 63 do
    if V[K] >= 0 then
    begin
      ConfereInt('conteudo final', K, Num(N, A));
      N := A.Proximo(N);
    end;
  Confere('nada a mais', N = nil);
  A.Esvazia;
end;

{ As somas foram calculadas com a java.util.TreeMap nas mesmas operacoes }
procedure ContraTreeMap;
var
  i, K: Word;
  R: Boolean;
  Soma: LongInt;
  N: PNo;
begin
  A.Inicia(2, 4);
  Semente := 42;
  Soma := 0;
  for i := 1 to 6000 do
  begin
    K := Sorteia(300);
    if (Sorteia(3) = 0) = ((i div 1000) mod 2 = 0) then R := Tira(A, K)
    else R := Poe(A, K, i);
    Soma := (Soma * 31 + Ord(R)) mod 65521;
    if i mod 100 = 0 then
    begin
      N := A.Primeiro;
      while N <> nil do
      begin
        Soma := (Soma * 31 + Num(N, A)) mod 65521;
        Soma := (Soma * 31 + PLong(A.ValorDe(N))^) mod 65521;
        N := A.Proximo(N);
      end;
    end;
  end;
  ConfereInt('quantidade final', 103, A.Qtd);
  ConfereInt('soma de controle', 57826, Soma);
  A.Esvazia;
end;

procedure Limite;
var
  i: Integer;
  C: TCh;
  Criou: Boolean;
begin
  A.Inicia(2, 4);
  A.MaxNos := 10;
  for i := 1 to 10 do Confere('cabe', Poe(A, i, i));
  Ch(11, C);
  Confere('11o devolve nil', A.Insere(C, Criou) = nil);
  Confere('e nao diz que criou', not Criou);
  Verifica(A, 'intacta quando cheia');
  ConfereInt('Qtd', 10, A.Qtd);
  Ch(5, C);
  Confere('repetida ainda funciona cheia', A.Insere(C, Criou) <> nil);
  Confere('remove abre vaga', Tira(A, 3));
  Confere('a vaga serve', Poe(A, 11, 11));
  Verifica(A, 'apos trocar');
  A.Esvazia;
  ConfereInt('Esvazia mantem o limite', 10, A.MaxNos);
end;

{ Nos removidos sao reaproveitados e Esvazia devolve tudo }
procedure Memoria;
var
  Antes, Cheia: LongInt;
  i: Integer;
begin
  A.Inicia(2, 4);
  Antes := MemAvail;
  for i := 1 to 100 do if Poe(A, i, i) then;
  Cheia := MemAvail;
  for i := 101 to 3000 do
  begin
    if not Tira(A, i - 100) then Confere('remove', False);
    if not Poe(A, i, i) then Confere('insere', False);
  end;
  ConfereInt('trocar nao gasta memoria', Cheia, MemAvail);
  Verifica(A, 'apos 2900 trocas');
  A.Esvazia;
  ConfereInt('Esvazia devolve tudo', Antes, MemAvail);
  Verifica(A, 'vazia');
  Confere('serve de novo', Poe(A, 1, 1));
  A.Esvazia;
end;

{ Enche a memoria de verdade. Nos grandes, para ser rapido }
procedure MemoriaCheia;
var
  Antes: LongInt;
  i: Word;
  C: TCh;
  Criou: Boolean;
begin
  A.Inicia(2, 2000);
  Antes := MemAvail;
  i := 0;
  repeat
    Inc(i);
    Ch(i, C);
  until (A.Insere(C, Criou) = nil) or (i = 1000);
  Confere('a memoria acabou', i < 1000);
  Confere('nao diz que criou', not Criou);
  ConfereInt('Qtd', i - 1, A.Qtd);
  Verifica(A, 'intacta sem memoria');
  Ch(1, C);
  Confere('remove', A.Remove(C));
  Ch(i, C);
  Confere('a vaga serve', A.Insere(C, Criou) <> nil);
  Verifica(A, 'apos reaproveitar');
  A.Esvazia;
  ConfereInt('devolve tudo', Antes, MemAvail);
end;

procedure DuasInstancias;
var
  i: Integer;
begin
  A.Inicia(2, 4);
  B.Inicia(2, 4);
  for i := 1 to 50 do
  begin
    if Poe(A, i, i) then;
    if Poe(B, i * 2, -i) then;
  end;
  for i := 1 to 25 do Confere('remove de A', Tira(A, i));
  Verifica(A, 'A');
  Verifica(B, 'B');
  ConfereInt('A tem 25', 25, A.Qtd);
  ConfereInt('B tem 50', 50, B.Qtd);
  A.Esvazia;
  Verifica(B, 'B depois de esvaziar A');
  ConfereInt('B intacta', -10, Pega(B, 20));
  B.Esvazia;
end;

{ 1 byte (0 a 255, sem sinal), texto de 13, e chave sem valor }
procedure TamanhosDeChave;
var
  K: Byte;
  i: Integer;
  N: PNo;
  E: array[1..13] of Char;
  S: string[13];
  Criou: Boolean;
begin
  A.Inicia(1, 0);
  for i := 0 to 255 do
  begin
    K := (i * 91) and 255;
    Confere('byte entra', A.Insere(K, Criou) <> nil);
    Confere('byte novo', Criou);
  end;
  N := A.Primeiro;
  for i := 0 to 255 do
  begin
    ConfereInt('byte em ordem', i, Byte(A.ChaveDe(N)^));
    N := A.Proximo(N);
  end;
  A.Esvazia;

  A.Inicia(13, 4);
  for i := 200 downto 1 do
  begin
    Str(i:3, S);
    if S[1] = ' ' then S[1] := '0';
    if S[2] = ' ' then S[2] := '0';
    S := '7891000000' + S;          { so o final muda }
    Move(S[1], E, 13);
    PLong(A.Insere(E, Criou))^ := i;
    Confere('EAN novo', Criou);
  end;
  N := A.Primeiro;
  for i := 1 to 200 do
  begin
    ConfereInt('EAN em ordem', i, PLong(A.ValorDe(N))^);
    N := A.Proximo(N);
  end;
  Confere('EAN acabou', N = nil);
  A.Esvazia;
end;
{$F-}

begin
  Inicio('T_RB');
  Caso('arvore vazia', Vazia);
  Caso('um no so', UmNo);
  Caso('chave repetida', Repetida);
  Caso('todas as ordens de inserir 6', Permutacoes);
  Caso('remover cada no de 1 a 14', RemoveCadaUm);
  Caso('remover ate esvaziar', RemoveTudo);
  Caso('2000 em sequencia', EmSequencia);
  Caso('percurso em ordem', EmOrdem);
  Caso('endereco do valor nao muda', EnderecoFixo);
  Caso('sorteio contra um vetor', ContraVetor);
  Caso('sorteio contra a TreeMap', ContraTreeMap);
  Caso('limite de nos', Limite);
  Caso('reaproveita e devolve memoria', Memoria);
  Caso('memoria cheia de verdade', MemoriaCheia);
  Caso('duas instancias', DuasInstancias);
  Caso('tamanhos de chave', TamanhosDeChave);
  Fim;
end.
