unit Chaves;
{ Comparacao de chaves: sequencias de N bytes, do mais para o menos
  significativo. Textos de tamanho fixo ja ordenam certo assim. }
{$R-,S-}

interface

{ Devolve -1, 0 ou 1 }
function ComparaBytes(var A, B; N: Word): Integer;

{ Texto como chave: maiusculas, com espacos ate Tam. Uma string direto nao
  serve, porque o primeiro byte dela e o tamanho }
procedure ChaveTexto(S: string; var Chave; Tam: Word);

implementation

type
  TBytes = array[0..65520] of Byte;

function ComparaBytes(var A, B; N: Word): Integer;
var
  i: Word;
begin
  i := 0;
  while (i < N) and (TBytes(A)[i] = TBytes(B)[i]) do Inc(i);
  if i = N then ComparaBytes := 0
  else if TBytes(A)[i] < TBytes(B)[i] then ComparaBytes := -1
  else ComparaBytes := 1;
end;

procedure ChaveTexto(S: string; var Chave; Tam: Word);
var
  C: array[1..255] of Char absolute Chave;
  i: Word;
begin
  for i := 1 to Tam do
    if i <= Length(S) then C[i] := UpCase(S[i]) else C[i] := ' ';
end;

end.
