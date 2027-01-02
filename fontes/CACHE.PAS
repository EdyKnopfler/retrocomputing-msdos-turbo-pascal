unit Cache;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Cache de paginas de um arquivo. Cada arquivo tem a sua instancia de TCache,
  com arquivo, memoria e estatisticas proprios.

  Uso:
    if C.Abre('CLIENTE.IDX', 512, 32) then
    begin
      P := C.Pega(5);        (pagina 5 presa na memoria)
      ... le ou altera P^ ...
      Ok := C.Grava(P);      (so se alterou)
      C.Solta(P);            (pode ser descartada; nao usar mais P)
      C.Fecha;
    end;

  Regras:
    - toda pagina de Pega ou Nova precisa de um Solta;
    - pagina alterada precisa de Grava antes do Solta. Grava vai ao disco na
      hora, entao o cache pode ser jogado fora a qualquer momento. Com
      Sincrono = False, para lotes, vai so quando a pagina sai da memoria.

  A memoria e pedida aos poucos, ate MaxPaginas ou ate acabar; dai em diante
  as paginas soltas sao trocadas pelo algoritmo do relogio.

  Nao copie uma instancia. }
{$R-,S-,I-}

interface

uses Maquina, RBTree;

const
  { valores de Erro, alem dos codigos de erro do Turbo Pascal }
  ErPaginaNaoExiste = 1001;
  ErTudoPreso       = 1002;         { nao ha pagina que possa sair }
  ErSemMemoria      = 1003;
  ErIncompleto      = 1004;         { leu ou gravou so um pedaco; disco cheio }

type
  PPagina = ^TPagina;
  TPagina = array[0..65000] of Byte;

  PQuadro = ^TQuadro;
  TQuadro = record
    Numero: LongInt;                { -1 = sem pagina }
    Presa: Word;                    { quantos Pega sem Solta }
    Usada: Boolean;                 { desde a ultima volta do relogio }
    Falhou: Boolean;                { nao foi para o disco: nao confiar }
    Suja: Boolean;                  { falta ir para o disco }
    Folga: Byte;
    Dados: TPagina;                 { so TamPagina bytes existem }
  end;

  TListaQuadros = array[0..15999] of PQuadro;
  TListaNumeros = array[0..15999] of LongInt;

  TSugestao = (SgPoucosDados, SgManter, SgAumentar, SgDiminuir);

  TCache = object
    Erro: Integer;                  { da ultima operacao; 0 = nenhum }
    NumPaginas: LongInt;            { do arquivo }
    TamPagina, MaxPaginas: Word;
    Sincrono: Boolean;              { False: Grava deixa para depois }

    { estatisticas }
    Acertos, Leituras, Trocas, Gravacoes: LongInt;
    Voltas: LongInt;                { leituras de pagina recem-descartada }
    MaxOcupadas: Word;

    { interno }
    Arq: file;
    Ocupadas, Ponteiro, PosDescartada: Word;
    Quadros: ^TListaQuadros;
    Descartadas: ^TListaNumeros;    { vetor circular }
    Onde: TArvore;                  { numero da pagina -> PQuadro }

    { Cria o arquivo se nao existir. AMaxPaginas de 1 a 16000 }
    function Abre(Nome: string; ATamPagina, AMaxPaginas: Word): Boolean;
    function Fecha: Boolean;

    { Pagina presa na memoria, ou nil (ver Erro) }
    function Pega(Num: LongInt): PPagina;
    { Acrescenta ao arquivo uma pagina zerada e a devolve presa }
    function Nova(var Num: LongInt): PPagina;
    function Grava(P: PPagina): Boolean;
    procedure Solta(P: PPagina);

    { Para usar com Sincrono = False, ao terminar um lote }
    function Sincroniza: Boolean;

    { Devolve ao sistema a memoria das paginas; as proximas buscas repovoam.
      False = ha pagina presa, e nada foi feito, ou erro no disco }
    function Descarta: Boolean;

    { Corta o arquivo, deixando so as N primeiras paginas, e descarta a
      memoria. False = ha pagina presa ou erro no disco }
    function Trunca(N: LongInt): Boolean;

    { Para trocar o arquivo por baixo, como na compactacao: Suspende grava o
      que falta, devolve a memoria das paginas e fecha o arquivo; Retoma abre
      de novo pelo nome, sem criar. Entre os dois, nada mais funciona.
      False = ha pagina presa ou erro no disco }
    function Suspende: Boolean;
    function Retoma(Nome: string): Boolean;

    function NaMemoria(Num: LongInt): Boolean;
    procedure ZeraEstatisticas;
    function Sugestao: TSugestao;

    { interno }
    function QuadroNovo: PQuadro;
    function Vitima: PQuadro;
    function Vaga(Num: LongInt): PQuadro;
    procedure Larga(Q: PQuadro);
    function Escreve(Q: PQuadro): Boolean;
    function EscreveSujas: Boolean;
  end;

