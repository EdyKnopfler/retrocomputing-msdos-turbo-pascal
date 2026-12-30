unit BPTree;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ B+Tree em disco: indice de chave (bytes de tamanho fixo) para um numero,
  em geral a posicao do registro no arquivo de dados. Chaves sem repeticao
  em TIndice, e com repeticao em TIndiceRepetido.
  Cada indice e uma instancia de TIndice, com o seu cache.

  Pagina 0: cabecalho. As demais sao nos:
    folha:   Extra = proxima folha (0 = ultima);
             entradas (chave, dado) em ordem
    interno: Extra = filho com as chaves menores que a primeira entrada;
             entrada (chave, filho): o filho tem as chaves >= chave

  Divisao de no altera varias paginas. Antes dela, o cabecalho e marcado como
  "em andamento", e so e desmarcado no fim. Se a luz cair no meio, a marca
  aparece ao abrir: Danificado = True, e o indice deve ser refeito a partir
  dos dados (ComecaLote(True), Insere de tudo, TerminaLote).

  Remocao: tira a chave da folha e nao funde nos. Folha vazia continua no
  lugar e volta a ser usada; refazer o indice compacta.

  Nao copie uma instancia. }
{$R-,S-}

interface

uses Cache, Collate;

const
  { valores de Erro, alem dos de Cache e do Turbo Pascal }
  ErChaveRepetida    = 1101;
  ErPrecisaReindexar = 1102;
  ErOutroFormato     = 1103;        { nao e indice, ou tem outra chave/pagina }
  ErCorrompido       = 1104;

  MinPaginasIndice = 4;             { o minimo de cache para funcionar }
  MaxTamChave = 255;
  MaxAltura = 24;

type
  PNodo = ^TNodo;
  TNodo = record
    Tipo: Byte;                     { 1 = folha, 2 = interno }
    Folga: Byte;
    Qtd: Word;
    Extra: LongInt;
  end;

  TCaminho = record                 { da raiz ate a folha }
    N: Integer;
    Pag: array[0..MaxAltura] of LongInt;
    Direita: array[0..MaxAltura] of Boolean;   { e o ultimo do seu nivel }
  end;

  { Posicao numa leitura em ordem. Inserir ou remover a invalida }
  TCursor = record
    Folha: LongInt;
    Pos: Word;
  end;

  TIndice = object
    Paginas: TCache;                { estatisticas e sugestao ficam aqui }
    Erro: Integer;                  { da ultima operacao; 0 = nenhum }
    Danificado: Boolean;
    TamChave: Word;

    { interno }
    Raiz: LongInt;
    TamEntrada, Capacidade: Word;
    EmLote: Boolean;
    QtdReservas: Integer;           { paginas novas ainda sem uso }
    Reservas: array[0..MaxAltura + 1] of LongInt;

    { Cria o indice se o arquivo nao existir }
    function Abre(Nome: string; ATamChave, ATamPagina,
                  AMaxPaginas: Word): Boolean;
    function Fecha: Boolean;

    { False com Erro = 0: a chave nao existe }
    function Acha(var Chave; var Dado: LongInt): Boolean;
    function Insere(var Chave; Dado: LongInt): Boolean;
    function Remove(var Chave): Boolean;

    { Leitura em ordem: Inicio ou APartirDe, e Proximo ate dar False }
    function Inicio(var C: TCursor): Boolean;
    function APartirDe(var C: TCursor; var Chave): Boolean;
    function Proximo(var C: TCursor; var Chave; var Dado: LongInt): Boolean;
    { Para andar para tras: poe o cursor na maior chave menor que Chave, e
      Proximo a le. False com Erro = 0: nao ha }
    function AntesDe(var C: TCursor; var Chave): Boolean;

    { Muitas alteracoes seguidas, sem esperar o disco a cada uma. Queda no
      meio obriga a reindexar. Zerando = True comeca de um indice vazio, e e
      o unico jeito de consertar um Danificado }
    function ComecaLote(Zerando: Boolean): Boolean;
    function TerminaLote: Boolean;

    { interno }
    function Entrada(P: PPagina; i: Word): Pointer;
    function DadoDe(P: PPagina; i: Word): LongInt;
    function Busca(P: PPagina; var Chave; var Igual: Boolean): Word;
    function Desce(var Chave; var C: TCaminho): PPagina;
    function UltimaAntes(Num: LongInt; Nivel: Integer; var C: TCursor;
                         var Chave): Boolean;
    procedure Encaixa(P: PPagina; i: Word; var Chave; Dado: LongInt);
    function Divide(P, D: PPagina; NumD: LongInt; i: Word; Ponta: Boolean;
                    var Chave; Dado: LongInt): Boolean;
    function InsereDividindo(var C: TCaminho; var Chave; Dado: LongInt): Boolean;
    function Reserva(N: Integer): Boolean;
    function GravaCabecalho(Andamento: Boolean): Boolean;
    function Formata: Boolean;
    function LeCabecalho(ATamPagina: Word): Boolean;
  end;

  { Aceita a mesma chave varias vezes, com dados diferentes (nome, cidade...).
    Na arvore, a chave leva o dado junto no fim, e assim nunca se repete;
    custa 4 bytes por entrada. Iguais saem em ordem de dado.

      if I.APartirDe(C, Nome) then
        while I.ProximoIgual(C, Nome, Pos) do ...

    O que nao esta aqui e igual ao de TIndice }
  TIndiceRepetido = object(TIndice)
    TamSo: Word;                    { da chave, sem o dado }
    Collate: PCollate;              { nil = caracteres exatos; Abre poe nil.
                                      As chaves saem na forma canonica }

    { ATamChave ate MaxTamChave - 4 }
    function Abre(Nome: string; ATamChave, ATamPagina,
                  AMaxPaginas: Word): Boolean;
    function Acha(var Chave; var Dado: LongInt): Boolean;   { a primeira }
    { ErChaveRepetida so se o par chave e dado ja existir }
    function Insere(var Chave; Dado: LongInt): Boolean;
    function Remove(var Chave; Dado: LongInt): Boolean;     { so esse par }

    function APartirDe(var C: TCursor; var Chave): Boolean;
    function Proximo(var C: TCursor; var Chave; var Dado: LongInt): Boolean;
    { False quando acabam as iguais a Chave }
    function ProximoIgual(var C: TCursor; var Chave;
                          var Dado: LongInt): Boolean;

    { O mesmo, contando tambem o dado: entre iguais, a partir desse dado e
      antes dele }
    function APartirDoPar(var C: TCursor; var Chave; Dado: LongInt): Boolean;
    function AntesDoPar(var C: TCursor; var Chave; Dado: LongInt): Boolean;

    procedure Canoniza(var K);
    procedure Compoe(var Chave; Dado: LongInt; var K);      { interno }
  end;

