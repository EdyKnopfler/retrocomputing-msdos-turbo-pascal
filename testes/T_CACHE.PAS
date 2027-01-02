program T_Cache;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes do cache de paginas e da gravacao forcada.
  Cria e apaga C:\T_CACHE1.TMP e C:\T_CACHE2.TMP. }
{$I-}

uses Maquina, Dos, Testes, RBTree, Disco, Cache;

const
  Nome1 = Raiz + 'T_CACHE1.TMP';
  Nome2 = Raiz + 'T_CACHE2.TMP';

type
  PLong = ^LongInt;

var
  A, B: TCache;
  Semente: LongInt;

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

{ Marca a pagina no comeco e no fim }
procedure Marca(P: PPagina; Tam: Word; V: LongInt);
begin
  Move(V, P^[0], 4);
  Move(V, P^[Tam - 4], 4);
end;

{ O valor marcado; -2 = comeco e fim nao conferem }
function Marcado(P: PPagina; Tam: Word): LongInt;
var
  V, W: LongInt;
begin
  Move(P^[0], V, 4);
  Move(P^[Tam - 4], W, 4);
  if V = W then Marcado := V else Marcado := -2;
end;

{ Arquivo com N paginas; a pagina i vale i*10. Deixa C aberto e vazio }
procedure Prepara(var C: TCache; Nome: string; N, Max: Word);
var
  i, Num: LongInt;
  P: PPagina;
begin
  Apaga(Nome);
  Confere('abre ' + Nome, C.Abre(Nome, 512, Max));
  C.Sincrono := False;
  for i := 0 to N - 1 do
  begin
    P := C.Nova(Num);
    Marca(P, 512, i * 10);
    if not C.Grava(P) then Confere('grava', False);
    C.Solta(P);
  end;
  C.Sincrono := True;
  Confere('descarta', C.Descarta);
  for i := 0 to Max - 1 do C.Descartadas^[i] := -1;
  C.ZeraEstatisticas;
end;

procedure Encerra(var C: TCache; Nome: string);
begin
  Confere('fecha', C.Fecha);
  Apaga(Nome);
end;

{ Le a pagina pelo cache e ja solta; -1 = nao conseguiu }
function Le(var C: TCache; Num: LongInt): LongInt;
var
  P: PPagina;
begin
  P := C.Pega(Num);
  if P = nil then Le := -1
  else
  begin
    Le := Marcado(P, C.TamPagina);
    C.Solta(P);
  end;
end;

{ Le direto do disco, por outro arquivo aberto; -1 = nao existe }
function DoDisco(Nome: string; Num: LongInt): LongInt;
var
  F: file;
  Buf: array[0..511] of Byte;
  L: Word;
begin
  DoDisco := -1;
  Assign(F, Nome);
  Reset(F, 512);
  if IOResult <> 0 then Exit;
  if Num < FileSize(F) then
  begin
    Seek(F, Num);
    BlockRead(F, Buf, 1, L);
    if (IOResult = 0) and (L = 1) then DoDisco := Marcado(@Buf, 512);
  end;
  Close(F);
  if IOResult <> 0 then;
end;

{ Quadros e red-black contam a mesma historia }
procedure Coerente(var C: TCache; Onde: string);
var
  i, Com: Word;
  P: ^PQuadro;
begin
  Com := 0;
  for i := 1 to C.Ocupadas do
    with C.Quadros^[i - 1]^ do
      if Numero >= 0 then
      begin
        Inc(Com);
        P := C.Onde.Acha(Numero);
        if P = nil then Confere(Onde + ': pagina fora da arvore', False)
        else Confere(Onde + ': aponta para o quadro certo', P^ = C.Quadros^[i - 1]);
      end;
  ConfereInt(Onde + ': nos na arvore', Com, C.Onde.Qtd);
  Confere(Onde + ': dentro do limite', C.Ocupadas <= C.MaxPaginas);
end;

{$F+}
{ ---------------- casos ---------------- }

procedure CriaEReabre;
var
  P: PPagina;
  N: LongInt;
