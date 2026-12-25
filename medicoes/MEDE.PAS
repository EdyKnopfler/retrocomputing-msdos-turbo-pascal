program Mede;
{$R-,S-}
const N = 5041;
type
  Chave = array[1..13] of Char;
  Bcd = array[1..7] of Char;
  AC = array[1..N] of Chave;
  AB = array[1..9000] of Bcd;
  AL = array[1..N] of LongInt;
  AW = array[1..N] of Word;
var
  C: ^AC; B: ^AB; E, D: ^AL; k: Chave; kb: Bcd; i, r, q: LongInt; t: LongInt; s: string; p: Word;
  achou: Boolean;
function Tick: LongInt; begin Tick := MemL[$40:$6C]; end;
procedure Rel(m: string; dt, buscas: LongInt);
begin WriteLn(m, ': ', dt*54.9254/buscas:0:2, ' ms por busca'); end;
procedure Mont(lo, hi: Integer; var raiz: LongInt);
var m: Integer;
begin
  if lo > hi then begin raiz := 0; Exit end;
  m := (lo+hi) div 2; raiz := m;
  Mont(lo, m-1, E^[m]); Mont(m+1, hi, D^[m]);
end;
procedure Busca;
begin
  achou := False;
  while (r <> 0) and not achou do
    if k = C^[r] then achou := True
    else if k < C^[r] then r := E^[r] else r := D^[r];
end;
begin
  WriteLn('MemAvail=', MemAvail, ' MaxAvail=', MaxAvail);
  New(C); New(E); New(D);
  WriteLn('Depois do cache de 5041 (chave 13 + 2 LongInt): ', MemAvail);
  for i := 1 to N do begin
    Str(i:13, s); for p := 1 to 13 do if s[p] = ' ' then s[p] := '0';
    Move(s[1], C^[i], 13); E^[i] := 0; D^[i] := (i+1) mod (N+1);
  end;
  k := C^[N]; t := Tick; for q := 1 to 10 do begin r := 1; Busca end;
  Rel('degenerada, ultima chave', Tick-t, 10);
  Mont(1, N, r);
  t := Tick; for q := 1 to 3000 do begin k := C^[(q*37) mod N + 1]; r := (1+N) div 2; Busca end;
  Rel('balanceada', Tick-t, 3000);
end.
