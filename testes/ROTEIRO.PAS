unit Roteiro;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Para testar telas: um teclado que digita sozinho, e leitura do que aparece. }

interface

uses Teclado;

type
  { Digita o roteiro. Entre chaves, tecla especial: E D C B = setas, H = Home,
    F = End, I = Ins, X = Del, A = Backspace, T = Tab, R = Shift-Tab,
    N = Enter, S = Esc, G = F10, P = PgUp, V = PgDn, 2 = F2 }
  TRoteiro = object(TTeclado)
    Texto: string;
    Pos: Integer;
    Acabou: Boolean;                { faltou tecla: o formulario nao saiu }
    procedure Digita(S: string);
    function Le: Word; virtual;
    function Certo: Boolean;        { nem faltou nem sobrou tecla }
  end;

{ O que esta na tela, a partir da coluna X da linha Y }
function NaTela(X, Y, N: Byte): string;
function CorNaTela(X, Y: Byte): Byte;       { fundo * 16 + letra }

implementation

{$IFDEF FPC}
uses Crt;
{$ENDIF}

procedure TRoteiro.Digita(S: string);
begin
  Texto := S;
  Pos := 0;
  Acabou := False;
end;

function TRoteiro.Le: Word;
begin
  if Pos >= Length(Texto) then
  begin
    { sai de qualquer jeito: Esc, S, Esc, S... }
    Acabou := True;
    Inc(Pos);
    if Odd(Pos - Length(Texto)) then Le := TcEsc else Le := Ord('S');
    Exit;
  end;
  Inc(Pos);
  if Texto[Pos] <> '{' then
  begin
    Le := Ord(Texto[Pos]);
    Exit;
  end;
  case Texto[Pos + 1] of
    'E': Le := TcEsq;
    'D': Le := TcDir;
    'C': Le := TcCima;
    'B': Le := TcBaixo;
    'H': Le := TcHome;
    'F': Le := TcEnd;
    'I': Le := TcIns;
    'X': Le := TcDel;
    'A': Le := TcBack;
    'T': Le := TcTab;
    'R': Le := TcShiftTab;
    'N': Le := TcEnter;
    'S': Le := TcEsc;
    'G': Le := TcF10;
    '2': Le := TcF2;
    'P': Le := TcPgUp;
    'V': Le := TcPgDn;
  end;
  Inc(Pos, 2);
end;

function TRoteiro.Certo: Boolean;
begin
  Certo := not Acabou and (Pos = Length(Texto));
end;

function NaTela(X, Y, N: Byte): string;
var
  S: string;
  i: Integer;
begin
  S := '';
  for i := 0 to N - 1 do
{$IFDEF FPC}
    S := S + Tela[Y, X + i].C;
{$ELSE}
    S := S + Chr(Mem[$B800:((Y - 1) * 80 + X - 1 + i) * 2]);
{$ENDIF}
  NaTela := S;
end;

function CorNaTela(X, Y: Byte): Byte;
begin
{$IFDEF FPC}
  CorNaTela := Tela[Y, X].Cor;
{$ELSE}
  CorNaTela := Mem[$B800:((Y - 1) * 80 + X - 1) * 2 + 1];
{$ENDIF}
end;

end.