implementation

uses Disco;

type
  PPQuadro = ^PQuadro;

const
  TamCabecalho = SizeOf(TQuadro) - SizeOf(TPagina);   { sem os Dados }
  { Memoria que QuadroNovo exige alem do quadro: garante que a red-black
    consiga o proximo bloco de nos }
  FolgaArvore = 1040;

function QuadroDe(P: PPagina): PQuadro;
begin
{$IFDEF FPC}
  QuadroDe := PQuadro(PChar(P) - TamCabecalho);
{$ELSE}
  QuadroDe := Ptr(Seg(P^), Ofs(P^) - TamCabecalho);
{$ENDIF}
end;

function TCache.Abre(Nome: string; ATamPagina, AMaxPaginas: Word): Boolean;
var
  i: Word;
begin
  Abre := False;
  TamPagina := ATamPagina;
  MaxPaginas := AMaxPaginas;
  Sincrono := True;
  Ocupadas := 0;
  Ponteiro := 0;
  PosDescartada := 0;
  ZeraEstatisticas;
  Onde.Inicia(SizeOf(LongInt), SizeOf(PQuadro));

  if MaxAvail < LongInt(MaxPaginas) * (SizeOf(Pointer) + 4) + 16 then
  begin
    Erro := ErSemMemoria;
    Exit;
  end;
  Assign(Arq, Nome);
  Reset(Arq, TamPagina);
  Erro := IOResult;
  if Erro = 2 then                  { nao existe }
  begin
    Rewrite(Arq, TamPagina);
    Erro := IOResult;
  end;
  if Erro <> 0 then Exit;
  NumPaginas := FileSize(Arq);

  GetMem(Quadros, MaxPaginas * SizeOf(PQuadro));
  GetMem(Descartadas, MaxPaginas * SizeOf(LongInt));
  for i := 0 to MaxPaginas - 1 do Descartadas^[i] := -1;
  Abre := True;
end;

{ Mesmo com erro no fechamento, a memoria e devolvida }
function TCache.Fecha: Boolean;
var
  i: Word;
begin
  for i := 1 to Ocupadas do Quadros^[i - 1]^.Presa := 0;
  Erro := 0;
  if not Descarta then            { nao deu para gravar: larga assim mesmo }
  begin
    for i := 1 to Ocupadas do Quadros^[i - 1]^.Suja := False;
    i := Erro;
    if Descarta then;
    Erro := i;
  end;
  FreeMem(Quadros, MaxPaginas * SizeOf(PQuadro));
  FreeMem(Descartadas, MaxPaginas * SizeOf(LongInt));
  if Erro = 0 then
  begin
    Close(Arq);
    Erro := IOResult;
  end
  else
  begin
    Close(Arq);
    if IOResult <> 0 then;
  end;
  Fecha := Erro = 0;
end;

procedure TCache.ZeraEstatisticas;
begin
  Acertos := 0;
  Leituras := 0;
  Trocas := 0;
  Gravacoes := 0;
  Voltas := 0;
  MaxOcupadas := Ocupadas;
end;

function TCache.NaMemoria(Num: LongInt): Boolean;
begin
  NaMemoria := Onde.Acha(Num) <> nil;
end;

{ Pede memoria para mais um quadro; nil = chegou ao limite ou acabou }
function TCache.QuadroNovo: PQuadro;
var
  Q: PQuadro;
begin
  QuadroNovo := nil;
  if Ocupadas = MaxPaginas then Exit;
  if MaxAvail < LongInt(TamCabecalho) + TamPagina + FolgaArvore then Exit;
  GetMem(Q, TamCabecalho + TamPagina);
  Q^.Numero := -1;
  Q^.Presa := 0;
  Q^.Suja := False;
  Quadros^[Ocupadas] := Q;
  Inc(Ocupadas);
  if Ocupadas > MaxOcupadas then MaxOcupadas := Ocupadas;
  QuadroNovo := Q;
