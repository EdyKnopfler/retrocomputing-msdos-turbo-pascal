unit Config;
{ Arquivo de configuracao, com linhas  Nome=valor. Linhas com ; no comeco sao
  comentarios. O que faltar, ou o arquivo inteiro, fica com o valor padrao. }

interface

type
  TConfig = object
    Arquivo: string[66];
    procedure Inicia(AArquivo: string);
    function Texto(Nome, Padrao: string): string;
    function Numero(Nome: string; Padrao, Minimo, Maximo: LongInt): LongInt;
  end;

implementation

function Maiusculo(S: string): string;
var
  i: Integer;
begin
  for i := 1 to Length(S) do S[i] := UpCase(S[i]);
  Maiusculo := S;
end;

function Apara(S: string): string;
begin
  while (S <> '') and (S[1] = ' ') do Delete(S, 1, 1);
  while (S <> '') and (S[Length(S)] = ' ') do Dec(S[0]);
  Apara := S;
end;

procedure TConfig.Inicia(AArquivo: string);
begin
  Arquivo := AArquivo;
end;

{$I-}
function TConfig.Texto(Nome, Padrao: string): string;
var
  F: Text;
  S: string;
  i: Integer;
begin
  Texto := Padrao;
  Assign(F, Arquivo);
  Reset(F);
  if IOResult <> 0 then Exit;
  while not Eof(F) do
  begin
    ReadLn(F, S);
    i := Pos('=', S);
    if (i > 0) and (S[1] <> ';') then
      if Maiusculo(Apara(Copy(S, 1, i - 1))) = Maiusculo(Nome) then
        Texto := Apara(Copy(S, i + 1, 255));
  end;
  Close(F);
  if IOResult <> 0 then;
end;
{$I+}

{ Fora dos limites, vale o limite; se nao for numero, o padrao }
function TConfig.Numero(Nome: string; Padrao, Minimo, Maximo: LongInt): LongInt;
var
  V: LongInt;
  Erro: Integer;
begin
  Val(Texto(Nome, ''), V, Erro);
  if Erro <> 0 then V := Padrao;
  if V < Minimo then V := Minimo;
  if V > Maximo then V := Maximo;
  Numero := V;
end;

end.
