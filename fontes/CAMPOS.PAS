unit Campos;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Um campo de tela: guarda o texto, desenha e trata as teclas de edicao. Quem
  passa de um campo para outro e o TFormulario.

  Para um tipo novo, a subclasse redefine o que muda: AceitaTexto (o que pode
  ser digitado), Visivel e Coluna (como aparece), Problema (validacao). }
{$R-,S-}

interface

const
  MaxTexto = 78;

type
  TTexto = string[MaxTexto];

  PCampo = ^TCampo;
  TCampo = object
    Texto: TTexto;                  { o conteudo, sem mascara }
    Obrigatorio: Boolean;

    { interno }
    Rotulo: string[20];
    X, Y, Tam, Largura: Byte;
    Cursor: Byte;                   { quantos caracteres antes dele }
    Desloca: Byte;                  { colunas escondidas a esquerda }

    { ATam: maximo de caracteres. ALargura: colunas na tela; se for menor, o
      texto desliza }
    constructor Inicia(ARotulo: string; AX, AY, ATam, ALargura: Byte);

    { False = a tecla nao e do campo }
    function Trata(Tecla: Word; var Sobrepoe: Boolean): Boolean; virtual;
    procedure Desenha(Ativo: Boolean); virtual;
    procedure PoeCursor;
    procedure Entra;                { o campo ficou ativo: cursor no fim }

    function AceitaTexto(S: string): Boolean; virtual;
    function Converte(C: Char): Char; virtual;      { antes de aceitar }
    function Visivel: string; virtual;
    function Coluna(N: Byte): Byte; virtual;  { em Visivel, com N antes }
    function Problema: string; virtual;             { '' = esta valido }
  end;

  TCampoMaiusculas = object(TCampo)
    function Converte(C: Char): Char; virtual;
  end;

  { So numeros. Mascara como '999.999.999-99', ou '' }
  TCampoDigitos = object(TCampo)
    Mascara: string[30];
    constructor Inicia(ARotulo: string; AX, AY, ATam: Byte; AMascara: string);
    function AceitaTexto(S: string): Boolean; virtual;
    function Visivel: string; virtual;
    function Coluna(N: Byte): Byte; virtual;
    function Problema: string; virtual;
  end;

  { Ate 9999,999 }
  TCampoQuantidade = object(TCampo)
    constructor Inicia(ARotulo: string; AX, AY: Byte);
    function AceitaTexto(S: string): Boolean; virtual;
    function Converte(C: Char): Char; virtual;
    function Milesimos: LongInt;    { vazio = 1000 }
  end;

  { Ate 9999999,99. O ponto do teclado numerico vale como virgula }
  TCampoDinheiro = object(TCampo)
    constructor Inicia(ARotulo: string; AX, AY: Byte);
    function AceitaTexto(S: string): Boolean; virtual;
    function Converte(C: Char): Char; virtual;
    function Problema: string; virtual;
    function Centavos: LongInt;
    procedure PoeCentavos(V: LongInt);
  end;

implementation

uses Crt, Teclado;

{ ---------------- texto ---------------- }

constructor TCampo.Inicia(ARotulo: string; AX, AY, ATam, ALargura: Byte);
begin
  Rotulo := ARotulo;
  X := AX;
  Y := AY;
  if ATam > MaxTexto then ATam := MaxTexto;
  Tam := ATam;
  Largura := ALargura;
  Texto := '';
  Obrigatorio := False;
  Cursor := 0;
  Desloca := 0;
end;

procedure TCampo.Entra;
begin
  Cursor := Length(Texto);
end;

function TCampo.AceitaTexto(S: string): Boolean;
begin
  AceitaTexto := True;
end;

function TCampo.Converte(C: Char): Char;
begin
  Converte := C;
end;

function TCampo.Visivel: string;
begin
  Visivel := Texto;
end;

function TCampo.Coluna(N: Byte): Byte;
begin
  Coluna := N;
end;

function TCampo.Problema: string;
var
  i: Integer;
begin
  Problema := '';
  if not Obrigatorio then Exit;
  for i := 1 to Length(Texto) do
    if Texto[i] <> ' ' then Exit;
  Problema := 'preencha este campo';
end;

function TCampo.Trata(Tecla: Word; var Sobrepoe: Boolean): Boolean;
var
  S: string;

  procedure Muda(NovoCursor: Integer);
  begin
    if (Length(S) <= Tam) and AceitaTexto(S) then
    begin
      Texto := S;
      Cursor := NovoCursor;
    end;
  end;

begin
  Trata := True;
  S := Texto;
  case Tecla of
    TcEsq: if Cursor > 0 then Dec(Cursor);
    TcDir: if Cursor < Length(Texto) then Inc(Cursor);
    TcHome: Cursor := 0;
    TcEnd: Cursor := Length(Texto);
    TcIns: Sobrepoe := not Sobrepoe;
    TcDel:
      if Cursor < Length(S) then
      begin
        Delete(S, Cursor + 1, 1);
        Muda(Cursor);
      end;
    TcBack:
      if Cursor > 0 then
      begin
        Delete(S, Cursor, 1);
        Muda(Cursor - 1);
      end;
    32..255:
      begin
        if Sobrepoe then Delete(S, Cursor + 1, 1);
        Insert(Converte(Chr(Tecla)), S, Cursor + 1);
        Muda(Cursor + 1);
      end;
  else
    Trata := False;
  end;
end;

procedure TCampo.PoeCursor;
begin
  GotoXY(X + Length(Rotulo) + Coluna(Cursor) - Desloca, Y);
end;

{ Rotulo em X; o valor vem logo depois }
procedure TCampo.Desenha(Ativo: Boolean);
var
  S: string;