begin
  Apaga(Nome1);
  Confere('cria', A.Abre(Nome1, 512, 4));
  ConfereInt('nasce vazio', 0, A.NumPaginas);
  P := A.Nova(N);
  ConfereInt('primeira pagina e a 0', 0, N);
  ConfereInt('vem zerada', 0, Marcado(P, 512));
  Marca(P, 512, 111);
  Confere('grava', A.Grava(P));
  A.Solta(P);
  P := A.Nova(N);
  ConfereInt('segunda e a 1', 1, N);
  A.Solta(P);
  Confere('fecha', A.Fecha);
  Confere('reabre', A.Abre(Nome1, 512, 4));
  ConfereInt('duas paginas', 2, A.NumPaginas);
  ConfereInt('conteudo da 0', 111, Le(A, 0));
  ConfereInt('a 1 ficou zerada', 0, Le(A, 1));
  Encerra(A, Nome1);
  Confere('caminho invalido', not A.Abre(Raiz + 'NAOTEM' + Barra + 'X.TMP', 512, 4));
  ConfereInt('pasta que nao existe', ErSemPasta, A.Erro);
end;

procedure AcertoELeitura;
var
  i: Integer;
begin
  Prepara(A, Nome1, 5, 4);
  ConfereInt('pagina 2', 20, Le(A, 2));
  ConfereInt('1 leitura', 1, A.Leituras);
  ConfereInt('0 acertos', 0, A.Acertos);
  for i := 1 to 3 do ConfereInt('de novo', 20, Le(A, 2));
  ConfereInt('ainda 1 leitura', 1, A.Leituras);
  ConfereInt('3 acertos', 3, A.Acertos);
  ConfereInt('so 1 quadro usado', 1, A.Ocupadas);
  ConfereInt('nenhuma troca', 0, A.Trocas);
  Encerra(A, Nome1);
end;

procedure PaginaInexistente;
begin
  Prepara(A, Nome1, 3, 2);
  ConfereInt('alem do fim', -1, Le(A, 3));
  ConfereInt('erro', ErPaginaNaoExiste, A.Erro);
  ConfereInt('negativa', -1, Le(A, -1));
  ConfereInt('nao conta como leitura', 0, A.Leituras);
  ConfereInt('a ultima existe', 20, Le(A, 2));
  ConfereInt('erro volta a zero', 0, A.Erro);
  Encerra(A, Nome1);
end;

procedure OrdemDoRelogio;
var
  i: Integer;
begin
  Prepara(A, Nome1, 6, 3);
  for i := 0 to 2 do ConfereInt('le', i * 10, Le(A, i));
  { cheio e todas usadas: da uma volta e sai a 0 }
  ConfereInt('le 3', 30, Le(A, 3));
  Confere('saiu a 0', not A.NaMemoria(0));
  { a 1 foi usada de novo, a 2 nao: sai a 2 }
  ConfereInt('le 1', 10, Le(A, 1));
  ConfereInt('le 4', 40, Le(A, 4));
  Confere('a 1 ficou', A.NaMemoria(1));
  Confere('saiu a 2', not A.NaMemoria(2));
  Confere('a 3 ficou', A.NaMemoria(3));
  ConfereInt('2 trocas', 2, A.Trocas);
  Coerente(A, 'relogio');
  Encerra(A, Nome1);
end;

procedure PaginaPresa;
var
  P, Q, R, X: PPagina;
  N: LongInt;
begin
  Prepara(A, Nome1, 9, 3);
  P := A.Pega(0);
  for N := 1 to 8 do ConfereInt('passa pelos outros 2', N * 10, Le(A, N));
  Confere('a presa ficou', A.NaMemoria(0));
  ConfereInt('e intacta', 0, Marcado(P, 512));
  Q := A.Pega(1);
  R := A.Pega(2);
  X := A.Pega(3);
  Confere('tudo preso: nil', X = nil);
  ConfereInt('erro', ErTudoPreso, A.Erro);
  Confere('Nova tambem falha', A.Nova(N) = nil);
  ConfereInt('e o arquivo nao cresce', 9, A.NumPaginas);
  Confere('Descarta recusa', not A.Descarta);
  Confere('presa ainda e achada', A.Pega(1) = Q);
  A.Solta(Q);
  Confere('presa 2 vezes: 1 Solta nao basta', A.Pega(3) = nil);
  A.Solta(Q);
  ConfereInt('agora cabe', 30, Le(A, 3));
  Confere('no lugar da 1', not A.NaMemoria(1));
  A.Solta(P);
  A.Solta(R);
  Confere('Descarta aceita', A.Descarta);
  Coerente(A, 'fim');
  Encerra(A, Nome1);
