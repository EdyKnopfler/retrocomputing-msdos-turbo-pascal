program T_Ordena;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes da ordenacao externa e da agregacao. Temporarios em C:\T_ORD.$$? }
{$I-}

uses Maquina, Testes, RBTree, Blocos, Ordena, Agrega;

const
  Temp = Raiz + 'T_ORD';

type
  TReg = record
    Chave: Integer;
    Ordem: Integer;                 { de chegada }
  end;

  TPorChave = object(TOrdenacao)
    Saidas: Integer;
    Ant: TReg;
    Soma: LongInt;
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;

  TTotal = record
    Qtd: LongInt;
    Soma, Maior: LongInt;
  end;

  TGrupos = object(TAgregacao)
    Saidas: Integer;
    V: array[0..299] of TTotal;     { o que saiu, por grupo }
    Ant: Integer;
    procedure Combina(var Total, Valor); virtual;
    procedure Entrega(var Chave, Total); virtual;
  end;

  TCh = array[0..1] of Byte;

var
  O: TPorChave;
  G: TGrupos;
  Ref: array[0..299] of TTotal;
  Semente: LongInt;

function Sorteia(N: Word): Word;
begin
  Semente := (Semente * 75 + 74) mod 65537;
  Sorteia := Semente mod N;
end;

function Existe(Nome: string): Boolean;
var
  F: file;
begin
  Assign(F, Nome);
  Reset(F, 1);
  Existe := IOResult = 0;
  Close(F);
  if IOResult <> 0 then;
end;

function TPorChave.Compara(var A, B): Integer;
begin
  Compara := TReg(A).Chave - TReg(B).Chave;
end;

procedure TPorChave.Entrega(var R);
begin
  Inc(Saidas);
  Inc(Soma, TReg(R).Chave);
  if Saidas > 1 then
  begin
    Confere('em ordem', Ant.Chave <= TReg(R).Chave);
    if Ant.Chave = TReg(R).Chave then
      Confere('iguais na ordem de chegada', Ant.Ordem < TReg(R).Ordem);
  end;
  Ant := TReg(R);
end;

procedure TGrupos.Combina(var Total, Valor);
begin
  Inc(TTotal(Total).Qtd, TTotal(Valor).Qtd);
  Inc(TTotal(Total).Soma, TTotal(Valor).Soma);
  if TTotal(Valor).Maior > TTotal(Total).Maior then
    TTotal(Total).Maior := TTotal(Valor).Maior;
end;

procedure TGrupos.Entrega(var Chave, Total);
var
  K: Integer;
begin
  K := TCh(Chave)[0] * 256 + TCh(Chave)[1];
  Inc(Saidas);
  Confere('grupos em ordem, sem repetir', K > Ant);
  Ant := K;
  V[K] := TTotal(Total);
end;

{ Ordena N registros com chaves de 0 a Faixa-1 }
procedure RodaOrdem(N, Faixa: Integer; Memoria: LongInt);
var
  R: TReg;
  i: Integer;
  Soma, Antes: LongInt;
begin
  Antes := MemAvail;
  O.Inicia(SizeOf(TReg), Memoria, Temp);
  O.Saidas := 0;
  O.Soma := 0;
  Soma := 0;
  for i := 1 to N do
  begin
    R.Chave := Sorteia(Faixa);
    R.Ordem := i;
    Inc(Soma, R.Chave);
    O.Poe(R);
  end;
  Confere('termina', O.Termina);
  ConfereInt('erro', 0, O.Erro);
  ConfereInt('sairam todos', N, O.Saidas);
  ConfereInt('e os mesmos', Soma, O.Soma);
  ConfereInt('memoria devolvida', Antes, MemAvail);
  Confere('temporarios apagados',
    not Existe(Temp + '.$$1') and not Existe(Temp + '.$$2'));
end;

{ Agrega N valores em 300 grupos. EmOrdem: como as datas num relatorio }
procedure RodaGrupos(N: Integer; Memoria: LongInt; EmOrdem: Boolean);
var
  C: TCh;
  T: TTotal;
  i, K: Integer;
  Antes: LongInt;
  Iguais: Boolean;
begin
  Antes := MemAvail;
  FillChar(Ref, SizeOf(Ref), 0);
  G.Inicia(2, SizeOf(TTotal), Memoria, Temp);
  FillChar(G.V, SizeOf(G.V), 0);
  G.Saidas := 0;
  G.Ant := -1;
  for i := 1 to N do
  begin
    if EmOrdem then K := (LongInt(i) - 1) * 300 div N else K := Sorteia(300);
    C[0] := Hi(K);
    C[1] := Lo(K);
    T.Qtd := 1;
    T.Soma := Sorteia(10000);
    T.Maior := T.Soma;
    with Ref[K] do
    begin
      Inc(Qtd);
      Inc(Soma, T.Soma);
      if T.Soma > Maior then Maior := T.Soma;
    end;
    G.Poe(C, T);
  end;
  Confere('termina', G.Termina);
  Iguais := True;
  for K := 0 to 299 do
    if (Ref[K].Qtd <> G.V[K].Qtd) or (Ref[K].Soma <> G.V[K].Soma)
      or (Ref[K].Maior <> G.V[K].Maior) then Iguais := False;
  Confere('totais certos', Iguais);
  ConfereInt('memoria devolvida', Antes, MemAvail);
