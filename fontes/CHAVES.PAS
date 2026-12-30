unit Chaves;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Comparacao de chaves: sequencias de N bytes, do mais para o menos
  significativo. Textos de tamanho fixo ja ordenam certo assim. }
{$R-,S-}

interface

{ Devolve -1, 0 ou 1 }
function ComparaBytes(var A, B; N: Word): Integer;

{ Texto em chave de tamanho fixo, com espacos ate Tam. Uma string direto nao
  serve: o primeiro byte dela e o tamanho }
procedure ChaveTexto(S: string; var Chave; Tam: Word);

implementation

type
  TBytes = array[0..65520] of Byte;

{$IFDEF FPC}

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

{$ELSE}

{ O mesmo que a de cima, em instrucoes do processador: e o miolo de toda busca
  e ordenacao }
function ComparaBytes(var A, B; N: Word): Integer;
var
  R: Integer;
begin
  inline(
    $1E/                            { push ds }
    $FC/                            { cld }
    $C5/$76/<A/                     { lds si, A }
    $C4/$7E/<B/                     { les di, B }
    $8B/$4E/<N/                     { mov cx, N }
    $31/$C0/                        { xor ax, ax    (com N = 0, da igual) }
    $F3/$A6/                        { repe cmpsb }
    $74/$05/                        { je fim }
    $40/                            { inc ax        A maior: 1 }
    $77/$02/                        { ja fim }
    $48/$48/                        { dec ax, 2x    A menor: -1 }
    $1F/                            { fim: pop ds }
    $89/$46/<R);                    { mov R, ax }
  ComparaBytes := R;
end;

{$ENDIF}

procedure ChaveTexto(S: string; var Chave; Tam: Word);
begin
  FillChar(Chave, Tam, ' ');
  if Length(S) < Tam then Tam := Length(S);
  Move(S[1], Chave, Tam);
end;

end.
