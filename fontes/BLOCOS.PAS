unit Blocos;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Motor comum da ordenacao externa e da agregacao: grava blocos ja ordenados
  num arquivo temporario e depois os intercala, em quantas passadas a memoria
  exigir. Quem usa e ORDENA.PAS e AGREGA.PAS.

  Arquivo temporario: para cada bloco, a quantidade de registros (LongInt) e
  os registros em seguida. }
{$R-,S-,I-}

interface

uses Maquina;

const
  { valores de Erro, alem dos codigos do Turbo Pascal }
  ErMemoria = 1201;
  ErTempIncompleto = 1202;          { disco cheio, provavelmente }

  MaxVias = 16;                     { blocos intercalados de uma vez }

type
  PBytes = ^TBytes;
  TBytes = array[0..65000] of Byte;

  TLeitor = record                  { leitura de um bloco, aos pedacos }
    Pos: LongInt;                   { proximo byte a ler do arquivo }
    NoDisco: LongInt;               { registros ainda nao lidos }
    NaMemoria, Atual: Word;
    Buf: PBytes;
  end;

  TBlocos = object
    Erro: Integer;                  { o primeiro que houve; 0 = nenhum }
    QtdBlocos, Passadas: Integer;   { para acompanhar }
    TamReg: Word;
    Orcamento: LongInt;             { memoria que pode usar, em bytes }
    Temp: TNomeArq;

    { interno }
    Arq: file;
    ArqAberto: Boolean;
    TamBuf, RegsBuf, NoBuf: Word;
    Buf: PBytes;                    { saida }
    InicioBloco, RegsBloco: LongInt;

    constructor Prepara(ATamReg: Word; AMemoria: LongInt; ATemp: string);

    { quem herda define }
    function ComparaReg(var A, B): Integer; virtual;
    function Junta(var Acum, R): Boolean; virtual;   { True = R somado a Acum }
    procedure Sai(var R); virtual;                   { resultado, em ordem }

    procedure AbreBloco;
    procedure PoeNoBloco(var R);
    procedure FechaBloco;
    procedure Intercala;
    procedure Encerra;              { libera o buffer e apaga o temporario }

    procedure Anota(Codigo: Integer);
    procedure CriaTemp(var F: file; Nome: string);
    procedure Descarrega;
    procedure Passada(Vias: Word; var Origem: file; Blocos: Integer);
  end;

{ Memoria livre, deixando uma folga para o resto do programa }
function MemoriaLivre: LongInt;

implementation

const
  Folga = 8192;

type
  PLong = ^LongInt;

function MemoriaLivre: LongInt;
begin
  if MemAvail > Folga then MemoriaLivre := MemAvail - Folga
  else MemoriaLivre := 0;
end;

constructor TBlocos.Prepara(ATamReg: Word; AMemoria: LongInt; ATemp: string);
begin
  Erro := 0;
  QtdBlocos := 0;
  Passadas := 0;
  TamReg := ATamReg;
  Temp := ATemp;
  ArqAberto := False;
  NoBuf := 0;
  Orcamento := AMemoria;
  if (Orcamento = 0) or (Orcamento > MemoriaLivre) then Orcamento := MemoriaLivre;
  { a intercalacao precisa de pelo menos 3 buffers: 2 entradas e a saida }
  TamBuf := 4096;
  while (TamBuf > 128) and (LongInt(TamBuf) * 6 > Orcamento) do
    TamBuf := TamBuf div 2;
  RegsBuf := TamBuf div TamReg;
  if RegsBuf = 0 then RegsBuf := 1;
  TamBuf := RegsBuf * TamReg;
  Buf := nil;
  if (LongInt(TamBuf) * 3 > Orcamento) or (MaxAvail < TamBuf) then
    Anota(ErMemoria)
  else GetMem(Buf, TamBuf);
end;

function TBlocos.ComparaReg(var A, B): Integer;
begin
  ComparaReg := 0;
end;

function TBlocos.Junta(var Acum, R): Boolean;
begin
  Junta := False;
end;

procedure TBlocos.Sai(var R);
begin
end;

procedure TBlocos.Anota(Codigo: Integer);
begin
  if Erro = 0 then Erro := Codigo;
end;

{ ---------------- gravacao de blocos ---------------- }

procedure TBlocos.CriaTemp(var F: file; Nome: string);
begin
  Assign(F, Nome);
  Rewrite(F, 1);
  Anota(IOResult);
end;

procedure TBlocos.AbreBloco;
var
  Zero: LongInt;
begin
  if not ArqAberto then
  begin
    CriaTemp(Arq, Temp + '.$$1');
    ArqAberto := Erro = 0;
  end;
  if Erro <> 0 then Exit;
  InicioBloco := FilePos(Arq);
  RegsBloco := 0;
  NoBuf := 0;
  Zero := 0;
  BlockWrite(Arq, Zero, 4);         { corrigido em FechaBloco }
  Anota(IOResult);
end;

procedure TBlocos.Descarrega;
var
  N: Word;
begin
  if (NoBuf = 0) or (Erro <> 0) then Exit;
  BlockWrite(Arq, Buf^, NoBuf * TamReg, N);
  Anota(IOResult);
  if N <> NoBuf * TamReg then Anota(ErTempIncompleto);
  Inc(RegsBloco, NoBuf);
  NoBuf := 0;
end;

