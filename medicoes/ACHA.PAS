program Acha;
{$R-,S-}
const N = 700; Q = 3000; M = 1024;
type
  PQ = ^TQ;
  TQ = record Chave: LongInt; Esq, Dir, Prox: PQ end;
var
  V: array[1..N] of PQ; H: array[0..M-1] of PQ; Ordem: array[1..N] of Word;
  Raiz, P: PQ; i, j, x, r, falhas: Integer; k, t: LongInt;
function Tick: LongInt; begin Tick := MemL[$40:$6C] end;
procedure Zera; var z: LongInt; begin z := Tick; repeat until Tick <> z; t := Tick end;
procedure Rel(m: string; c: Integer); begin WriteLn(m, (Tick-t)*54.9254/c:0:3, ' ms') end;
function Linear(k: LongInt): PQ;
var i: Integer;
begin i := 1; while (i <= N) and (V[i]^.Chave <> k) do Inc(i);
  if i > N then Linear := nil else Linear := V[i] end;
function Arv(k: LongInt): PQ;
var p: PQ;
begin p := Raiz;
  while (p <> nil) and (p^.Chave <> k) do if k < p^.Chave then p := p^.Esq else p := p^.Dir;
  Arv := p end;
function Hash(k: LongInt): PQ;
var p: PQ;
begin p := H[(Word(k) + Word(k shr 24) * 157) and (M-1)];
  while (p <> nil) and (p^.Chave <> k) do p := p^.Prox;
  Hash := p end;
procedure Insere(n: PQ);
var p: ^PQ;
begin n^.Esq := nil; n^.Dir := nil; p := @Raiz;
  while p^ <> nil do if n^.Chave < p^^.Chave then p := @p^^.Esq else p := @p^^.Dir;
  p^ := n end;
function Ch(i: Integer): LongInt; { 2 arquivos, paginas em sequencia }
begin Ch := (LongInt(1 + i mod 2) shl 24) + i div 2 end;
begin
  falhas := 0; FillChar(H, SizeOf(H), 0);
  for i := 1 to N do begin New(V[i]); V[i]^.Chave := Ch(i); Ordem[i] := i;
    x := (Word(V[i]^.Chave) + Word(V[i]^.Chave shr 24) * 157) and (M-1);
    V[i]^.Prox := H[x]; H[x] := V[i] end;
  Zera; for i := 1 to 1000 do begin k := Ch(LongInt(i)*37 mod N + 1);
    if Linear(k)^.Chave <> k then Inc(falhas) end;
  Rel('linear:             ', 1000);
  Raiz := nil; for i := 1 to N do Insere(V[i]);
  Zera; for i := 1 to 1000 do begin k := Ch(LongInt(i)*37 mod N + 1);
    if Arv(k)^.Chave <> k then Inc(falhas) end;
  Rel('arvore, em sequencia: ', 1000);
  RandSeed := 42; for i := N downto 2 do begin j := Random(i)+1; x := Ordem[i]; 
    Ordem[i] := Ordem[j]; Ordem[j] := x end;
  Raiz := nil; for i := 1 to N do Insere(V[Ordem[i]]);
  Zera; for r := 1 to 4 do for i := 1 to Q do begin k := Ch(LongInt(i)*37 mod N + 1);
    if Arv(k)^.Chave <> k then Inc(falhas) end;
  Rel('arvore, embaralhada:  ', 4*Q);
  Zera; for r := 1 to 4 do for i := 1 to Q do begin k := Ch(LongInt(i)*37 mod N + 1);
    if Hash(k)^.Chave <> k then Inc(falhas) end;
  Rel('hash:                 ', 4*Q);
  WriteLn('falhas ', falhas)
end.
