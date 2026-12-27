unit Digitos;
{ Digitos verificadores. S tem so numeros. }

interface

function CpfValido(S: string): Boolean;     { 11 digitos }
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

function CpfValido(S: string): Boolean;
var
  N, i, Soma: Integer;
begin
  CpfValido := False;
  if (Length(S) <> 11) or TodosIguais(S) then Exit;
  for N := 9 to 10 do               { confere o digito N + 1 }
  begin
    Soma := 0;
    for i := 1 to N do Inc(Soma, (Ord(S[i]) - 48) * (N + 2 - i));
    if Soma * 10 mod 11 mod 10 <> Ord(S[N + 1]) - 48 then Exit;
  end;
  CpfValido := True;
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