implementation

uses Chaves;

const
  Folha = 1;
  Interno = 2;
  TamNodo = 8;                      { SizeOf(TNodo) }

type
  TAssinatura = array[1..4] of Char;
  PCabecalho = ^TCabecalho;
  TCabecalho = record
    Assinatura: TAssinatura;
    TamPagina, TamChave: Word;
    Raiz: LongInt;
    EmAndamento: Boolean;
  end;
  TChave = array[0..MaxTamChave - 1] of Byte;
  PLong = ^LongInt;

const
  Assinada: TAssinatura = 'BPT1';

{ ---------------- abrir e fechar ---------------- }

function TIndice.Abre(Nome: string; ATamChave, ATamPagina,
                      AMaxPaginas: Word): Boolean;
var
  Ok: Boolean;
begin
  Abre := False;
  Danificado := False;
  EmLote := False;
  QtdReservas := 0;
  TamChave := ATamChave;
  TamEntrada := TamChave + SizeOf(LongInt);
  Capacidade := (ATamPagina - TamNodo) div TamEntrada;
  Erro := ErOutroFormato;
  if (TamChave = 0) or (TamChave > MaxTamChave) or (Capacidade < 3)
    or (ATamPagina < SizeOf(TCabecalho)) then Exit;
  if AMaxPaginas < MinPaginasIndice then AMaxPaginas := MinPaginasIndice;

  if not Paginas.Abre(Nome, ATamPagina, AMaxPaginas) then
  begin
    Erro := Paginas.Erro;
    Exit;
  end;
  if Paginas.NumPaginas = 0 then Ok := Formata
  else Ok := LeCabecalho(ATamPagina);
  if not Ok then
  begin
    if Paginas.Fecha then;
    Exit;
  end;
  Erro := 0;
  Abre := True;
end;

function TIndice.LeCabecalho(ATamPagina: Word): Boolean;
var
  P: PPagina;
  Certo: Boolean;
