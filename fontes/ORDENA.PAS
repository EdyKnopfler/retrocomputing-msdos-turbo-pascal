unit Ordena;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Ordenacao de qualquer quantidade de registros de tamanho fixo. Se couber na
  memoria, termina ali mesmo, sem arquivo temporario. Registros iguais saem
  na ordem em que chegaram.

    type
      TPorValor = object(TOrdenacao)
        function Compara(var A, B): Integer; virtual;    (<0, 0, >0)
        procedure Entrega(var R); virtual;
      end;

    O.Inicia(SizeOf(TVenda), 0, 'C:\TEMP');   (0 = toda a memoria livre)
    para cada registro: O.Poe(V);
    if not O.Termina then ... O.Erro          (chama Entrega em ordem) }
{$R-,S-,I-}

interface

uses Maquina, Blocos;

const
  MaxPedacos = 12;
  MaxRegsMemoria = 16000;

type
  TPonteiros = array[0..MaxRegsMemoria - 1] of Pointer;

  TOrdenacao = object(TBlocos)
    { interno }
    MaxRegs, Qtd, RegsPorPedaco: Word;
    P, Aux: ^TPonteiros;            { ordena os ponteiros, nao os registros }
    Pedacos: array[0..MaxPedacos - 1] of PBytes;
    QtdPedacos: Integer;

    constructor Inicia(ATamReg: Word; AMemoria: LongInt; ATemp: string);
    procedure Poe(var R);
    function Termina: Boolean;

    { quem usa define }
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;

    { interno }
    function ComparaReg(var A, B): Integer; virtual;
    procedure Sai(var R); virtual;
    procedure OrdenaMemoria;
    procedure GravaMemoria;
    procedure LiberaMemoria;
  end;

implementation

constructor TOrdenacao.Inicia(ATamReg: Word; AMemoria: LongInt; ATemp: string);
var
  N: LongInt;
  i: Word;
begin
  TBlocos.Prepara(ATamReg, AMemoria, ATemp);
  Qtd := 0;
  QtdPedacos := 0;
  MaxRegs := 0;
  P := nil;
  if Erro <> 0 then Exit;

  { cada registro custa o seu tamanho e 2 ponteiros }
  N := (Orcamento - TamBuf) div (LongInt(TamReg) + 2 * SizeOf(Pointer));
  if N > MaxRegsMemoria then N := MaxRegsMemoria;
  RegsPorPedaco := 60000 div TamReg;
  if N > LongInt(RegsPorPedaco) * MaxPedacos then
    N := LongInt(RegsPorPedaco) * MaxPedacos;
  { memoria picada: fica com o que cabe no maior pedaco livre }
  if N > MaxAvail div (LongInt(TamReg) + 2 * SizeOf(Pointer)) then
    N := MaxAvail div (LongInt(TamReg) + 2 * SizeOf(Pointer));
  if N < 2 then
  begin
    Anota(ErMemoria);
    Exit;
  end;
  MaxRegs := N;
  GetMem(P, MaxRegs * SizeOf(Pointer));
  GetMem(Aux, MaxRegs * SizeOf(Pointer));
  while N > 0 do
  begin
    if N < RegsPorPedaco then i := N else i := RegsPorPedaco;
    GetMem(Pedacos[QtdPedacos], i * TamReg);
    Inc(QtdPedacos);
    Dec(N, i);
  end;
  for i := 0 to MaxRegs - 1 do
    P^[i] := @Pedacos[i div RegsPorPedaco]^[(i mod RegsPorPedaco) * TamReg];
end;

function TOrdenacao.Compara(var A, B): Integer;
begin
  Compara := 0;
end;

procedure TOrdenacao.Entrega(var R);
begin
end;

function TOrdenacao.ComparaReg(var A, B): Integer;
begin
  ComparaReg := Compara(A, B);
end;

procedure TOrdenacao.Sai(var R);
begin
  Entrega(R);
end;

procedure TOrdenacao.Poe(var R);
begin
  if Erro <> 0 then Exit;
  if Qtd = MaxRegs then
  begin
    GravaMemoria;
    if Erro <> 0 then Exit;
  end;
  Move(R, P^[Qtd]^, TamReg);
  Inc(Qtd);
end;

{ Merge sort dos ponteiros: junta pares de trechos de 1, 2, 4, 8... }
procedure TOrdenacao.OrdenaMemoria;
var
  Trecho, Ini, Meio, Fim, i, j, k: Word;
  X: Pointer;
begin
  Trecho := 1;
  while Trecho < Qtd do
  begin
    Ini := 0;
    while Ini < Qtd do
    begin
      Meio := Ini + Trecho;
      if Meio > Qtd then Meio := Qtd;
      Fim := Meio + Trecho;
      if Fim > Qtd then Fim := Qtd;
      i := Ini;
      j := Meio;
      for k := Ini to Fim - 1 do
        if (j >= Fim) or ((i < Meio) and (Compara(P^[j]^, P^[i]^) >= 0)) then
        begin
          Aux^[k] := P^[i];
          Inc(i);
        end
        else
        begin
          Aux^[k] := P^[j];
          Inc(j);
        end;
      Ini := Fim;
    end;
    X := P;
    P := Aux;
    Aux := X;
    Trecho := Trecho * 2;
  end;
end;

procedure TOrdenacao.GravaMemoria;
var
  i: Word;
begin
  OrdenaMemoria;
  AbreBloco;
  if Erro = 0 then
    for i := 1 to Qtd do PoeNoBloco(P^[i - 1]^);
  FechaBloco;
  Qtd := 0;
end;

procedure TOrdenacao.LiberaMemoria;
var
  N: LongInt;
  i: Integer;
  T: Word;
begin
  if P = nil then Exit;
  for i := QtdPedacos - 1 downto 0 do
  begin
    N := MaxRegs - LongInt(i) * RegsPorPedaco;
    if N < RegsPorPedaco then T := N else T := RegsPorPedaco;
    FreeMem(Pedacos[i], T * TamReg);
  end;
  FreeMem(Aux, MaxRegs * SizeOf(Pointer));
  FreeMem(P, MaxRegs * SizeOf(Pointer));
  P := nil;
end;

function TOrdenacao.Termina: Boolean;
var
  i: Word;
begin
  if (Erro = 0) and (QtdBlocos = 0) then
  begin
    { coube tudo }
    OrdenaMemoria;
    for i := 1 to Qtd do Entrega(P^[i - 1]^);
    LiberaMemoria;
  end
  else
  begin
    if (Erro = 0) and (Qtd > 0) then GravaMemoria;
    LiberaMemoria;
    if Erro = 0 then Intercala;
  end;
  Encerra;
  Termina := Erro = 0;
end;

end.
