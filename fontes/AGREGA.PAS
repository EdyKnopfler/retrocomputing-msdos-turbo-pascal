unit Agrega;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Agrupamento (o "group by"), como um map-reduce sem paralelismo. Cada valor
  e combinado na hora com o do seu grupo, numa red-black. Quando a memoria
  acaba, os agregados parciais vao em ordem para o disco e a arvore recomeca;
  no fim, os blocos sao intercalados e os parciais da mesma chave combinados.

  Por isso Combina tem que servir tambem para juntar dois parciais: soma,
  contagem, minimo e maximo servem; para media, guarde soma e contagem e
  divida em Entrega.

    type
      TTotais = record Qtd: LongInt; Centavos: Real end;
      TPorProduto = object(TAgregacao)
        procedure Combina(var Total, Valor); virtual;
        procedure Entrega(var Chave, Total); virtual;
      end;

    A.Inicia(13, SizeOf(TTotais), 0, 'C:\TEMP');   (0 = toda a memoria livre)
    para cada venda: A.Poe(Codigo, T);             (T = totais de uma venda)
    if not A.Termina then ... A.Erro }
{$R-,S-,I-}

interface

uses Blocos, RBTree;

type
  TAgregacao = object(TBlocos)
    { interno }
    Arv: TArvore;
    TamChave, TamValor: Word;

    constructor Inicia(ATamChave, ATamValor: Word; AMemoria: LongInt;
                       ATemp: string);
    procedure Poe(var Chave, Valor);
    function Termina: Boolean;      { chama Entrega em ordem de chave }

    { quem usa define }
    procedure Combina(var Total, Valor); virtual;
    procedure Entrega(var Chave, Total); virtual;

    { interno }
    function ComparaReg(var A, B): Integer; virtual;
    function Junta(var Acum, R): Boolean; virtual;
    procedure Sai(var R); virtual;
    procedure GravaArvore;
  end;

implementation

uses Chaves;

constructor TAgregacao.Inicia(ATamChave, ATamValor: Word; AMemoria: LongInt;
                              ATemp: string);
begin
  TBlocos.Prepara(ATamChave + ATamValor, AMemoria, ATemp);
  TamChave := ATamChave;
  TamValor := ATamValor;
  Arv.Inicia(TamChave, TamValor);
  if Erro <> 0 then Exit;
  Arv.MaxNos := (Orcamento - TamBuf) div
    (LongInt(Arv.TamNo) * Arv.NosPorBloco + SizeOf(Pointer)) * Arv.NosPorBloco;
  if Arv.MaxNos = 0 then
    Arv.MaxNos := (Orcamento - TamBuf) div Arv.TamNo;
  if Arv.MaxNos < 1 then Anota(ErMemoria);
end;

procedure TAgregacao.Combina(var Total, Valor);
begin
end;

procedure TAgregacao.Entrega(var Chave, Total);
begin
end;

procedure TAgregacao.Poe(var Chave, Valor);
var
  Criou: Boolean;
  P: Pointer;
begin
  if Erro <> 0 then Exit;
  P := Arv.Insere(Chave, Criou);
  if P = nil then                   { grupo novo, e nao ha mais lugar }
  begin
    GravaArvore;
    if Erro <> 0 then Exit;
    P := Arv.Insere(Chave, Criou);
    if P = nil then
    begin
      Anota(ErMemoria);
      Exit;
    end;
  end;
  if Criou then Move(Valor, P^, TamValor) else Combina(P^, Valor);
end;

{ No no da arvore, a chave e o valor ja estao juntos: e o registro do bloco }
procedure TAgregacao.GravaArvore;
var
  N: PNo;
begin
  AbreBloco;
  N := Arv.Primeiro;
  while (N <> nil) and (Erro = 0) do
  begin
    PoeNoBloco(Arv.ChaveDe(N)^);
    N := Arv.Proximo(N);
  end;
  FechaBloco;
  Arv.Esvazia;
end;

function TAgregacao.ComparaReg(var A, B): Integer;
begin
  ComparaReg := ComparaBytes(A, B, TamChave);
end;

function TAgregacao.Junta(var Acum, R): Boolean;
begin
  if ComparaBytes(Acum, R, TamChave) = 0 then
  begin
    Combina(TBytes(Acum)[TamChave], TBytes(R)[TamChave]);
    Junta := True;
  end
  else Junta := False;
end;

procedure TAgregacao.Sai(var R);
begin
  Entrega(R, TBytes(R)[TamChave]);
end;

function TAgregacao.Termina: Boolean;
var
  N: PNo;
begin
  if (Erro = 0) and (QtdBlocos = 0) then
  begin
    N := Arv.Primeiro;
    while N <> nil do
    begin
      Entrega(Arv.ChaveDe(N)^, Arv.ValorDe(N)^);
      N := Arv.Proximo(N);
    end;
    Arv.Esvazia;
  end
  else
  begin
    if Erro = 0 then GravaArvore;
    Arv.Esvazia;
    if Erro = 0 then Intercala;
  end;
  Encerra;
  Termina := Erro = 0;
end;

end.
