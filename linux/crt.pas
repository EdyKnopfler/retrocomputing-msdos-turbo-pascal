unit Crt;
{ No lugar da unit Crt do Free Pascal, no Linux. So o que a lojinha usa, e com
  duas diferencas:

    - o programa trabalha com um byte por letra, na pagina 850, como no DOS; a
      conversao de e para o UTF-8 do terminal e feita aqui;
    - a tela, 80 x 25, fica guardada em Tela, para os testes poderem conferir.
      No DOS eles leem a memoria de video.

  Ate o primeiro ClrScr ou GotoXY, o que se escreve sai corrido, como em
  qualquer programa de terminal. Se a saida nao for um terminal, a tela so
  existe na memoria. }
{$MODE TP}{$PACKRECORDS 1}

interface

const
  Black = 0;
  Blue = 1;
  Green = 2;
  Cyan = 3;
  Red = 4;
  Magenta = 5;
  Brown = 6;
  LightGray = 7;
  DarkGray = 8;
  LightBlue = 9;
  LightGreen = 10;
  LightCyan = 11;
  LightRed = 12;
  LightMagenta = 13;
  Yellow = 14;
  White = 15;

type
  TCelula = record
    C: Char;
    Cor: Byte;                      { como no DOS: fundo * 16 + letra }
  end;
  TTela = array[1..25, 1..80] of TCelula;

var
  Tela: TTela;
  TextAttr: Byte;
  CheckBreak: Boolean;              { sem efeito }

