unit Maquina;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ O que depende da maquina e do sistema: no DOS, com o Turbo Pascal, e no
  Linux, com o Free Pascal. O resto do sistema e igual nos dois.

  Toda unit comeca com a mesma linha de IFDEF, que o Turbo Pascal pula:
    MODE TP            Integer de 16 bits, string de 255 letras;
    PACKRECORDS 1      registros sem buracos: os arquivos sao os mesmos;
    MINFPCONSTPREC 64  sem ela, 1.0 * Preco e feito com so 7 digitos. }

interface

{$IFDEF FPC}

const
  Barra = '/';
  Raiz = './';                      { onde os testes criam arquivos }
  ErSemPasta = 2;                   { IOResult de pasta que nao existe }

type
  TNomeArq = string[255];           { caminho de arquivo }

var
  { Nao ha mais MemAvail: quem mede a memoria para se ajustar a ela enxerga
    este tanto, menos o que ja usou }
  LimiteMemoria: LongInt;

function MemAvail: LongInt;
function MaxAvail: LongInt;

{$ELSE}

const
  Barra = '\';
  Raiz = 'C:\';
  ErSemPasta = 3;

type
  TNomeArq = string[66];

{$ENDIF}

{ Relogio, em 18,2 por segundo, como o do BIOS }
function Tiques: LongInt;

implementation

{$IFDEF FPC}

uses Dos;

function MemAvail: LongInt;
begin
  MemAvail := LimiteMemoria - LongInt(GetFPCHeapStatus.CurrHeapUsed);
end;

function MaxAvail: LongInt;
begin
  MaxAvail := MemAvail;
end;

function Tiques: LongInt;
var
  H, M, S, C: Word;
begin
  GetTime(H, M, S, C);
  Tiques := Round((LongInt(H) * 3600 + LongInt(M) * 60 + S + C / 100)
    * 18.2065);
end;

begin
  LimiteMemoria := 32000000;

{$ELSE}

function Tiques: LongInt;
begin
  Tiques := MemL[$40:$6C];
end;

{$ENDIF}

end.
