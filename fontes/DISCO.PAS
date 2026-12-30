unit Disco;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Gravacao forcada: o DOS so devolve o controle com os dados e o tamanho do
  arquivo ja no disco. }
{$R-,S-}

interface

{ F: arquivo aberto, com ou sem tipo (nao serve para Text).
  Devolve 0 ou o codigo de erro do DOS. }
function ForcaDisco(var F): Integer;

{$IFNDEF FPC}
{ As duas formas usadas por ForcaDisco. Commit exige DOS 3.30 }
function ForcaPorCommit(var F): Integer;
function ForcaPorDup(var F): Integer;
{$ENDIF}

implementation

{$IFDEF FPC}

uses BaseUnix, Unix, Dos;

function ForcaDisco(var F): Integer;
begin
  if fpFSync(FileRec(F).Handle) = 0 then ForcaDisco := 0
  else ForcaDisco := fpGetErrno;
end;

{$ELSE}

uses Dos;

function Chama(var R: Registers): Integer;
begin
  MsDos(R);
  if Odd(R.Flags) then Chama := R.AX else Chama := 0;   { bit 0 = carry }
end;

function ForcaPorCommit(var F): Integer;
var
  R: Registers;
begin
  R.AH := $68;
  R.BX := FileRec(F).Handle;
  ForcaPorCommit := Chama(R);
end;

{ Fechar uma copia do handle atualiza o disco sem fechar o original }
function ForcaPorDup(var F): Integer;
var
  R: Registers;
  E: Integer;
begin
  R.AH := $45;
  R.BX := FileRec(F).Handle;
  E := Chama(R);
  if E = 0 then
  begin
    R.BX := R.AX;
    R.AH := $3E;
    E := Chama(R);
  end;
  ForcaPorDup := E;
end;

function ForcaDisco(var F): Integer;
var
  V: Word;
begin
  V := DosVersion;                  { principal no byte baixo }
  if Lo(V) * 256 + Hi(V) >= $031E then ForcaDisco := ForcaPorCommit(F)
  else ForcaDisco := ForcaPorDup(F);
end;

{$ENDIF}

end.
