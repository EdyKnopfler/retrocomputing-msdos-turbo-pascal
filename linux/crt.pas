unit Crt;
{ No lugar da unit Crt do Free Pascal, no Linux. So o que a lojinha usa, e com
  duas diferencas:

    - o programa trabalha com um byte por letra, na pagina de codigo escolhida
      em UsaPagina, como no DOS; a conversao de e para a codificacao do
      terminal, em geral UTF-8, e feita aqui, com as tabelas do Free Pascal;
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

{ Pagina de codigo do programa: 437 (a do comeco), 850, 860, 1252, 28591
  (ISO-8859-1) ou 28605 (ISO-8859-15). False se for outra: nada muda }
function UsaPagina(N: Word): Boolean;
{ Codificacao do terminal: 'UTF-8' (a do comeco) ou um dos numeros acima }
function UsaTerminal(S: string): Boolean;

implementation

uses BaseUnix, Unix, TermIO, Dos, CharSet, CP437, CP850, CP860, CP1252, CP8859_1,
  CP8859_15;

var
  Mostrada: TTela;                  { o que o terminal ja tem }
  X0, Y0: Integer;                  { cursor }
  TelaCheia, Terminal: Boolean;
  Original: TermIOS;
  Cru: Boolean;
  Guardada: Char;                   { segunda parte de uma tecla; #255 = nada }
  SaidaAnterior: Pointer;

type
  TTabela = array[128..255] of Word;          { em Unicode; 0 = nao usado }

var
  Dentro, Fora: TTabela;            { do programa e do terminal }
  Utf8: Boolean;                    { o terminal; Fora nao vale }

function LeTabela(N: Word; var T: TTabela): Boolean;
var
  M: PUnicodeMap;
  i: Integer;
begin
  M := GetMap(N);
  LeTabela := M <> nil;
  if M = nil then Exit;
  for i := 128 to 255 do
    if M^.Map[i].Flag = umf_unused then T[i] := 0
    else T[i] := M^.Map[i].Unicode;
end;

function UsaPagina(N: Word): Boolean;
begin
  UsaPagina := LeTabela(N, Dentro);
end;

function UsaTerminal(S: string): Boolean;
var
  N: Word;
  Erro: Integer;
  i: Integer;
begin
  for i := 1 to Length(S) do S[i] := UpCase(S[i]);
  UsaTerminal := True;
  if (S = 'UTF-8') or (S = 'UTF8') then Utf8 := True
  else
  begin
    Val(S, N, Erro);
    if Erro <> 0 then UsaTerminal := False
    else if LeTabela(N, Fora) then Utf8 := False
    else UsaTerminal := False;
  end;
end;

{ Posicao de U na tabela; #0 = la nao existe }
function Procura(var T: TTabela; U: LongInt): Char;
var
  i: Integer;
begin
  Procura := #0;
  if U < 128 then Exit;
  for i := 128 to 255 do
    if T[i] = U then
    begin
      Procura := Chr(i);
      Exit;
    end;
end;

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

function ProTerminal(C: Char): string;
var
  U: Word;
begin
  if C < #128 then
  begin
    if C < ' ' then ProTerminal := ' ' else ProTerminal := C;
    Exit;
  end;
  U := Dentro[Ord(C)];
  if not Utf8 then C := Procura(Fora, U);
  if (U = 0) or (C = #0) then ProTerminal := '?'
  else if not Utf8 then ProTerminal := C
  else if U < $800 then ProTerminal := Chr($C0 or (U shr 6)) + Chr($80 or (U and 63))
  else ProTerminal := Chr($E0 or (U shr 12)) + Chr($80 or ((U shr 6) and 63))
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
        Manda(ProTerminal(Tela[Y, X].C));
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
      if C in [#7, #8, #10, #13] then Manda(C) else Manda(ProTerminal(C));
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

{ Caractere do terminal que comeca com C, na pagina do programa; #0 = la nao
  existe }
function DoTerminal(C: Char): Char;
var
  U: LongInt;
  N, i: Integer;
begin
  DoTerminal := #0;
  if not Utf8 then
  begin
    DoTerminal := Procura(Dentro, Fora[Ord(C)]);
    Exit;
  end;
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
  DoTerminal := Procura(Dentro, U);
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
      C := DoTerminal(C);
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
  if UsaPagina(437) then;
  Utf8 := True;
  FillChar(Tela, SizeOf(Tela), 0);
  TextRec(Output).InOutFunc := @Escreve;
  TextRec(Output).FlushFunc := @Escreve;
  SaidaAnterior := ExitProc;
  ExitProc := @AoSair;
end.
