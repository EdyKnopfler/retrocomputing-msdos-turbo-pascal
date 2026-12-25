program M2;
{$R-,S-}
type
  TVenda = record Produto: array[1..13] of Char; Centavos: LongInt end;
  TBytes = array[0..65520] of Byte;
  PBytes = ^TBytes;
  { ---- records + ponteiros ---- }
  TCompara = function(Ctx: Pointer; var A, B): Integer;
  TMotorR = record Tam, Qtd: Word; Buf: PBytes; Ctx: Pointer; Compara: TCompara end;
  PRelR = ^TRelR;
  TRelR = record Conta: LongInt; Ord: TMotorR end;
  { ---- objetos ---- }
  TMotorO = object
    Tam, Qtd: Word; Buf: PBytes;
    constructor Init;
    function Compara(var A, B): Integer; virtual;
    procedure Roda; procedure Ordena;
  end;
  TRelO = object(TMotorO)
    Conta: LongInt;
    function Compara(var A, B): Integer; virtual;
  end;
var RR: TRelR; RO: TRelO; t: LongInt; X, Y: TVenda;
function Tick: LongInt; begin Tick := MemL[$40:$6C] end;
procedure Zera; var z: LongInt; begin z := Tick; repeat until Tick <> z; t := Tick end;
{$F+}
function PorValor(Ctx: Pointer; var A, B): Integer;
begin
  Inc(PRelR(Ctx)^.Conta);
  if TVenda(A).Centavos < TVenda(B).Centavos then PorValor := -1
  else PorValor := Ord(TVenda(A).Centavos > TVenda(B).Centavos)
end;
{$F-}
constructor TMotorO.Init; begin Tam := SizeOf(TVenda); Qtd := 0 end;
function TMotorO.Compara(var A, B): Integer; begin Compara := 0 end;
function TRelO.Compara(var A, B): Integer;
begin
  Inc(Conta);
  if TVenda(A).Centavos < TVenda(B).Centavos then Compara := -1
  else Compara := Ord(TVenda(A).Centavos > TVenda(B).Centavos)
end;
procedure RodaR(var O: TMotorR);
var k, i, r: Integer;
begin for k := 1 to 10 do for i := 1 to 30000 do r := O.Compara(O.Ctx, X, Y) end;
procedure TMotorO.Roda;
var k, i, r: Integer;
begin for k := 1 to 10 do for i := 1 to 30000 do r := Compara(X, Y) end;
procedure OrdenaR(var O: TMotorR);
var g, i, j, T: Word;
begin
  T := O.Tam; g := O.Qtd div 2;
  while g > 0 do begin
    for i := g + 1 to O.Qtd do begin
      Move(O.Buf^[i * T], O.Buf^[0], T); j := i;
      while (j > g) and (O.Compara(O.Ctx, O.Buf^[(j-g) * T], O.Buf^[0]) > 0) do begin
        Move(O.Buf^[(j-g) * T], O.Buf^[j * T], T); Dec(j, g) end;
      Move(O.Buf^[0], O.Buf^[j * T], T)
    end; g := g div 2 end
end;
procedure TMotorO.Ordena;
var g, i, j, T: Word;
begin
  T := Tam; g := Qtd div 2;
  while g > 0 do begin
    for i := g + 1 to Qtd do begin
      Move(Buf^[i * T], Buf^[0], T); j := i;
      while (j > g) and (Compara(Buf^[(j-g) * T], Buf^[0]) > 0) do begin
        Move(Buf^[(j-g) * T], Buf^[j * T], T); Dec(j, g) end;
      Move(Buf^[0], Buf^[j * T], T)
    end; g := g div 2 end
end;
procedure Prepara(Reg: Word);
begin
  X.Centavos := 53510; Y.Centavos := 70520;
  RR.Conta := 0; RR.Ord.Tam := SizeOf(TVenda); RR.Ord.Ctx := @RR; RR.Ord.Compara := PorValor;
  RO.Init; RO.Conta := 0;
  GetMem(RR.Ord.Buf, (Reg+1) * SizeOf(TVenda)); GetMem(RO.Buf, (Reg+1) * SizeOf(TVenda))
end;
const N = 3500;
var i: Word; V: TVenda; ruim: Word;
procedure Rel(m: string); begin WriteLn(m, (Tick-t) * 0.0549254:0:2, ' s') end;
begin
  Prepara(N); RandSeed := 42;
  for i := 1 to N do begin V.Centavos := Random(30000) * LongInt(7);
    Move(V, RR.Ord.Buf^[i*17], 17); Move(V, RO.Buf^[i*17], 17) end;
  RR.Ord.Qtd := N; RO.Qtd := N;
  Zera; OrdenaR(RR.Ord); Rel('record+ponteiro: ');
  Zera; RO.Ordena; Rel('objeto virtual:  ');
  ruim := 0;
  for i := 1 to N do begin
    if i > 1 then Y := V;
    Move(RR.Ord.Buf^[i*17], V, 17); Move(RO.Buf^[i*17], X, 17);
    if X.Centavos <> V.Centavos then Inc(ruim);
    if (i > 1) and (V.Centavos < Y.Centavos) then Inc(ruim)
  end;
  WriteLn('comparacoes ', RR.Conta, ' ', RO.Conta, ' erros ', ruim)
end.