end;

{ Sem fechar, outro arquivo aberto ja ve os dados e o tamanho novo }
procedure VaiParaODisco;
var
  P: PPagina;
  N: LongInt;
begin
  Prepara(A, Nome1, 3, 4);
  P := A.Pega(1);
  Marca(P, 512, 777);
  Confere('grava', A.Grava(P));
  ConfereInt('alterada ja esta no disco', 777, DoDisco(Nome1, 1));
  A.Solta(P);
  P := A.Nova(N);
  Marca(P, 512, 888);
  Confere('grava a nova', A.Grava(P));
  ConfereInt('nova ja esta no disco', 888, DoDisco(Nome1, 3));
  A.Solta(P);
  { sem sincronia, o tamanho so aparece depois de Sincroniza }
  A.Sincrono := False;
  P := A.Nova(N);
  Marca(P, 512, 999);
  Confere('grava sem esperar', A.Grava(P));
  A.Solta(P);
{$IFDEF FPC}
  { o tamanho ja; o conteudo, nao }
  ConfereInt('ainda nao aparece', 0, DoDisco(Nome1, 4));
{$ELSE}
  ConfereInt('ainda nao aparece', -1, DoDisco(Nome1, 4));
{$ENDIF}
  Confere('Sincroniza', A.Sincroniza);
  ConfereInt('agora aparece', 999, DoDisco(Nome1, 4));
  Encerra(A, Nome1);
end;

{$IFDEF FPC}
procedure DoisJeitos;
begin
  Nota('pulado: no Linux so ha um jeito, fsync');
end;
{$ELSE}
{ Os dois jeitos de forcar funcionam, qualquer que seja o DOS }
procedure DoisJeitos;
var
  F: file;
  Buf: array[0..511] of Byte;
  E: Integer;
begin
  FillChar(Buf, 512, 7);
  Apaga(Nome1);
  Assign(F, Nome1);
  Rewrite(F, 512);
  BlockWrite(F, Buf, 1);
  ConfereInt('antes nao aparece', -1, DoDisco(Nome1, 0));
  ConfereInt('copia do handle', 0, ForcaPorDup(F));
  Confere('apareceu', DoDisco(Nome1, 0) > 0);
  BlockWrite(F, Buf, 1);
  if Lo(DosVersion) * 256 + Hi(DosVersion) >= $031E then
  begin
    ConfereInt('commit', 0, ForcaPorCommit(F));
    Confere('apareceu', DoDisco(Nome1, 1) > 0);
  end
  else Nota('DOS anterior ao 3.30: sem commit');
  Close(F);
  ConfereInt('sem erro', 0, IOResult);
  Confere('arquivo fechado da erro', ForcaPorDup(F) <> 0);
  Apaga(Nome1);
end;
{$ENDIF}

{ Fecha o arquivo por baixo do cache para a gravacao falhar }
procedure GravacaoFalha;
var
  P: PPagina;
  N: LongInt;
begin
  Prepara(A, Nome1, 3, 3);
  P := A.Pega(1);
  Close(A.Arq);
  Marca(P, 512, 555);
  Confere('Grava avisa', not A.Grava(P));
  ConfereInt('erro 103', 103, A.Erro);
  Confere('Nova avisa', A.Nova(N) = nil);
  ConfereInt('o arquivo nao cresceu', 3, A.NumPaginas);
  ConfereInt('Pega avisa', -1, Le(A, 2));
  Confere('e nao guarda lixo', not A.NaMemoria(2));
  A.Solta(P);
  Confere('a pagina suspeita saiu', not A.NaMemoria(1));
  Reset(A.Arq, 512);
  ConfereInt('reabriu', 0, IOResult);
  ConfereInt('vale o que esta no disco', 10, Le(A, 1));
  Coerente(A, 'apos falhas');
  { falha seguida de sucesso: a pagina volta a ser confiavel }
  P := A.Pega(1);
  Close(A.Arq);
  Confere('falha', not A.Grava(P));
  Reset(A.Arq, 512);
  Marca(P, 512, 556);
  Confere('tenta de novo', A.Grava(P));
  A.Solta(P);
  Confere('fica no cache', A.NaMemoria(1));
  ConfereInt('e no disco', 556, DoDisco(Nome1, 1));
  Encerra(A, Nome1);