end;

{ Relogio: o ponteiro circula pelos quadros. Quem foi usado desde a ultima
  passagem ganha mais uma volta; quem nao foi, sai. }
function TCache.Vitima: PQuadro;
var
  i: LongInt;
  Q: PQuadro;
begin
  Vitima := nil;
  for i := 1 to LongInt(Ocupadas) * 2 do
  begin
    Q := Quadros^[Ponteiro];
    Inc(Ponteiro);
    if Ponteiro = Ocupadas then Ponteiro := 0;
    if Q^.Presa = 0 then
      if (Q^.Numero >= 0) and Q^.Usada then Q^.Usada := False
      else
      begin
        Vitima := Q;
        Exit;
      end;
  end;
end;

{ O quadro deixa de ter pagina }
procedure TCache.Larga(Q: PQuadro);
begin
  if Q^.Numero >= 0 then
    if Onde.Remove(Q^.Numero) then;
  Q^.Numero := -1;
  Q^.Presa := 0;
  Q^.Suja := False;
end;

{ Quadro pronto para receber a pagina Num, ja preso e registrado }
function TCache.Vaga(Num: LongInt): PQuadro;
var
  Q: PQuadro;
  Criou: Boolean;
begin
  Q := QuadroNovo;
  if Q = nil then
  begin
    Q := Vitima;
    if Q = nil then
    begin
      if Ocupadas = 0 then Erro := ErSemMemoria else Erro := ErTudoPreso;
      Vaga := nil;
      Exit;
    end;
    if Q^.Suja then
      if not Escreve(Q) then
      begin
        Vaga := nil;
        Exit;
      end;
    if Q^.Numero >= 0 then
    begin
      Inc(Trocas);
      Descartadas^[PosDescartada] := Q^.Numero;
      Inc(PosDescartada);
      if PosDescartada = MaxPaginas then PosDescartada := 0;
      Larga(Q);
    end;
  end;
  Q^.Numero := Num;
  Q^.Presa := 1;
  Q^.Usada := True;
  Q^.Falhou := False;
  PPQuadro(Onde.Insere(Num, Criou))^ := Q;   { ha memoria: FolgaArvore }
  Vaga := Q;
end;

function TCache.Pega(Num: LongInt): PPagina;
var
  PQ: PPQuadro;
  Q: PQuadro;
  i, Lidas: Word;
begin
  Pega := nil;
  Erro := 0;
  PQ := Onde.Acha(Num);
  if PQ <> nil then
  begin
    Q := PQ^;
    Inc(Acertos);
    Inc(Q^.Presa);
    Q^.Usada := True;
    Pega := @Q^.Dados;
    Exit;
  end;

  if (Num < 0) or (Num >= NumPaginas) then
  begin
    Erro := ErPaginaNaoExiste;
    Exit;
  end;
  Inc(Leituras);
  i := 0;
  while (i < MaxPaginas) and (Descartadas^[i] <> Num) do Inc(i);
  if i < MaxPaginas then
  begin
    Inc(Voltas);
    Descartadas^[i] := -1;
  end;

  Q := Vaga(Num);
  if Q = nil then Exit;
  Seek(Arq, Num);
  BlockRead(Arq, Q^.Dados, 1, Lidas);
  Erro := IOResult;
  if (Erro = 0) and (Lidas <> 1) then Erro := ErIncompleto;
  if Erro <> 0 then Larga(Q) else Pega := @Q^.Dados;
end;

function TCache.Escreve(Q: PQuadro): Boolean;
var
  Escritas: Word;
begin
  Seek(Arq, Q^.Numero);
  BlockWrite(Arq, Q^.Dados, 1, Escritas);
  Erro := IOResult;
  if (Erro = 0) and (Escritas <> 1) then Erro := ErIncompleto;
  if (Erro = 0) and Sincrono then Erro := ForcaDisco(Arq);
  if Erro = 0 then
  begin
    Inc(Gravacoes);
    Q^.Suja := False;
  end;
  Escreve := Erro = 0;
end;

function TCache.EscreveSujas: Boolean;
var
  i: Word;