begin
  { no fim do texto o cursor ocupa uma coluna a mais }
  if not Ativo then Desloca := 0
  else if Coluna(Cursor) < Desloca then Desloca := Coluna(Cursor)
  else if Coluna(Cursor) > Desloca + Largura - 1 then
  begin
    if Length(Visivel) > Largura - 1 then
      Desloca := Coluna(Cursor) - Largura + 1;
  end;
  S := Copy(Visivel, Desloca + 1, Largura);
  while Length(S) < Largura do S := S + ' ';
  GotoXY(X, Y);
  TextColor(LightGray);
  TextBackground(Black);
  Write(Rotulo);
  if Ativo then
  begin
    TextColor(White);
    TextBackground(Blue);
  end
  else
  begin
    TextColor(Black);
    TextBackground(LightGray);
  end;
  Write(S);
  TextColor(LightGray);
  TextBackground(Black);
end;

function TCampoMaiusculas.Converte(C: Char): Char;
begin
  Converte := UpCase(C);
end;

{ ---------------- digitos ---------------- }

{ Uma coluna alem da mascara, para o cursor depois do ultimo }
constructor TCampoDigitos.Inicia(ARotulo: string; AX, AY, ATam: Byte;
                                 AMascara: string);
begin
  if AMascara = '' then TCampo.Inicia(ARotulo, AX, AY, ATam, ATam + 1)
  else TCampo.Inicia(ARotulo, AX, AY, ATam, Length(AMascara) + 1);
  Mascara := AMascara;
end;

function TCampoDigitos.AceitaTexto(S: string): Boolean;
var
  i: Integer;
begin
  AceitaTexto := False;
  for i := 1 to Length(S) do
    if (S[i] < '0') or (S[i] > '9') then Exit;
  AceitaTexto := True;
end;

function TCampoDigitos.Visivel: string;
var
  S: string;
  i, N: Integer;
begin
  if Mascara = '' then
  begin
    Visivel := Texto;
    Exit;
  end;
  S := Mascara;
  N := 0;
  for i := 1 to Length(S) do
    if S[i] = '9' then
    begin
      Inc(N);
      if N <= Length(Texto) then S[i] := Texto[N] else S[i] := ' ';
    end;
  Visivel := S;
end;

{ A coluna do digito seguinte: assim o cursor pula a pontuacao }
function TCampoDigitos.Coluna(N: Byte): Byte;
var
  i: Integer;
begin
  Coluna := N;
  if Mascara = '' then Exit;
  Coluna := Length(Mascara);
  for i := 1 to Length(Mascara) do
    if Mascara[i] = '9' then
    begin
      if N = 0 then
      begin
        Coluna := i - 1;
        Exit;
      end;
      Dec(N);
    end;
end;

{ Com mascara, ou vazio ou completo }
function TCampoDigitos.Problema: string;
var
  S: string;
begin
  S := TCampo.Problema;
  if (S = '') and (Mascara <> '') and (Texto <> '')
    and (Length(Texto) < Tam) then S := 'faltam digitos';
  Problema := S;
end;

{ ---------------- numero com virgula ---------------- }

function Decimal(var S: string; Inteiros, Casas: Integer): Boolean;
var
  i, V: Integer;
begin
  Decimal := False;
  V := Pos(',', S);
  for i := 1 to Length(S) do
    if (i <> V) and ((S[i] < '0') or (S[i] > '9')) then Exit;
  if V = 0 then Decimal := Length(S) <= Inteiros
  else Decimal := (V <= Inteiros + 1) and (Length(S) - V <= Casas);
end;

{ Sem a virgula: 1,5 com 3 casas = 1500 }
function SemVirgula(S: string; Casas: Integer): LongInt;
var
  V, E: Integer;
  N: LongInt;
begin
  if Pos(',', S) = 0 then S := S + ',';
  V := Pos(',', S);
  while Length(S) < V + Casas do S := S + '0';
  Delete(S, V, 1);
  Val(S, N, E);
  SemVirgula := N;
end;

constructor TCampoQuantidade.Inicia(ARotulo: string; AX, AY: Byte);
begin
  TCampo.Inicia(ARotulo, AX, AY, 8, 9);
end;

function TCampoQuantidade.Converte(C: Char): Char;
begin
  if C = '.' then Converte := ',' else Converte := C;
end;

function TCampoQuantidade.AceitaTexto(S: string): Boolean;
begin
  AceitaTexto := Decimal(S, 4, 3);
end;

function TCampoQuantidade.Milesimos: LongInt;
begin
  if Texto = '' then Milesimos := 1000 else Milesimos := SemVirgula(Texto, 3);
end;

{ ---------------- dinheiro ---------------- }

constructor TCampoDinheiro.Inicia(ARotulo: string; AX, AY: Byte);
begin
  TCampo.Inicia(ARotulo, AX, AY, 10, 11);
end;

function TCampoDinheiro.Converte(C: Char): Char;
begin
  if C = '.' then Converte := ',' else Converte := C;
end;

function TCampoDinheiro.AceitaTexto(S: string): Boolean;
begin
  AceitaTexto := Decimal(S, 7, 2);
end;

function TCampoDinheiro.Centavos: LongInt;
begin
  Centavos := SemVirgula(Texto, 2);
end;

procedure TCampoDinheiro.PoeCentavos(V: LongInt);
var
  S: string;
begin
  Str(V, S);
  while Length(S) < 3 do S := '0' + S;
  Insert(',', S, Length(S) - 1);
  Texto := S;
end;

function TCampoDinheiro.Problema: string;
begin
  if Obrigatorio and (Centavos = 0) then
    Problema := 'informe um valor maior que zero'
  else Problema := '';
end;

end.