end;

procedure DescartaERepovoa;
var
  Antes, Cheia: LongInt;
  i: Integer;
begin
  Prepara(A, Nome1, 20, 16);
  Antes := MemAvail;
  for i := 0 to 15 do if Le(A, i) <> i * 10 then Confere('le', False);
  Cheia := MemAvail;
  Confere('usou memoria', Cheia < Antes - 16 * 512);
  Confere('descarta', A.Descarta);
  ConfereInt('devolveu tudo', Antes, MemAvail);
  ConfereInt('estatisticas continuam', 16, A.Leituras);
  for i := 0 to 15 do ConfereInt('repovoa', i * 10, Le(A, i));
  ConfereInt('leu de novo', 32, A.Leituras);
  ConfereInt('mesmo gasto', Cheia, MemAvail);
  Encerra(A, Nome1);
end;

procedure CortaOArquivo;
var
  P: PPagina;
  N: LongInt;
begin
  Prepara(A, Nome1, 10, 8);
  P := A.Pega(6);
  Confere('com pagina presa recusa', not A.Trunca(4));
  ConfereInt('e nada muda', 10, A.NumPaginas);
  A.Solta(P);
  Confere('corta', A.Trunca(4));
  ConfereInt('sobram 4', 4, A.NumPaginas);
  ConfereInt('a 3 continua', 30, Le(A, 3));
  ConfereInt('a 6 nao existe', -1, Le(A, 6));
  ConfereInt('nem no disco', -1, DoDisco(Nome1, 4));
  P := A.Nova(N);
  ConfereInt('volta a crescer daqui', 4, N);
  A.Solta(P);
  ConfereInt('e vem zerada', 0, Le(A, 4));
  Encerra(A, Nome1);
end;

procedure FechaDevolveMemoria;
var
  Antes: LongInt;
begin
  Antes := MemAvail;
  Prepara(A, Nome1, 5, 4);
  ConfereInt('le', 30, Le(A, 3));
  Confere('deixa uma presa', A.Pega(2) <> nil);
  Encerra(A, Nome1);
  ConfereInt('tudo devolvido', Antes, MemAvail);
end;

{ Pede 32 paginas com memoria para bem menos }
procedure PoucaMemoria;
var
  Bolo: array[1..16] of Pointer;
  Tam: array[1..16] of Word;
  i, N: Integer;
  S: string[10];
begin
  Prepara(A, Nome1, 40, 32);
  N := 0;
  while (MaxAvail > 6000) and (N < 16) do
  begin
    Inc(N);
    if MaxAvail - 6000 > 60000 then Tam[N] := 60000 else Tam[N] := MaxAvail - 6000;
    GetMem(Bolo[N], Tam[N]);
  end;
  for i := 0 to 119 do ConfereInt('le certo', (i mod 40) * 10, Le(A, i mod 40));
  Confere('usou alguma', A.Ocupadas > 0);
  Confere('nao chegou a 32', A.Ocupadas < 32);
  Str(A.Ocupadas, S);
  Nota('paginas que couberam em 6000 bytes: ' + S);
  Coerente(A, 'apertado');
  Confere('descarta', A.Descarta);
  { sem lugar nem para uma }
  if MaxAvail > 1000 then
  begin
    Inc(N);
    Tam[N] := MaxAvail - 1000;
    GetMem(Bolo[N], Tam[N]);
  end;
  ConfereInt('sem memoria: nil', -1, Le(A, 0));
  ConfereInt('erro', ErSemMemoria, A.Erro);
  for i := N downto 1 do FreeMem(Bolo[i], Tam[i]);
  ConfereInt('com memoria volta a funcionar', 50, Le(A, 5));
  Encerra(A, Nome1);