begin
  Erro := 0;
  i := 0;
  while (i < Ocupadas) and (Erro = 0) do
  begin
    if Quadros^[i]^.Suja then
      if Escreve(Quadros^[i]) then;
    Inc(i);
  end;
  EscreveSujas := Erro = 0;
end;

{ Ja grava a pagina zerada: disco cheio aparece aqui, antes que quem chamou
  altere as outras paginas }
function TCache.Nova(var Num: LongInt): PPagina;
var
  Q: PQuadro;
begin
  Nova := nil;
  Erro := 0;
  Q := Vaga(NumPaginas);
  if Q = nil then Exit;
  FillChar(Q^.Dados, TamPagina, 0);
  if not Escreve(Q) then
  begin
    Larga(Q);
    Exit;
  end;
  Num := NumPaginas;
  Inc(NumPaginas);
  Nova := @Q^.Dados;
end;

function TCache.Grava(P: PPagina): Boolean;
var
  Q: PQuadro;
begin
  Q := QuadroDe(P);
  Erro := 0;
  if Sincrono then Q^.Falhou := not Escreve(Q) else Q^.Suja := True;
  Grava := not Q^.Falhou;
end;

{ Se a ultima gravacao falhou, a memoria nao confere com o disco: a pagina
  sai do cache e a proxima busca le o que esta gravado }
procedure TCache.Solta(P: PPagina);
var
  Q: PQuadro;
begin
  Q := QuadroDe(P);
  if Q^.Presa > 0 then Dec(Q^.Presa);
  if (Q^.Presa = 0) and Q^.Falhou then Larga(Q);
end;

function TCache.Sincroniza: Boolean;
begin
  if EscreveSujas then Erro := ForcaDisco(Arq);
  Sincroniza := Erro = 0;
end;

function TCache.Descarta: Boolean;
var
  i: Word;
begin
  Descarta := False;
  for i := 1 to Ocupadas do
    if Quadros^[i - 1]^.Presa > 0 then Exit;
  if not EscreveSujas then Exit;
  Onde.Esvazia;
  while Ocupadas > 0 do
  begin
    Dec(Ocupadas);
    FreeMem(Quadros^[Ocupadas], TamCabecalho + TamPagina);
  end;
  Ponteiro := 0;
  Descarta := True;
end;

function TCache.Trunca(N: LongInt): Boolean;
var
  i: Word;
begin
  Trunca := False;
  Erro := 0;
  if not Descarta then
  begin
    if Erro = 0 then Erro := ErTudoPreso;
    Exit;
  end;
  Seek(Arq, N);
  Truncate(Arq);
  Erro := IOResult;
  if (Erro = 0) and Sincrono then Erro := ForcaDisco(Arq);
  if Erro <> 0 then Exit;
  NumPaginas := N;
  for i := 0 to MaxPaginas - 1 do Descartadas^[i] := -1;
  Trunca := True;
end;

function TCache.Suspende: Boolean;
begin
  Suspende := False;
  Erro := 0;
  if not Descarta then
  begin
    if Erro = 0 then Erro := ErTudoPreso;
    Exit;
  end;
  Close(Arq);
  Erro := IOResult;
  Suspende := Erro = 0;
end;

{ Se falhar, o arquivo fica fechado e sem paginas: as buscas dao erro, e
  Fecha continua valendo }
function TCache.Retoma(Nome: string): Boolean;
var
  i: Word;
begin
  Assign(Arq, Nome);
  Reset(Arq, TamPagina);
  Erro := IOResult;
  if Erro = 0 then NumPaginas := FileSize(Arq) else NumPaginas := 0;
  for i := 0 to MaxPaginas - 1 do Descartadas^[i] := -1;
  Retoma := Erro = 0;
end;

{ Nunca encheu: sobra. Muitas paginas recem-descartadas voltando: um cache
  maior teria evitado essas leituras. O resto fica como esta, inclusive
  muitas trocas sem volta (buscas espalhadas demais para o cache ajudar). }
function TCache.Sugestao: TSugestao;
var
  Buscas: LongInt;
begin
  Buscas := Acertos + Leituras;
  if Buscas < 100 then Sugestao := SgPoucosDados
  else if MaxOcupadas < MaxPaginas then Sugestao := SgDiminuir
  else if Voltas >= Buscas div 10 then Sugestao := SgAumentar
  else Sugestao := SgManter;
end;

end.
