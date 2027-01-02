unit Queda;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Simulacao de queda de luz para os testes: depois de ComecaQueda(N), o DOS
  aceita N alteracoes no disco e recusa as seguintes, como se a maquina
  tivesse morrido ali. Contam as funcoes do INT 21h que gravam (40h), apagam
  (41h) e renomeiam (56h). Ler, criar e fechar continuam funcionando.

    ComecaQueda(N);
    ... a operacao que deve resistir ...
    ... fechar tudo AINDA com a queda ativa: paginas que nao chegaram ao DOS
        se perdem, como numa queda de verdade ...
    if TerminaQueda = 0 then;
    ... reabrir e conferir o que ficou no disco ...

  Entre as duas, nada de escrever na tela nem no log: tambem e funcao 40h.
  So existe no DOS. No Free Pascal nao faz nada, e quem usa pula o caso. }

interface

procedure ComecaQueda(N: Word);
{ Devolve quantas ainda passariam }
function TerminaQueda: Word;

implementation

{$IFDEF FPC}

procedure ComecaQueda(N: Word);
begin
end;

function TerminaQueda: Word;
begin
  TerminaQueda := 0;
end;

{$ELSE}

uses Dos;

const
  PosResta = 42;                    { contador, logo depois do codigo }

var
  Desvio: array[0..PosResta + 1] of Byte;   { rotina no lugar do INT 21h }
  Antigo: Pointer;

procedure ComecaQueda(N: Word);
const
  Codigo: array[0..41] of Byte = (
    $80, $FC, $40,                  {  0 cmp ah,40h           }
    $74, $0A,                       {  3 je 15                }
    $80, $FC, $41,                  {  5 cmp ah,41h           }
    $74, $05,                       {  8 je 15                }
    $80, $FC, $56,                  { 10 cmp ah,56h           }
    $75, $0D,                       { 13 jne 28               }
    $2E, $83, $3E, 0, 0, 0,         { 15 cmp cs:[Resta],0     }
    $74, $0A,                       { 21 je 33                }
    $2E, $FF, $0E, 0, 0,            { 23 dec cs:[Resta]       }
    $EA, 0, 0, 0, 0,                { 28 jmp far antigo       }
    $B8, $05, $00,                  { 33 mov ax,5             }
    $FB, $F9,                       { 36 sti; stc             }
    $CA, $02, $00,                  { 38 retf 2, com carry    }
    0);
var
  R: Word;
begin
  Move(Codigo, Desvio, SizeOf(Codigo));
  R := Ofs(Desvio) + PosResta;
  Move(R, Desvio[18], 2);
  Move(R, Desvio[26], 2);
  GetIntVec($21, Antigo);
  Move(Antigo, Desvio[29], 4);
  Move(N, Desvio[PosResta], 2);
  SetIntVec($21, @Desvio);
end;

function TerminaQueda: Word;
var
  R: Word;
begin
  SetIntVec($21, Antigo);
  Move(Desvio[PosResta], R, 2);
  TerminaQueda := R;
end;

{$ENDIF}

end.