end;

{ Leituras, alteracoes e paginas novas sorteadas, contra um vetor }
procedure Sorteio;
var
  V: array[0..59] of LongInt;
  i, N, K: LongInt;
  P: PPagina;
begin
  Prepara(A, Nome1, 30, 7);
  A.Sincrono := False;
  Semente := 11;
  for K := 0 to 29 do V[K] := K * 10;
  N := 30;
  for i := 1 to 2000 do
  begin
    K := Sorteia(N);
    case Sorteia(8) of
      0, 1:
        begin
          P := A.Pega(K);
          Marca(P, 512, 1000 + i);
          Confere('grava', A.Grava(P));
          A.Solta(P);
          V[K] := 1000 + i;
        end;
      2:
        if (N < 60) and (Sorteia(5) = 0) then
        begin
          P := A.Nova(K);
          ConfereInt('numero da nova', N, K);
          A.Solta(P);
          V[N] := 0;
          Inc(N);
        end;
      else ConfereInt('le', V[K], Le(A, K));
    end;
    if i mod 50 = 0 then Coerente(A, 'sorteio');
  end;
  ConfereInt('toda busca e acerto ou leitura', A.Leituras,
    A.Trocas + A.Ocupadas - (N - 30));
  Confere('fecha', A.Fecha);
  for K := 0 to N - 1 do ConfereInt('no disco', V[K], DoDisco(Nome1, K));
  Apaga(Nome1);
end;

procedure DuasInstancias;
var
  i: Integer;
begin
  Prepara(A, Nome1, 10, 3);
  Prepara(B, Nome2, 10, 5);
  for i := 0 to 9 do
  begin
    ConfereInt('A', i * 10, Le(A, i));
    ConfereInt('B', (9 - i) * 10, Le(B, 9 - i));
  end;
  ConfereInt('A no limite dela', 3, A.Ocupadas);
  ConfereInt('B no dela', 5, B.Ocupadas);
  Encerra(A, Nome1);
  ConfereInt('B segue sem A', 70, Le(B, 7));
  Encerra(B, Nome2);
end;

procedure OutroTamanho;
var
  P: PPagina;
  i, N: LongInt;
begin
  Apaga(Nome1);
  Confere('paginas de 2048', A.Abre(Nome1, 2048, 2));
  for i := 0 to 4 do
  begin
    P := A.Nova(N);
    Marca(P, 2048, i + 50);
    Confere('grava', A.Grava(P));
    A.Solta(P);
  end;
  for i := 0 to 4 do ConfereInt('le', i + 50, Le(A, i));
  Encerra(A, Nome1);
end;

procedure Estatisticas;
var
  i: Integer;
begin
  Prepara(A, Nome1, 150, 8);
  Confere('comeca sem dados', A.Sugestao = SgPoucosDados);
  for i := 1 to 200 do if Le(A, i mod 5) < 0 then Confere('le', False);
  Confere('5 paginas em 8 lugares: diminuir', A.Sugestao = SgDiminuir);
  ConfereInt('chegou a 5', 5, A.MaxOcupadas);

  { 12 paginas em roda: cada uma volta logo depois de sair }
  A.ZeraEstatisticas;
  for i := 1 to 200 do if Le(A, i mod 12) < 0 then Confere('le', False);
  Confere('12 em 8 lugares: aumentar', A.Sugestao = SgAumentar);
  Confere('descartadas voltam', A.Voltas > 100);

  { espalhado: troca muito, mas mais cache nao ajudaria }
  A.ZeraEstatisticas;
  Semente := 5;
  for i := 1 to 300 do if Le(A, Sorteia(150)) < 0 then Confere('le', False);
  Confere('espalhado: manter', A.Sugestao = SgManter);
  Confere('com muitas trocas', A.Trocas > 200);

  { quase tudo em 6 paginas, com alguma busca fora }
  A.ZeraEstatisticas;
  for i := 1 to 300 do
    if i mod 20 = 0 then
    begin
      if Le(A, 20 + Sorteia(130)) < 0 then Confere('le', False);
    end
    else if Le(A, i mod 6) < 0 then Confere('le', False);
  Confere('concentrado: manter', A.Sugestao = SgManter);
  Confere('com muitos acertos', A.Acertos > 260);
  Encerra(A, Nome1);