end;

{$F+}
procedure CabeNaMemoria;
begin
  Semente := 1;
  RodaOrdem(2000, 500, 0);
  ConfereInt('nenhuma passada no disco', 0, O.Passadas);
end;

procedure NaoCabe;
var
  S: string[10];
begin
  Semente := 2;
  RodaOrdem(3000, 500, 4000 + 1000 * SizeOf(Pointer));
  ConfereInt('uma passada', 1, O.Passadas);
  RodaOrdem(3000, 500, 1000);       { memoria ridicula }
  Confere('varias passadas', O.Passadas > 1);
  Str(O.Passadas, S);
  Nota('3000 registros com 1000 bytes: ' + S + ' passadas');
end;

procedure PoucosRegistros;
begin
  RodaOrdem(0, 10, 0);
  RodaOrdem(1, 10, 0);
end;

procedure GruposNaMemoria;
begin
  Semente := 3;
  RodaGrupos(3000, 0, False);
  ConfereInt('300 grupos', 300, G.Saidas);
  ConfereInt('nenhuma passada no disco', 0, G.Passadas);
end;

{ O mesmo resultado com memoria para uns poucos grupos }
procedure GruposNoDisco;
begin
  Semente := 3;
  RodaGrupos(3000, 4000, False);
  ConfereInt('300 grupos', 300, G.Saidas);
  Confere('usou o disco', G.Passadas > 0);
  Semente := 3;
  RodaGrupos(3000, 1000, False);
  ConfereInt('300 grupos', 300, G.Saidas);
  Confere('varias passadas', G.Passadas > 1);
end;

procedure ChavesEmOrdem;
begin
  Semente := 4;
  RodaGrupos(3000, 4000, True);
  ConfereInt('300 grupos', 300, G.Saidas);
end;

{ Memoria livre em dois pedacos: usa o que der, sem desistir }
procedure MemoriaPicada;
var
  Resto: array[1..12] of Pointer;
  Tam: array[1..12] of Word;
  A, B, C: Pointer;
  N: Integer;
begin
  Semente := 5;
  GetMem(A, 30000);
  GetMem(B, 16);
  GetMem(C, 30000);
  N := 0;
  while (MaxAvail > 1000) and (N < 12) do
  begin
    Inc(N);
    if MaxAvail > 60000 then Tam[N] := 60000 else Tam[N] := MaxAvail - 500;
    GetMem(Resto[N], Tam[N]);
  end;
  FreeMem(A, 30000);
  FreeMem(C, 30000);
{$IFNDEF FPC}                       { la, MaxAvail e igual a MemAvail }
  Confere('esta picada', MemAvail > MaxAvail + 20000);
{$ENDIF}
  RodaOrdem(3000, 500, 0);
  Confere('passou pelo disco', O.Passadas > 0);
  while N > 0 do
  begin
    FreeMem(Resto[N], Tam[N]);
    Dec(N);
  end;
  FreeMem(B, 16);
end;

procedure Excecoes;
var
  R: TReg;
  i: Integer;
begin
  { pasta que nao existe: so importa se precisar do disco }
  O.Inicia(SizeOf(TReg), 1000, Raiz + 'NAOTEM' + Barra + 'X');
  O.Saidas := 0;
  for i := 1 to 500 do O.Poe(R);
  Confere('Termina avisa', not O.Termina);
  ConfereInt('pasta que nao existe', ErSemPasta, O.Erro);
  ConfereInt('nada foi entregue', 0, O.Saidas);
  O.Inicia(SizeOf(TReg), 20, Temp);
  O.Poe(R);
  Confere('memoria insuficiente', not O.Termina);
  ConfereInt('erro', ErMemoria, O.Erro);
end;
{$F-}

begin
  Inicio('T_ORDENA');
  Caso('ordena na memoria', CabeNaMemoria);
  Caso('ordena no disco', NaoCabe);
  Caso('nenhum e um registro', PoucosRegistros);
  Caso('agrega na memoria', GruposNaMemoria);
  Caso('agrega no disco', GruposNoDisco);
  Caso('agrega chaves ja em ordem', ChavesEmOrdem);
  Caso('ordena com memoria picada', MemoriaPicada);
  Caso('excecoes simples', Excecoes);
  Fim;
end.
