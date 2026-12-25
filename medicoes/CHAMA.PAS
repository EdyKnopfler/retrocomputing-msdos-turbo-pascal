program Chama;
{$R-,S-}
const N = 30000;
type
  TCompara = function(var A, B): Integer;
  TMotor = record Tam: Word; Compara: TCompara end;
  PObj = ^TObj;
  TObj = object
    Tam: Word;
    constructor Init;
    function Compara(var A, B): Integer; virtual;
  end;
  PFilho = ^TFilho;
  TFilho = object(TObj)
    function Compara(var A, B): Integer; virtual;
  end;
var
  X, Y: LongInt; k, i, r: Integer; t, vazio: LongInt; O: PObj; F: PFilho; M: ^TMotor;
constructor TObj.Init; begin Tam := 4 end;
function TObj.Compara(var A, B): Integer; begin Compara := 0 end;
function TFilho.Compara(var A, B): Integer;
begin
  if LongInt(A) < LongInt(B) then Compara := -1
  else Compara := Ord(LongInt(A) > LongInt(B))
end;
function Perto(var A, B): Integer;
begin
  if LongInt(A) < LongInt(B) then Perto := -1
  else Perto := Ord(LongInt(A) > LongInt(B))
end;
{$F+}
function Longe(var A, B): Integer;
begin
  if LongInt(A) < LongInt(B) then Longe := -1
  else Longe := Ord(LongInt(A) > LongInt(B))
end;
{$F-}
function Tick: LongInt; begin Tick := MemL[$40:$6C] end;
procedure Zera; var z: LongInt; begin z := Tick; repeat until Tick <> z; t := Tick end;
procedure Rel(m: string);
begin WriteLn(m, (Tick - t - vazio) * 5492.54 / N:0:1, ' us') end;
begin
  X := 53510; Y := 70520; New(F, Init); O := F; New(M); M^.Tam := 4; M^.Compara := Longe;
  vazio := 0; Zera; for k := 1 to 10 do for i := 1 to N do r := 1; vazio := Tick - t;
  Zera; for k := 1 to 10 do for i := 1 to N do r := Perto(X, Y); Rel('direta:   ');
  Zera; for k := 1 to 10 do for i := 1 to N do r := M^.Compara(X, Y); Rel('ponteiro: ');
  Zera; for k := 1 to 10 do for i := 1 to N do r := O^.Compara(X, Y); Rel('virtual:  ');
  WriteLn(r)
end.
