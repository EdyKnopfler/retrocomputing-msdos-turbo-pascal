unit Digitos;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Digitos verificadores. S tem so numeros. }

interface

function CpfValido(S: string): Boolean;     { 11 digitos }
function CpfCompleto(S: string): string;    { 9 digitos: poe os dois finais }
function EanValido(S: string): Boolean;     { 13; EAN-8 com zeros a esquerda }

implementation

function TodosIguais(var S: string): Boolean;
var
  i: Integer;
begin
  TodosIguais := False;
  for i := 2 to Length(S) do
    if S[i] <> S[1] then Exit;
  TodosIguais := True;
end;

{ O verificador dos N primeiros }
function DigitoCpf(var S: string; N: Integer): Char;
var
  i, Soma: Integer;
begin
  Soma := 0;
  for i := 1 to N do Inc(Soma, (Ord(S[i]) - 48) * (N + 2 - i));
  DigitoCpf := Chr(48 + Soma * 10 mod 11 mod 10);
end;

function CpfCompleto(S: string): string;
begin
  S := S + DigitoCpf(S, 9);
  CpfCompleto := S + DigitoCpf(S, 10);
end;

function CpfValido(S: string): Boolean;
begin
  CpfValido := False;
  if (Length(S) <> 11) or TodosIguais(S) then Exit;
  CpfValido := (S[10] = DigitoCpf(S, 9)) and (S[11] = DigitoCpf(S, 10));
end;

function EanValido(S: string): Boolean;
var
  i, Soma: Integer;
begin
  EanValido := False;
  if (Length(S) <> 13) or TodosIguais(S) then Exit;
  Soma := 0;
  for i := 1 to 13 do
    if Odd(i) then Inc(Soma, Ord(S[i]) - 48)
    else Inc(Soma, (Ord(S[i]) - 48) * 3);
  EanValido := Soma mod 10 = 0;
end;

end.