procedure TBlocos.PoeNoBloco(var R);
begin
  Move(R, Buf^[NoBuf * TamReg], TamReg);
  Inc(NoBuf);
  if NoBuf = RegsBuf then Descarrega;
end;

procedure TBlocos.FechaBloco;
begin
  Descarrega;
  if Erro <> 0 then Exit;
  Seek(Arq, InicioBloco);
  BlockWrite(Arq, RegsBloco, 4);
  Seek(Arq, FileSize(Arq));
  Anota(IOResult);
  Inc(QtdBlocos);
end;

{ ---------------- intercalacao ---------------- }

{ Intercala os Blocos de Origem, Vias de cada vez. Se couberem todos numa
  vez so, entrega o resultado; senao, grava blocos maiores em Arq. }
procedure TBlocos.Passada(Vias: Word; var Origem: file; Blocos: Integer);
var
  L: array[1..MaxVias] of TLeitor;
  Acum: PBytes;
  TemAcum, Final: Boolean;
  Proximo: LongInt;                 { inicio do proximo bloco em Origem }
  i, Usadas, Menor: Integer;

  procedure Enche(var X: TLeitor);
  var
    N, Lidos: Word;
  begin
    X.NaMemoria := 0;
    X.Atual := 0;
    if (X.NoDisco = 0) or (Erro <> 0) then Exit;
    if X.NoDisco < RegsBuf then N := X.NoDisco else N := RegsBuf;
    Seek(Origem, X.Pos);
    BlockRead(Origem, X.Buf^, N * TamReg, Lidos);
    Anota(IOResult);
    if Lidos <> N * TamReg then Anota(ErTempIncompleto);
    if Erro <> 0 then Exit;
    X.NaMemoria := N;
    Inc(X.Pos, Lidos);
    Dec(X.NoDisco, N);
  end;

  procedure Emite;
  begin
    if not TemAcum then Exit;
    if Final then Sai(Acum^) else PoeNoBloco(Acum^);
    TemAcum := False;
  end;

begin
  Inc(Passadas);
  Final := Blocos <= Vias;
  for i := 1 to Vias do GetMem(L[i].Buf, TamBuf);
  GetMem(Acum, TamReg);
  Proximo := 0;

  while (Blocos > 0) and (Erro = 0) do
  begin
    { abre os proximos blocos }
    Usadas := 0;
    while (Usadas < Vias) and (Blocos > 0) and (Erro = 0) do
    begin
      Inc(Usadas);
      Dec(Blocos);
      with L[Usadas] do
      begin
        Seek(Origem, Proximo);
        BlockRead(Origem, NoDisco, 4);
        Anota(IOResult);
        Pos := Proximo + 4;
        Proximo := Pos + NoDisco * TamReg;
      end;
      Enche(L[Usadas]);
    end;
    if not Final then AbreBloco;
    TemAcum := False;

    repeat
      { no empate vence o bloco mais antigo: mantem a ordem de chegada }
      Menor := 0;
      for i := 1 to Usadas do
        if L[i].Atual < L[i].NaMemoria then
          if Menor = 0 then Menor := i
          else if ComparaReg(L[i].Buf^[L[i].Atual * TamReg],
                    L[Menor].Buf^[L[Menor].Atual * TamReg]) < 0 then Menor := i;
      if Menor > 0 then
        with L[Menor] do
        begin
          if TemAcum then
            if not Junta(Acum^, Buf^[Atual * TamReg]) then Emite;
          if not TemAcum then
          begin
            Move(Buf^[Atual * TamReg], Acum^, TamReg);
            TemAcum := True;
          end;
          Inc(Atual);
          if Atual = NaMemoria then Enche(L[Menor]);
        end;
    until (Menor = 0) or (Erro <> 0);
    if Erro = 0 then Emite;
    if not Final then FechaBloco;
  end;

  FreeMem(Acum, TamReg);
  for i := Vias downto 1 do FreeMem(L[i].Buf, TamBuf);
end;

procedure TBlocos.Intercala;
var
  Origem: file;
  Vias, Quantos: Word;
  Par: Boolean;
  Nomes: array[Boolean] of string[70];
begin
  Vias := MaxVias;
  if Orcamento div TamBuf < Vias + 1 then Vias := Orcamento div TamBuf - 1;
  if Vias < 2 then Vias := 2;
  if MemAvail < LongInt(Vias) * TamBuf + TamReg then Anota(ErMemoria);
  Nomes[False] := Temp + '.$$1';
  Nomes[True] := Temp + '.$$2';
  Par := False;                     { onde estao os blocos }

  while (QtdBlocos > 0) and (Erro = 0) do
  begin
    Close(Arq);
    ArqAberto := False;
    Assign(Origem, Nomes[Par]);
    Reset(Origem, 1);
    Anota(IOResult);
    if Erro <> 0 then Exit;
    Quantos := QtdBlocos;
    QtdBlocos := 0;
    if Quantos > Vias then
    begin
      CriaTemp(Arq, Nomes[not Par]);
      ArqAberto := Erro = 0;
    end;
    if Erro = 0 then Passada(Vias, Origem, Quantos);
    Close(Origem);
    Erase(Origem);
    Anota(IOResult);
    Par := not Par;
  end;
end;

procedure TBlocos.Encerra;
begin
  if ArqAberto then
  begin
    Close(Arq);
    Erase(Arq);
    if IOResult <> 0 then;
    ArqAberto := False;
  end;
  if Buf <> nil then FreeMem(Buf, TamBuf);
  Buf := nil;
end;

end.