procedure ClrScr;
procedure ClrEol;
procedure GotoXY(X, Y: Byte);
function WhereX: Byte;
function WhereY: Byte;
procedure TextColor(Cor: Byte);
procedure TextBackground(Cor: Byte);
{ Especiais em duas partes, #0 e o codigo, como no DOS }
function ReadKey: Char;
procedure FormaCursor(Bloco: Boolean);

implementation

uses BaseUnix, Unix, TermIO, Dos;

const
  Unicode: array[128..255] of Word = (
    $00C7, $00FC, $00E9, $00E2, $00E4, $00E0, $00E5, $00E7,
    $00EA, $00EB, $00E8, $00EF, $00EE, $00EC, $00C4, $00C5,
    $00C9, $00E6, $00C6, $00F4, $00F6, $00F2, $00FB, $00F9,
    $00FF, $00D6, $00DC, $00F8, $00A3, $00D8, $00D7, $0192,
    $00E1, $00ED, $00F3, $00FA, $00F1, $00D1, $00AA, $00BA,
    $00BF, $00AE, $00AC, $00BD, $00BC, $00A1, $00AB, $00BB,
    $2591, $2592, $2593, $2502, $2524, $00C1, $00C2, $00C0,
    $00A9, $2563, $2551, $2557, $255D, $00A2, $00A5, $2510,
    $2514, $2534, $252C, $251C, $2500, $253C, $00E3, $00C3,
    $255A, $2554, $2569, $2566, $2560, $2550, $256C, $00A4,
    $00F0, $00D0, $00CA, $00CB, $00C8, $0131, $00CD, $00CE,
    $00CF, $2518, $250C, $2588, $2584, $00A6, $00CC, $2580,
    $00D3, $00DF, $00D4, $00D2, $00F5, $00D5, $00B5, $00FE,
    $00DE, $00DA, $00DB, $00D9, $00FD, $00DD, $00AF, $00B4,
    $00AD, $00B1, $2017, $00BE, $00B6, $00A7, $00F7, $00B8,
    $00B0, $00A8, $00B7, $00B9, $00B3, $00B2, $25A0, $00A0);

var
  Mostrada: TTela;                  { o que o terminal ja tem }
  X0, Y0: Integer;                  { cursor }
  TelaCheia, Terminal: Boolean;
  Original: TermIOS;
  Cru: Boolean;
  Guardada: Char;                   { segunda parte de uma tecla; #255 = nada }
  SaidaAnterior: Pointer;

{ ---------------- saida ---------------- }

procedure Manda(S: string);
var
  Falta, Foi, i: LongInt;
begin
  Falta := Length(S);
  i := 1;
  while Falta > 0 do
  begin
    Foi := fpWrite(1, @S[i], Falta);
    if Foi <= 0 then Exit;
    Inc(i, Foi);
    Dec(Falta, Foi);
  end;
end;

function EmUtf8(C: Char): string;
var
  U: Word;
begin
  if C < #128 then
  begin
    if C < ' ' then EmUtf8 := ' ' else EmUtf8 := C;
    Exit;
  end;
  U := Unicode[Ord(C)];
  if U < $800 then EmUtf8 := Chr($C0 or (U shr 6)) + Chr($80 or (U and 63))
  else EmUtf8 := Chr($E0 or (U shr 12)) + Chr($80 or ((U shr 6) and 63))
    + Chr($80 or (U and 63));
end;

function Num(V: Integer): string;
var
  S: string[6];
begin
  Str(V, S);
  Num := S;
end;

{ O DOS e o terminal numeram as cores em ordens diferentes }
function CorAnsi(Cor: Byte): string;
const
  Ordem: array[0..7] of Byte = (0, 4, 2, 6, 1, 5, 3, 7);
var
  L: Integer;
begin
  L := 30 + Ordem[Cor and 7];
  if Cor and 8 <> 0 then Inc(L, 60);
  CorAnsi := #27'[' + Num(L) + ';' + Num(40 + Ordem[(Cor shr 4) and 7]) + 'm';
end;

{ Manda so as celulas que mudaram }
procedure Atualiza;
var
  X, Y, UltX, UltY: Integer;
  Cor: Integer;
begin
  if not (TelaCheia and Terminal) then Exit;
  Cor := -1;
  UltX := 0;
  UltY := 0;
  for Y := 1 to 25 do
    for X := 1 to 80 do
      if (Tela[Y, X].C <> Mostrada[Y, X].C)
        or (Tela[Y, X].Cor <> Mostrada[Y, X].Cor) then
      begin
        if (Y <> UltY) or (X <> UltX + 1) then
          Manda(#27'[' + Num(Y) + ';' + Num(X) + 'H');
        if Tela[Y, X].Cor <> Cor then
        begin
          Cor := Tela[Y, X].Cor;
          Manda(CorAnsi(Cor));
        end;
        Manda(EmUtf8(Tela[Y, X].C));
        Mostrada[Y, X] := Tela[Y, X];
        UltX := X;
        UltY := Y;
      end;
  Manda(#27'[' + Num(Y0) + ';' + Num(X0) + 'H');
end;

procedure Limpa(Y, X: Integer);
begin
  for X := X to 80 do
  begin
    Tela[Y, X].C := ' ';
    Tela[Y, X].Cor := TextAttr;
  end;
end;

procedure DesceLinha;
begin
  if Y0 < 25 then Inc(Y0)
  else
  begin
    Move(Tela[2], Tela[1], SizeOf(Tela) - SizeOf(Tela[1]));
    Limpa(25, 1);
  end;
end;

procedure PoeLetra(C: Char);
begin
  case C of
    #7: ;
    #8: if X0 > 1 then Dec(X0);
    #10: DesceLinha;
    #13: X0 := 1;
  else
    Tela[Y0, X0].C := C;
    Tela[Y0, X0].Cor := TextAttr;
    Inc(X0);
    if X0 > 80 then
    begin
      X0 := 1;
      DesceLinha;
    end;
  end;
end;

{ Tudo que Write e WriteLn mandam para Output passa por aqui }
procedure Escreve(var F: TextRec);
var
  i: LongInt;
  C: Char;
begin
  for i := 0 to F.BufPos - 1 do
  begin
    C := F.BufPtr^[i];
    if not TelaCheia then
      if C in [#7, #8, #10, #13] then Manda(C) else Manda(EmUtf8(C));
    { no Linux, WriteLn so manda #10 }
    if C = #10 then X0 := 1;
    PoeLetra(C);
  end;
  F.BufPos := 0;
  Atualiza;
end;

procedure Entra;
begin
  if TelaCheia then Exit;
  TelaCheia := True;
  FillChar(Mostrada, SizeOf(Mostrada), 0);
  if Terminal then Manda(#27'[0m'#27'[2J');
end;

procedure ClrScr;
var
  Y: Integer;
begin
  Entra;
  for Y := 1 to 25 do Limpa(Y, 1);
  X0 := 1;
  Y0 := 1;
  Atualiza;
end;

procedure ClrEol;
begin
  Limpa(Y0, X0);
  if TelaCheia then Atualiza else if Terminal then Manda(#27'[K');
end;

procedure GotoXY(X, Y: Byte);
begin
  if (X < 1) or (X > 80) or (Y < 1) or (Y > 25) then Exit;
  Entra;
  X0 := X;
  Y0 := Y;
  Atualiza;
end;

function WhereX: Byte;
begin
  WhereX := X0;
end;

function WhereY: Byte;
begin
  WhereY := Y0;
end;

procedure TextColor(Cor: Byte);
begin
  TextAttr := (TextAttr and $F0) or (Cor and $0F);
end;

procedure TextBackground(Cor: Byte);
begin
  TextAttr := (TextAttr and $0F) or ((Cor and 7) shl 4);
end;

procedure FormaCursor(Bloco: Boolean);
begin
  if not (TelaCheia and Terminal) then Exit;
  if Bloco then Manda(#27'[2 q') else Manda(#27'[4 q');
end;

{ ---------------- teclado ---------------- }

procedure ModoCru(Sim: Boolean);
var
  T: TermIOS;
begin
  if Sim = Cru then Exit;
  if Sim then
  begin
    if TCGetAttr(0, Original) <> 0 then Exit;
    T := Original;
    CFMakeRaw(T);
    T.c_oflag := Original.c_oflag;
    TCSetAttr(0, TCSANOW, T);
  end
  else TCSetAttr(0, TCSANOW, Original);
  Cru := Sim;
end;

{ Espera ate Ms milesimos; -1 = para sempre }
function TemByte(Ms: LongInt): Boolean;
var
  P: TPollFd;
begin
  P.fd := 0;
  P.events := POLLIN;
  P.revents := 0;
  TemByte := fpPoll(@P, 1, Ms) > 0;
end;

function LeByte: Char;
var
  C: Char;
begin
  if fpRead(0, @C, 1) <> 1 then Halt(1);      { o terminal foi fechado }
  LeByte := C;
end;

{ O que vem depois do Esc: '[A', 'OQ', '[21~'... }
function Especial(S: string): Char;
begin
  if S[1] = 'O' then S[1] := '[';
  if S = '[A' then Especial := #72
  else if S = '[B' then Especial := #80
  else if S = '[C' then Especial := #77
  else if S = '[D' then Especial := #75
  else if (S = '[H') or (S = '[1~') or (S = '[7~') then Especial := #71
  else if (S = '[F') or (S = '[4~') or (S = '[8~') then Especial := #79
  else if S = '[2~' then Especial := #82
  else if S = '[3~' then Especial := #83
  else if S = '[5~' then Especial := #73
  else if S = '[6~' then Especial := #81
  else if S = '[Z' then Especial := #15
  else if (S = '[Q') or (S = '[12~') or (S = '[[B') then Especial := #60
  else if S = '[21~' then Especial := #68
  else Especial := #0;
end;

{ Caractere em UTF-8 que comeca com C, na pagina 850; #0 = la nao existe }
function DeUtf8(C: Char): Char;
var
  U: LongInt;
  N, i: Integer;
begin
  DeUtf8 := #0;
  if C < #$C0 then Exit;
  if C < #$E0 then
  begin
    U := Ord(C) and 31;
    N := 1;
  end
  else if C < #$F0 then
  begin
    U := Ord(C) and 15;
    N := 2;
  end
  else
  begin
    U := 0;
    N := 3;
  end;
  for i := 1 to N do U := U shl 6 or (Ord(LeByte) and 63);
  for i := 128 to 255 do
    if Unicode[i] = U then DeUtf8 := Chr(i);
end;

function ReadKey: Char;
var
  C: Char;
  S: string[10];
begin
  if Guardada <> #255 then
  begin
    ReadKey := Guardada;
    Guardada := #255;
    Exit;
  end;
  Flush(Output);
  Atualiza;
  ModoCru(True);
  repeat
    C := LeByte;
    if C = #127 then C := #8
    else if C = #10 then C := #13
    else if C = #19 then            { Ctrl-S = F10, que alguns terminais usam }
    begin
      C := #0;
      Guardada := #68;
    end
    else if (C = #27) and TemByte(50) then
    begin
      S := '';
      repeat
        S := S + LeByte;
      until (Length(S) = 10) or not TemByte(0)
        or ((Length(S) > 1) and (S[Length(S)] in ['A'..'Z', '~']));
      C := #0;
      Guardada := Especial(S);
      if Guardada = #0 then Guardada := #255;
    end
    else if C > #127 then
    begin
      C := DeUtf8(C);
      if C <> #0 then Break;
    end;
  until (C <> #0) or (Guardada <> #255);
  if not TelaCheia then ModoCru(False);       { deixa o Ctrl-C funcionar }
  ReadKey := C;
end;

{ ---------------- comeco e fim ---------------- }

{$F+}
procedure AoSair;
begin
  ExitProc := SaidaAnterior;
  Flush(Output);
  Atualiza;
  if TelaCheia and Terminal then
    Manda(#27'[0m'#27'[0 q'#27'[' + Num(Y0) + ';' + Num(X0) + 'H'#13#10);
  ModoCru(False);
end;
{$F-}

begin
  TextAttr := LightGray;
  CheckBreak := True;
  X0 := 1;
  Y0 := 1;
  TelaCheia := False;
  Cru := False;
  Guardada := #255;
  Terminal := IsATTY(1) = 1;
  FillChar(Tela, SizeOf(Tela), 0);
  TextRec(Output).InOutFunc := @Escreve;
  TextRec(Output).FlushFunc := @Escreve;
  SaidaAnterior := ExitProc;
  ExitProc := @AoSair;
end.