begin
  LeCabecalho := False;
  P := Paginas.Pega(0);
  if P = nil then
  begin
    Erro := Paginas.Erro;
    Exit;
  end;
  with PCabecalho(P)^ do
  begin
    Certo := (Assinatura = Assinada) and (TamPagina = ATamPagina)
      and (TamChave = Self.TamChave);
    Self.Raiz := Raiz;
    Danificado := EmAndamento;
    { queda logo ao criar: uma pagina so, ainda zerada }
    if (Assinatura[1] = #0) and (Paginas.NumPaginas = 1) then
    begin
      Paginas.Solta(P);
      LeCabecalho := Paginas.Trunca(0) and Formata;
      Exit;
    end;
  end;
  Paginas.Solta(P);
  if not Certo then Erro := ErOutroFormato;
  LeCabecalho := Certo;
end;

{ Arquivo vazio, ou so com o cabecalho: monta uma raiz sem chaves }
function TIndice.Formata: Boolean;
var
  P: PPagina;
  N: LongInt;
begin
  Formata := False;
  if Paginas.NumPaginas = 0 then
  begin
    P := Paginas.Nova(N);
    Erro := Paginas.Erro;
    if P = nil then Exit;
    Paginas.Solta(P);
  end;
  Raiz := 1;
  if not GravaCabecalho(True) then Exit;
  P := Paginas.Nova(Raiz);
  if P <> nil then
  begin
    PNodo(P)^.Tipo := Folha;        { o resto ja vem zerado }
    if Paginas.Grava(P) then;
    Erro := Paginas.Erro;
    Paginas.Solta(P);
  end
  else Erro := Paginas.Erro;
  if Erro <> 0 then Exit;
  QtdReservas := 0;
  Danificado := False;
  Formata := EmLote or GravaCabecalho(False);
end;

function TIndice.GravaCabecalho(Andamento: Boolean): Boolean;
var
  P: PPagina;
begin
  GravaCabecalho := False;
  P := Paginas.Pega(0);
  if P <> nil then
  begin
    with PCabecalho(P)^ do
    begin
      Assinatura := Assinada;
      TamPagina := Paginas.TamPagina;
      TamChave := Self.TamChave;
      Raiz := Self.Raiz;
      EmAndamento := Andamento;
    end;
    GravaCabecalho := Paginas.Grava(P);
    Erro := Paginas.Erro;
    Paginas.Solta(P);
  end
  else Erro := Paginas.Erro;
end;

function TIndice.Fecha: Boolean;
begin
  Fecha := Paginas.Fecha;
  Erro := Paginas.Erro;
end;

{ ---------------- dentro de um no ---------------- }

function TIndice.Entrada(P: PPagina; i: Word): Pointer;
begin
  Entrada := @P^[TamNodo + i * TamEntrada];
end;

function TIndice.DadoDe(P: PPagina; i: Word): LongInt;
begin
  DadoDe := PLong(@P^[TamNodo + i * TamEntrada + TamChave])^;
end;

{ Busca binaria: a primeira entrada com chave >= Chave (Qtd se nao ha) }
function TIndice.Busca(P: PPagina; var Chave; var Igual: Boolean): Word;
var
  Ini, Fim, Meio: Word;
  C: Integer;
begin
  Igual := False;
  Ini := 0;
  Fim := PNodo(P)^.Qtd;             { a resposta esta em Ini..Fim }
  while Ini < Fim do
  begin
    Meio := (Ini + Fim) div 2;
    C := ComparaBytes(P^[TamNodo + Meio * TamEntrada], Chave, TamChave);
    if C < 0 then Ini := Meio + 1
    else
    begin
      Fim := Meio;
      if C = 0 then Igual := True;  { sem repeticao: Fim nao desce mais }
    end;
  end;
  Busca := Ini;
end;

{ Abre lugar na posicao i. Tem que haver espaco }
procedure TIndice.Encaixa(P: PPagina; i: Word; var Chave; Dado: LongInt);
var
  E: ^TChave;
begin
  E := Entrada(P, i);
  Move(E^, Entrada(P, i + 1)^, (PNodo(P)^.Qtd - i) * TamEntrada);
  Move(Chave, E^, TamChave);
  Move(Dado, E^[TamChave], SizeOf(Dado));
  Inc(PNodo(P)^.Qtd);
end;

{ ---------------- busca ---------------- }

{ Desce ate a folha onde Chave esta ou deveria estar. Volta com a folha
  presa, ou nil em caso de erro }
function TIndice.Desce(var Chave; var C: TCaminho): PPagina;
var
  P: PPagina;
  Num: LongInt;
  i: Word;
  Igual: Boolean;
begin
  Desce := nil;
  Num := Raiz;
  C.N := 0;
  C.Direita[0] := True;
  repeat
    P := Paginas.Pega(Num);
    Erro := Paginas.Erro;
    if P = nil then Exit;
    C.Pag[C.N] := Num;
    if PNodo(P)^.Tipo = Folha then
    begin
      Desce := P;
      Exit;
    end;
    if (PNodo(P)^.Tipo <> Interno) or (C.N = MaxAltura) then
    begin
      Paginas.Solta(P);
      Erro := ErCorrompido;
      Exit;
    end;
    i := Busca(P, Chave, Igual);
    if Igual then Inc(i);           { o filho i tem as chaves >= entrada i-1 }
    if i = 0 then Num := PNodo(P)^.Extra else Num := DadoDe(P, i - 1);
    C.Direita[C.N + 1] := C.Direita[C.N] and (i = PNodo(P)^.Qtd);
    Paginas.Solta(P);
    Inc(C.N);
  until False;
end;

function TIndice.Acha(var Chave; var Dado: LongInt): Boolean;
var
  C: TCaminho;
  P: PPagina;
  i: Word;
  Igual: Boolean;
begin
  Acha := False;
  P := Desce(Chave, C);
  if P = nil then Exit;
  i := Busca(P, Chave, Igual);
  if Igual then Dado := DadoDe(P, i);
  Paginas.Solta(P);
  Acha := Igual;
end;

function TIndice.APartirDe(var C: TCursor; var Chave): Boolean;
var
  Cam: TCaminho;
  P: PPagina;
  Igual: Boolean;
begin
  C.Folha := 0;
  P := Desce(Chave, Cam);
  if P <> nil then
  begin
    C.Folha := Cam.Pag[Cam.N];
    C.Pos := Busca(P, Chave, Igual);
    Paginas.Solta(P);
  end;
  APartirDe := P <> nil;
end;

{ As folhas so apontam para a frente. Para tras, a trilha da raiz ate a folha
  fica na recursao: se nao ha nada antes neste no, quem chamou tenta o filho
  a esquerda. Passa por cima de folhas vazias }
function TIndice.UltimaAntes(Num: LongInt; Nivel: Integer; var C: TCursor;
  var Chave): Boolean;
var
  P: PPagina;
  i: Integer;
  Filho: LongInt;
  Igual: Boolean;
begin
  UltimaAntes := False;
  P := Paginas.Pega(Num);
  Erro := Paginas.Erro;
  if P = nil then Exit;
  i := Busca(P, Chave, Igual);      { quantas sao menores }
  if PNodo(P)^.Tipo = Folha then
  begin
    Paginas.Solta(P);
    C.Folha := Num;
    C.Pos := i - 1;
    UltimaAntes := i > 0;
    Exit;
  end;
  if (PNodo(P)^.Tipo <> Interno) or (Nivel = MaxAltura) then
  begin
    Paginas.Solta(P);
    Erro := ErCorrompido;
    Exit;
  end;
  Paginas.Solta(P);
  while i >= 0 do
  begin
    P := Paginas.Pega(Num);         { pode ter saido do cache }
    Erro := Paginas.Erro;
    if P = nil then Exit;
    if i = 0 then Filho := PNodo(P)^.Extra else Filho := DadoDe(P, i - 1);
    Paginas.Solta(P);
    if UltimaAntes(Filho, Nivel + 1, C, Chave) then
    begin
      UltimaAntes := True;
      Exit;
    end;
    if Erro <> 0 then Exit;
    Dec(i);
  end;
end;

function TIndice.AntesDe(var C: TCursor; var Chave): Boolean;
begin
  AntesDe := UltimaAntes(Raiz, 0, C, Chave);
end;

function TIndice.Inicio(var C: TCursor): Boolean;
var
  Menor: TChave;
begin
  FillChar(Menor, SizeOf(Menor), 0);
  Inicio := APartirDe(C, Menor);
end;

function TIndice.Proximo(var C: TCursor; var Chave; var Dado: LongInt): Boolean;
var
  P: PPagina;
begin
  Proximo := False;
  Erro := 0;
  while C.Folha <> 0 do
  begin
    P := Paginas.Pega(C.Folha);
    Erro := Paginas.Erro;
    if P = nil then Exit;
    if C.Pos < PNodo(P)^.Qtd then
    begin
      Move(Entrada(P, C.Pos)^, Chave, TamChave);
      Dado := DadoDe(P, C.Pos);
      Inc(C.Pos);
      Paginas.Solta(P);
      Proximo := True;
      Exit;
    end;
    C.Folha := PNodo(P)^.Extra;     { acabou, ou a folha esta vazia }
    C.Pos := 0;
    Paginas.Solta(P);
  end;
end;

{ ---------------- alteracao ---------------- }

function TIndice.Insere(var Chave; Dado: LongInt): Boolean;
var
  C: TCaminho;
  P: PPagina;
  i: Word;
  Igual: Boolean;
begin
  Insere := False;
  if Danificado then
  begin
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  P := Desce(Chave, C);
  if P = nil then Exit;
  i := Busca(P, Chave, Igual);
  if Igual then
  begin
    Paginas.Solta(P);
    Erro := ErChaveRepetida;
  end
  else if PNodo(P)^.Qtd < Capacidade then
  begin
    { o caso comum: uma pagina so }
    Encaixa(P, i, Chave, Dado);
    Insere := Paginas.Grava(P);
    Erro := Paginas.Erro;
    Paginas.Solta(P);
  end
  else
  begin
    Paginas.Solta(P);
    Insere := InsereDividindo(C, Chave, Dado);
  end;
end;

{ Garante N paginas novas antes de mexer na arvore. Se faltar disco, as que
  sairam ficam guardadas para a proxima vez }
function TIndice.Reserva(N: Integer): Boolean;
var
  P: PPagina;
begin
  Reserva := False;
  while QtdReservas < N do
  begin
    P := Paginas.Nova(Reservas[QtdReservas]);
    Erro := Paginas.Erro;
    if P = nil then Exit;
    Paginas.Solta(P);
    Inc(QtdReservas);
  end;
  Reserva := True;
end;

{ Divide P (cheio) com D (novo, a direita) e encaixa a entrada na posicao i.
  Devolve em Chave a que separa os dois, para o no de cima.
  Ponta: insercao no fim do ultimo no do nivel. Nesse caso P continua cheio,
  em vez de meio vazio: e o que acontece com chaves chegando em ordem. }
function TIndice.Divide(P, D: PPagina; NumD: LongInt; i: Word; Ponta: Boolean;
                        var Chave; Dado: LongInt): Boolean;
var
  M, Q: Word;                       { M ficam em P }
  Sobe: TChave;
begin
  Q := PNodo(P)^.Qtd;
  FillChar(D^, Paginas.TamPagina, 0);
  PNodo(D)^.Tipo := PNodo(P)^.Tipo;
  if PNodo(P)^.Tipo = Folha then
  begin
    if Ponta then M := Q else M := Q div 2;
    PNodo(D)^.Qtd := Q - M;
    PNodo(D)^.Extra := PNodo(P)^.Extra;
    PNodo(P)^.Extra := NumD;
    Move(Entrada(P, M)^, Entrada(D, 0)^, (Q - M) * TamEntrada);
    PNodo(P)^.Qtd := M;
    if (i <= M) and not Ponta then Encaixa(P, i, Chave, Dado)
    else Encaixa(D, i - M, Chave, Dado);
    Move(Entrada(D, 0)^, Chave, TamChave);
  end
  else
  begin
    { a entrada M sobe: o filho dela vira o primeiro de D }
    if Ponta then M := Q - 1 else M := Q div 2;
    Move(Entrada(P, M)^, Sobe, TamChave);
    PNodo(D)^.Extra := DadoDe(P, M);
    PNodo(D)^.Qtd := Q - M - 1;
    Move(Entrada(P, M + 1)^, Entrada(D, 0)^, (Q - M - 1) * TamEntrada);
    PNodo(P)^.Qtd := M;
    if i <= M then Encaixa(P, i, Chave, Dado)
    else Encaixa(D, i - M - 1, Chave, Dado);
    Move(Sobe, Chave, TamChave);
  end;
  { o novo primeiro: enquanto P nao mudar, ninguem aponta para ele }
  Divide := Paginas.Grava(D) and Paginas.Grava(P);
end;

function TIndice.InsereDividindo(var C: TCaminho; var Chave;
                                 Dado: LongInt): Boolean;
var
  Nivel, Cheios: Integer;
  P, D: PPagina;
  K: TChave;
  NumD: LongInt;
  i: Word;
  Igual, Pronto, Ok: Boolean;

  { A arvore ficou pela metade. Chamar sem nenhuma pagina presa: pode haver
    pagina alterada na memoria que nao chegou ao disco, e vale o disco }
  procedure Quebrou;
  begin
    Danificado := True;
    if Paginas.Descarta then;
  end;

begin
  InsereDividindo := False;

  { 1. quantos nos cheios ha, da folha para cima }
  Cheios := 0;
  Pronto := False;
  while not Pronto and (Cheios <= C.N) do
  begin
    P := Paginas.Pega(C.Pag[C.N - Cheios]);
    Erro := Paginas.Erro;
    if P = nil then Exit;
    if PNodo(P)^.Qtd < Capacidade then Pronto := True else Inc(Cheios);
    Paginas.Solta(P);
  end;
  if not Pronto then                { ate a raiz: a arvore vai crescer }
  begin
    if C.N = MaxAltura then
    begin
      Erro := ErCorrompido;
      Exit;
    end;
    Ok := Reserva(Cheios + 1);
  end
  else Ok := Reserva(Cheios);
  if not Ok then Exit;              { sem disco: nada foi alterado }

  { 2. daqui em diante, uma queda deixa a arvore pela metade }
  if not EmLote then
    if not GravaCabecalho(True) then
    begin
      Quebrou;
      Exit;
    end;

  Move(Chave, K, TamChave);
  Nivel := C.N;
  Pronto := False;
  while not Pronto and (Nivel >= 0) do
  begin
    P := Paginas.Pega(C.Pag[Nivel]);
    Erro := Paginas.Erro;
    if P = nil then
    begin
      Quebrou;
      Exit;
    end;
    i := Busca(P, K, Igual);
    if PNodo(P)^.Qtd < Capacidade then
    begin
      Encaixa(P, i, K, Dado);
      Ok := Paginas.Grava(P);
      Pronto := True;
    end
    else
    begin
      Dec(QtdReservas);
      NumD := Reservas[QtdReservas];
      D := Paginas.Pega(NumD);
      Ok := D <> nil;
      if Ok then
      begin
        Ok := Divide(P, D, NumD, i,
          C.Direita[Nivel] and (i = PNodo(P)^.Qtd), K, Dado);
        Paginas.Solta(D);
      end;
      Dado := NumD;                 { K e NumD sobem um nivel }
      Dec(Nivel);
    end;
    Erro := Paginas.Erro;
    Paginas.Solta(P);
    if not Ok then
    begin
      Quebrou;
      Exit;
    end;
  end;

  if not Pronto then
  begin
    { a raiz se dividiu: nova raiz com as duas metades }
    Dec(QtdReservas);
    NumD := Reservas[QtdReservas];
    P := Paginas.Pega(NumD);
    Erro := Paginas.Erro;
    if P = nil then
    begin
      Quebrou;
      Exit;
    end;
    FillChar(P^, Paginas.TamPagina, 0);
    PNodo(P)^.Tipo := Interno;
    PNodo(P)^.Extra := Raiz;
    Encaixa(P, 0, K, Dado);
    Ok := Paginas.Grava(P);
    Erro := Paginas.Erro;
    Paginas.Solta(P);
    if not Ok then
    begin
      Quebrou;
      Exit;
    end;
    Raiz := NumD;
  end;

  { 3. inteira de novo; a raiz nova vai na mesma gravacao }
  if not EmLote then
    if not GravaCabecalho(False) then
    begin
      Quebrou;
      Exit;
    end;
  Erro := 0;
  InsereDividindo := True;
end;

function TIndice.Remove(var Chave): Boolean;
var
  C: TCaminho;
  P: PPagina;
  i: Word;
  Igual: Boolean;
begin
  Remove := False;
  if Danificado then
  begin
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  P := Desce(Chave, C);
  if P = nil then Exit;
  i := Busca(P, Chave, Igual);
  if Igual then
  begin
    Dec(PNodo(P)^.Qtd);
    Move(Entrada(P, i + 1)^, Entrada(P, i)^, (PNodo(P)^.Qtd - i) * TamEntrada);
    Remove := Paginas.Grava(P);
    Erro := Paginas.Erro;
  end;
  Paginas.Solta(P);
end;

{ ---------------- lote ---------------- }

function TIndice.ComecaLote(Zerando: Boolean): Boolean;
begin
  ComecaLote := False;
  if Danificado and not Zerando then
  begin
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  if not GravaCabecalho(True) then Exit;     { esta espera o disco }
  Paginas.Sincrono := False;
  EmLote := True;
  if Zerando then
  begin
    Danificado := True;             { ate Formata terminar }
    if not Paginas.Trunca(1) then
    begin
      Erro := Paginas.Erro;
      Exit;
    end;
    if not Formata then Exit;
  end;
  ComecaLote := True;
end;

{ Primeiro tudo no disco; so depois a marca sai }
function TIndice.TerminaLote: Boolean;
begin
  TerminaLote := False;
  Paginas.Sincrono := True;
  EmLote := False;
  if Danificado then
  begin
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  if not Paginas.Sincroniza then
  begin
    Erro := Paginas.Erro;
    Danificado := True;
    Exit;
  end;
  TerminaLote := GravaCabecalho(False);
end;

{ ---------------- com repeticao ---------------- }

function TIndiceRepetido.Abre(Nome: string; ATamChave, ATamPagina,
                              AMaxPaginas: Word): Boolean;
begin
  TamSo := ATamChave;
  Collate := nil;
  Abre := False;
  Erro := ErOutroFormato;
  if ATamChave > 0 then
    Abre := TIndice.Abre(Nome, ATamChave + SizeOf(LongInt), ATamPagina,
      AMaxPaginas);
end;

procedure TIndiceRepetido.Canoniza(var K);
begin
  if Collate <> nil then Collate^.Aplica(K, TamSo);
end;

{ O dado vai com o byte mais alto primeiro: a ordem dos bytes e a do numero }
procedure TIndiceRepetido.Compoe(var Chave; Dado: LongInt; var K);
var
  D: array[0..3] of Byte absolute Dado;
  i: Integer;
begin
  Move(Chave, K, TamSo);
  Canoniza(K);
  for i := 0 to 3 do TChave(K)[TamSo + i] := D[3 - i];
end;

function TIndiceRepetido.Insere(var Chave; Dado: LongInt): Boolean;
var
  K: TChave;
begin
  Compoe(Chave, Dado, K);
  Insere := TIndice.Insere(K, Dado);
end;

function TIndiceRepetido.Remove(var Chave; Dado: LongInt): Boolean;
var
  K: TChave;
begin
  Compoe(Chave, Dado, K);
  Remove := TIndice.Remove(K);
end;

function TIndiceRepetido.Acha(var Chave; var Dado: LongInt): Boolean;
var
  C: TCursor;
begin
  Acha := False;
  if APartirDe(C, Chave) then Acha := ProximoIgual(C, Chave, Dado);
end;

function TIndiceRepetido.APartirDe(var C: TCursor; var Chave): Boolean;
var
  K: TChave;
begin
  Compoe(Chave, 0, K);
  APartirDe := TIndice.APartirDe(C, K);
end;

function TIndiceRepetido.APartirDoPar(var C: TCursor; var Chave;
                                      Dado: LongInt): Boolean;
var
  K: TChave;
begin
  Compoe(Chave, Dado, K);
  APartirDoPar := TIndice.APartirDe(C, K);
end;

function TIndiceRepetido.AntesDoPar(var C: TCursor; var Chave;
                                    Dado: LongInt): Boolean;
var
  K: TChave;
begin
  Compoe(Chave, Dado, K);
  AntesDoPar := TIndice.AntesDe(C, K);
end;

function TIndiceRepetido.Proximo(var C: TCursor; var Chave;
                                 var Dado: LongInt): Boolean;
var
  K: TChave;
begin
  Proximo := False;
  if not TIndice.Proximo(C, K, Dado) then Exit;
  Move(K, Chave, TamSo);
  Proximo := True;
end;

function TIndiceRepetido.ProximoIgual(var C: TCursor; var Chave;
                                      var Dado: LongInt): Boolean;
var
  K, Procurada: TChave;
  D: LongInt;
begin
  ProximoIgual := False;
  if not TIndice.Proximo(C, K, D) then Exit;
  Move(Chave, Procurada, TamSo);
  Canoniza(Procurada);
  if ComparaBytes(K, Procurada, TamSo) <> 0 then Exit;
  Dado := D;
  ProximoIgual := True;
end;

end.