end;

{ So roda se o disco atual estiver quase cheio }
procedure DiscoCheio;
var
  P: PPagina;
  N, i: LongInt;
begin
  if DiskFree(0) > 150000 then
  begin
    Nota('pulado: ha espaco de sobra no disco atual');
    Exit;
  end;
  Apaga('CHEIO.TMP');
  Confere('abre', A.Abre('CHEIO.TMP', 512, 4));
  A.Sincrono := False;
  i := -1;
  repeat
    Inc(i);
    P := A.Nova(N);
    if P <> nil then
    begin
      Marca(P, 512, i);
      Confere('grava', A.Grava(P));
      A.Solta(P);
    end;
  until (P = nil) or (i > 400);
  Confere('encheu', P = nil);
  ConfereInt('erro', ErIncompleto, A.Erro);
  ConfereInt('so conta as que couberam', i, A.NumPaginas);
  ConfereInt('a ultima esta boa', i - 1, Le(A, i - 1));
  ConfereInt('a que faltou nao existe', -1, Le(A, i));
  P := A.Pega(0);
  Marca(P, 512, 4321);
  Confere('alterar as existentes ainda da', A.Grava(P));
  A.Solta(P);
  Encerra(A, 'CHEIO.TMP');
end;

procedure Tempos;
var
  i: Integer;
  P: PPagina;

  function Agora: LongInt;
  begin
    Agora := Tiques;
  end;

  procedure Diz(S: string; T: LongInt; N: Integer);
  var
    X: string[12];
  begin
    Str(T * 54.9254 / N:0:2, X);
    NotaTempo(S + ': ' + X + ' ms');
  end;

var
  T: LongInt;
begin
  Prepara(A, Nome1, 200, 32);
  for i := 0 to 31 do if Le(A, i) < 0 then;
  T := Agora;
  for i := 1 to 3000 do
  begin
    P := A.Pega(i and 31);
    A.Solta(P);
  end;
  Diz('pagina na memoria (32)', Agora - T, 3000);
  Semente := 3;
  T := Agora;
  for i := 1 to 100 do if Le(A, 32 + Sorteia(168)) < 0 then;
  Diz('pagina fora da memoria', Agora - T, 100);
  P := A.Pega(100);
  T := Agora;
  for i := 1 to 50 do if A.Grava(P) then;
  Diz('Grava sincrona', Agora - T, 50);
  A.Sincrono := False;
  T := Agora;
  for i := 1 to 50 do if A.Grava(P) then;
  Diz('Grava sem esperar', Agora - T, 50);
  A.Solta(P);
  Encerra(A, Nome1);
end;
{$F-}

begin
  Inicio('T_CACHE');
  Caso('cria, grava e reabre', CriaEReabre);
  Caso('acerto e leitura', AcertoELeitura);
  Caso('pagina que nao existe', PaginaInexistente);
  Caso('ordem do relogio', OrdemDoRelogio);
  Caso('pagina presa nao sai', PaginaPresa);
  Caso('gravacao vai para o disco', VaiParaODisco);
  Caso('os dois jeitos de forcar', DoisJeitos);
  Caso('gravacao que falha', GravacaoFalha);
  Caso('descarta e repovoa', DescartaERepovoa);
  Caso('corta o arquivo', CortaOArquivo);
  Caso('fechar devolve a memoria', FechaDevolveMemoria);
  Caso('pouca memoria', PoucaMemoria);
  Caso('sorteio contra um vetor', Sorteio);
  Caso('duas instancias', DuasInstancias);
  Caso('outro tamanho de pagina', OutroTamanho);
  Caso('estatisticas e sugestao', Estatisticas);
  Caso('disco cheio', DiscoCheio);
  Caso('tempos', Tempos);
  Fim;
end.
