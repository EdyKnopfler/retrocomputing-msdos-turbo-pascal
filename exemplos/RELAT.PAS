program Relat;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Produtos mais vendidos, a partir de um CSV  "nome",codigo,valor

    RELAT vendas1.csv         usa toda a memoria livre
    RELAT vendas1.csv 8000    com so 8000 bytes, passando pelo disco

  Sao dois trabalhos encadeados: agrega por produto e ordena pelo total.
  Resultado completo em RELAT.TXT; os 10 primeiros, na tela. }

uses Maquina, RBTree, Blocos, Ordena, Agrega;

type
  TCodigo = array[1..4] of Char;
  TTotais = record
    Qtd: LongInt;
    Centavos: Real;                 { inteiro, mas pode passar do LongInt }
  end;
  TLinha = record
    Codigo: TCodigo;
    T: TTotais;
  end;

  TMaisVendidos = object(TOrdenacao)
    Posicao: Integer;
    Geral: TTotais;
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;

  TPorProduto = object(TAgregacao)
    Grupos: Integer;
    procedure Combina(var Total, Valor); virtual;
    procedure Entrega(var Chave, Total); virtual;
  end;

var
  Vendas: TPorProduto;
  Ordem: TMaisVendidos;
  Entrada, Saida: Text;
  BufEntrada: array[1..8192] of Char;
  Memoria, T0: LongInt;
  Lidas: LongInt;

procedure TPorProduto.Combina(var Total, Valor);
begin
  with TTotais(Total) do
  begin
    Qtd := Qtd + TTotais(Valor).Qtd;
    Centavos := Centavos + TTotais(Valor).Centavos;
  end;
end;

{ A saida da agregacao e a entrada da ordenacao }
procedure TPorProduto.Entrega(var Chave, Total);
var
  L: TLinha;
begin
  Inc(Grupos);
  Move(Chave, L.Codigo, SizeOf(L.Codigo));
  L.T := TTotais(Total);
  Ordem.Poe(L);
end;

function TMaisVendidos.Compara(var A, B): Integer;      { maior primeiro }
begin
  if TLinha(A).T.Centavos > TLinha(B).T.Centavos then Compara := -1
  else Compara := Ord(TLinha(A).T.Centavos < TLinha(B).T.Centavos);
end;

procedure TMaisVendidos.Entrega(var R);
begin
  Inc(Posicao);
  with TLinha(R) do
  begin
    Geral.Qtd := Geral.Qtd + T.Qtd;
    Geral.Centavos := Geral.Centavos + T.Centavos;
    WriteLn(Saida, Codigo, T.Qtd:6, T.Centavos / 100:14:2);
    if Posicao <= 10 then
      WriteLn(Posicao:3, '.  ', Codigo, T.Qtd:6, T.Centavos / 100:14:2);
  end;
end;

{ "Nome",4122,797.11 -> codigo e centavos. False = linha fora do formato }
function Separa(S: string; var C: TCodigo; var Centavos: Real): Boolean;
var
  i, Erro: Integer;
  V: LongInt;
begin
  Separa := False;
  i := Length(S);
  while (i > 0) and (S[i] <> '"') do Dec(i);
  if (i = 0) or (Length(S) < i + 7) or (S[i + 6] <> ',') then Exit;
  Move(S[i + 2], C, 4);
  S := Copy(S, i + 7, 20);
  i := Pos('.', S);
  if i = 0 then S := S + '00'
  else
  begin
    S := Copy(S + '00', 1, i + 2);
    Delete(S, i, 1);
  end;
  Val(S, V, Erro);
  Centavos := V;
  Separa := Erro = 0;
end;

procedure Le;
var
  S: string;
  C: TCodigo;
  T: TTotais;
begin
  T.Qtd := 1;
  while not Eof(Entrada) do
  begin
    ReadLn(Entrada, S);
    if Separa(S, C, T.Centavos) then
    begin
      Inc(Lidas);
      Vendas.Poe(C, T);
    end;
  end;
end;

procedure Confira(Ok: Boolean; Erro: Integer; Onde: string);
begin
  if Ok then Exit;
  WriteLn('Erro ', Erro, ' na ', Onde);
  Halt(1);
end;

var
  E: Integer;
begin
  Memoria := 0;
  if ParamCount > 1 then Val(ParamStr(2), Memoria, E);
  Assign(Entrada, ParamStr(1));
  SetTextBuf(Entrada, BufEntrada);
  Reset(Entrada);
  Assign(Saida, 'RELAT.TXT');
  Rewrite(Saida);
  T0 := Tiques;

  { as duas convivem na memoria: metade para cada uma }
  if Memoria = 0 then Memoria := MemoriaLivre;
  Lidas := 0;
  Vendas.Inicia(SizeOf(TCodigo), SizeOf(TTotais), Memoria div 2, 'C:\VENDAS');
  Vendas.Grupos := 0;
  Le;
  Ordem.Inicia(SizeOf(TLinha), Memoria div 2, 'C:\ORDEM');
  Ordem.Posicao := 0;
  Ordem.Geral.Qtd := 0;
  Ordem.Geral.Centavos := 0;
  Confira(Vendas.Termina, Vendas.Erro, 'agregacao');
  Confira(Ordem.Termina, Ordem.Erro, 'ordenacao');

  WriteLn('Vendas: ', Lidas, '   Produtos: ', Vendas.Grupos,
    '   Total: ', Ordem.Geral.Centavos / 100:0:2);
  WriteLn('Passadas no disco: agregacao ', Vendas.Passadas, ', ordenacao ',
    Ordem.Passadas);
  WriteLn('Tempo: ', (Tiques - T0) * 0.0549254:0:1, ' s');
  Close(Entrada);
  Close(Saida);
end.
