unit Teclado;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Leitura de teclas por um objeto, para os testes poderem digitar sozinhos:
  basta uma subclasse com outro Le. }

interface

const
  { teclas comuns: o proprio caractere. As especiais: 256 + codigo }
  TcBack = 8;
  TcTab = 9;
  TcEnter = 13;
  TcEsc = 27;
  TcShiftTab = 256 + 15;
  TcF2 = 256 + 60;
  TcF10 = 256 + 68;
  TcHome = 256 + 71;
  TcCima = 256 + 72;
  TcPgUp = 256 + 73;
  TcEsq = 256 + 75;
  TcDir = 256 + 77;
  TcEnd = 256 + 79;
  TcBaixo = 256 + 80;
  TcPgDn = 256 + 81;
  TcIns = 256 + 82;
  TcDel = 256 + 83;

type
  PTeclado = ^TTeclado;
  TTeclado = object
    constructor Inicia;
    function Le: Word; virtual;
  end;

implementation

uses Crt;

constructor TTeclado.Inicia;
begin
end;

function TTeclado.Le: Word;
var
  C: Char;
begin
  C := ReadKey;
  if C = #0 then Le := 256 + Ord(ReadKey) else Le := Ord(C);
end;

end.
