unit Lista;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Lista rolavel numa parte da tela. Cada item e uma linha de texto, do jeito
  que a subclasse quiser. So as linhas visiveis ficam na memoria: as outras a
  subclasse vai buscar, uma a uma, para cima ou para baixo.

  Cada item tem um numero (Id) que o identifica para a subclasse. }
{$R-,S-}

interface

uses Teclado;

const
  MaxLinhas = 25;

type
  TLista = object
    X, Y, Largura, Altura: Byte;
    Qtd, Atual: Integer;            { linhas em uso, e a selecionada }
    Id: array[1..MaxLinhas] of LongInt;
    Linha: array[1..MaxLinhas] of string[80];

    { interno }
    Teclas: PTeclado;

    constructor Inicia(ATeclas: PTeclado; AX, AY, ALargura, AAltura: Byte);

    { cada subclasse define. False = nao ha }
    function Primeiro(var AId: LongInt; var S: string): Boolean; virtual;
    { Troca AId pelo seguinte ou pelo anterior }
    function Vizinho(Adiante: Boolean; var AId: LongInt;
                     var S: string): Boolean; virtual;

    { Teclas que saem da lista: Enter e Esc. A subclasse pode por outras }
    function Encerra(T: Word): Boolean; virtual;

    { Vai para o comeco. False = lista vazia }
    function Carrega: Boolean;
    { Depois de Carrega. True: a escolha e Id[Atual]; False = Esc }
    function Executa: Boolean;
    { So desenha. Com Atual = 0, sem marcar nenhum }
    procedure Mostra;

    { interno }
    procedure Desenha(i: Integer);
    function Anda(Adiante: Boolean; var Rolou: Boolean): Boolean;
  end;

{ Texto com N colunas, encostado de um lado }
function Esquerda(S: string; N: Byte): string;
function Direita(S: string; N: Byte): string;

implementation

uses Crt;

const
  ErMetodoAbstrato = 211;

function Esquerda(S: string; N: Byte): string;
begin
  while Length(S) < N do S := S + ' ';
  Esquerda := Copy(S, 1, N);
end;

function Direita(S: string; N: Byte): string;
begin
  while Length(S) < N do S := ' ' + S;
  Direita := Copy(S, 1, N);
end;

constructor TLista.Inicia(ATeclas: PTeclado; AX, AY, ALargura,
                          AAltura: Byte);
begin
  Teclas := ATeclas;
  X := AX;
  Y := AY;
  Largura := ALargura;
  if AAltura > MaxLinhas then AAltura := MaxLinhas;
  Altura := AAltura;
  Qtd := 0;
  Atual := 1;
end;

function TLista.Primeiro(var AId: LongInt; var S: string): Boolean;
begin
  RunError(ErMetodoAbstrato);
end;

function TLista.Vizinho(Adiante: Boolean; var AId: LongInt;
                        var S: string): Boolean;
begin
  RunError(ErMetodoAbstrato);
end;

function TLista.Encerra(T: Word): Boolean;
begin
  Encerra := (T = TcEnter) or (T = TcEsc);
end;

function TLista.Carrega: Boolean;
var
  Num: LongInt;
  S: string;
  Tem: Boolean;
begin
  Qtd := 0;
  Atual := 1;
  Tem := Primeiro(Num, S);
  while Tem do
  begin
    Inc(Qtd);
    Id[Qtd] := Num;
    Linha[Qtd] := S;
    Tem := False;
    if Qtd < Altura then Tem := Vizinho(True, Num, S);
  end;
  Carrega := Qtd > 0;
end;

procedure TLista.Desenha(i: Integer);
begin
  GotoXY(X, Y + i - 1);
  if i = Atual then
  begin
    TextColor(White);
    TextBackground(Blue);
  end;
  if i <= Qtd then Write(Esquerda(' ' + Linha[i], Largura))
  else Write('': Largura);
  TextColor(LightGray);
  TextBackground(Black);
end;

procedure TLista.Mostra;
var
  i: Integer;
begin
  for i := 1 to Altura do Desenha(i);
end;

{ Uma linha. Rolou = True se a janela mudou }
function TLista.Anda(Adiante: Boolean; var Rolou: Boolean): Boolean;
var
  Num: LongInt;
  S: string;
begin
  Anda := True;
  if Adiante and (Atual < Qtd) then Inc(Atual)
  else if not Adiante and (Atual > 1) then Dec(Atual)
  else
  begin
    Num := Id[Atual];
    if not Vizinho(Adiante, Num, S) then
    begin
      Anda := False;
      Exit;
    end;
    if Adiante then
    begin
      Move(Id[2], Id[1], (Qtd - 1) * SizeOf(Id[1]));
      Move(Linha[2], Linha[1], (Qtd - 1) * SizeOf(Linha[1]));
    end
    else
    begin
      if Qtd < Altura then Inc(Qtd);
      Move(Id[1], Id[2], (Qtd - 1) * SizeOf(Id[1]));
      Move(Linha[1], Linha[2], (Qtd - 1) * SizeOf(Linha[1]));
    end;
    Id[Atual] := Num;
    Linha[Atual] := S;
    Rolou := True;
  end;
end;

function TLista.Executa: Boolean;
var
  T: Word;
  N, Antes: Integer;
  Rolou: Boolean;
begin
  Rolou := True;
  Antes := Atual;
  repeat
    if Rolou then Mostra
    else if Antes <> Atual then
    begin
      Desenha(Antes);
      Desenha(Atual);
    end;
    GotoXY(X, Y + Atual - 1);
    T := Teclas^.Le;
    Rolou := False;
    Antes := Atual;
    N := 0;
    case T of
      TcCima, TcBaixo: N := 1;
      TcPgUp, TcPgDn: N := Altura;
      TcHome: Rolou := Carrega;
    end;
    while N > 0 do
      if Anda((T = TcBaixo) or (T = TcPgDn), Rolou) then Dec(N) else N := 0;
  until Encerra(T) or (Qtd = 0);
  Executa := (T <> TcEsc) and (Qtd > 0);
end;

end.
