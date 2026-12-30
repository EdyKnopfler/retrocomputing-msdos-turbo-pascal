program Semeia;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Enche a base com as vendas de um CSV, como se tivessem sido digitadas:

    SEMEIA vendas1.csv 202610

  O mes nao pode ter vendas ainda. Usa o LOJINHA.CFG da pasta do programa. }

uses Maquina, Crt, Loja, Vendas, Cadastro, Semear;

type
  TMostra = object(TSemeador)
    procedure Andamento(Dia: Integer); virtual;
  end;

var
  L: TLoja;
  Relogio: TRelogio;
  S: TMostra;
  D: TDia;
  Mes: TMes;
  T: LongInt;

function Segundos: LongInt;
begin
  Segundos := Round((Tiques - T) / 18.2065);
end;

procedure TMostra.Andamento(Dia: Integer);
begin
  Write(#13'Dia ', Dia: 2, ': ', Lidas, ' itens, ', QtdVendas, ' vendas, ',
    NovosClientes, ' clientes e ', NovosProdutos, ' produtos novos, ',
    Segundos, ' s ');
end;

function MesValido: Boolean;
var
  i: Integer;
begin
  MesValido := False;
  if Length(ParamStr(2)) <> 6 then Exit;
  for i := 1 to 6 do
    if not (Mes[i] in ['0'..'9']) then Exit;
  MesValido := (Copy(Mes, 5, 2) >= '01') and (Copy(Mes, 5, 2) <= '12');
end;

begin
  Mes := ParamStr(2);
  if (ParamCount <> 2) or not MesValido then
  begin
    WriteLn('Uso: SEMEIA arquivo.csv AAAAMM     (ex.: SEMEIA vendas1.csv 202610)');
    Halt(1);
  end;
  Relogio.Inicia;
  L.Abre(@Relogio);
  if L.Clientes.PrecisaReindexar or L.Produtos.PrecisaReindexar
    or L.Dias.PrecisaReindexar then
  begin
    WriteLn('Os indices precisam ser refeitos: rode a Manutencao na lojinha');
    L.Fecha;
    Halt(1);
  end;
  S.Inicia(@L.Clientes, @L.Produtos, @L.Vendas, L.Pagina);
  WriteLn('Semeando ', Mes, ' em ', L.Pasta);
  T := Tiques;
  if S.Semeia(ParamStr(1), Mes) then
  begin
    WriteLn;
    if L.Dias.DoMes(Mes, D) then;
    WriteLn('Soma do CSV:      ', Centavos(S.Soma): 14);
    WriteLn('Soma dos dias:    ', Centavos(D.Total): 14);
    if D.Total = S.Soma then WriteLn('Conferem.') else WriteLn('NAO CONFEREM!');
  end
  else
  begin
    WriteLn;
    case S.Erro of
      2, 3: WriteLn('Nao achei ', ParamStr(1));
      203: WriteLn('Falta memoria');
      ErFormato: WriteLn('Linha ', S.Lidas, ' fora do formato "nome",codigo,valor');
      ErMesJaTem: WriteLn('Este mes ja tem vendas: escolha outro');
    else
      WriteLn(TextoErro(S.Erro));
    end;
  end;
  L.Fecha;
end.
