unit Semear;
{ Enche a base a partir de um CSV de vendas,  "nome",codigo,valor , passando
  pelas mesmas rotinas do programa: cadastra quem falta, registra a venda e
  soma no dia.

  Cada linha vira um item, com o valor exato. As do mesmo cliente no mesmo dia
  formam uma venda. As linhas se espalham pelos dias do mes, na ordem do
  arquivo. O CSV nao tem CPF nem descricao do produto: sao inventados. }
{$R-,S-,I-}

interface

uses Clientes, Produtos, Vendas;

const
  ErFormato = 1201;                 { linha fora do formato, em Lidas }
  ErMesJaTem = 1202;
  MaxDoDia = 500;                   { mais que isso, o dia sai em partes }

type
  { Marca a hora que mandarem }
  TRelogioFixo = object(TRelogio)
    Data: TData;
    Hora: THora;
    procedure Le(var D: TData; var H: THora); virtual;
  end;

  TLinhaCsv = record
    Nome: string[50];
    Codigo: Word;
    Valor: LongInt;                 { centavos; -1 = ja saiu }
  end;
  PDoDia = ^TDoDia;
  TDoDia = array[1..MaxDoDia] of TLinhaCsv;

  TSemeador = object
    Erro: Integer;
    Lidas: LongInt;                 { linhas do CSV }
    Soma: LongInt;                  { delas, em centavos }
    QtdVendas, NovosClientes, NovosProdutos: LongInt;

    { interno }
    Cli: PClientes;
    Pro: PProdutos;
    Reg: PVendas;
    Relogio: TRelogioFixo;
    Pagina: Word;
    Linhas: PDoDia;
    Qtd: Integer;
    Venda: TVenda;

    { APagina: de codigo, para os acentos dos nomes }
    constructor Inicia(ACli: PClientes; APro: PProdutos; AReg: PVendas;
                       APagina: Word);
    { Mes: AAAAMM, ainda sem vendas }
    function Semeia(Arquivo: string; Mes: TMes): Boolean;
    { Chamado ao fim de cada dia }
    procedure Andamento(Dia: Integer); virtual;

    { interno }
    function FechaDia: Boolean;
    function UmaVenda(Primeira: Integer): Boolean;
    function AchaCliente(Nome: string; var C: TCliente): Boolean;
    function AchaProduto(Codigo: Word; Preco: LongInt;
                         var P: TProduto): Boolean;
  end;

{ Nome em UTF-8 para a pagina de codigo: na 850 com acentos, nas outras sem }
function DeUtf8(S: string; Pagina: Word): string;
function NomeDoProduto(Codigo: Word): string;
function DiasDoMes(Mes: TMes): Integer;

implementation

uses Chaves, Digitos, Tabela, BPTree;

const
  { do caractere 192 ao 255 do Unicode }
  SemAcento: array[0..63] of Char =
    'AAAAAA?CEEEEIIII?NOOOOO??UUUUY??' +
    'aaaaaa?ceeeeiiii?nooooo??uuuuy?y';
  Na850: array[0..63] of Byte = (
    183, 181, 182, 199, 142, 143, 146, 128, 212, 144, 210, 211, 222, 214, 215, 216,
    209, 165, 227, 224, 226, 229, 153, 158, 157, 235, 233, 234, 154, 237, 232, 225,
    133, 160, 131, 198, 132, 134, 145, 135, 138, 130, 136, 137, 141, 161, 140, 139,
    208, 164, 149, 162, 147, 228, 148, 246, 155, 151, 163, 150, 129, 236, 231, 152);

  Nomes: array[0..39] of string[17] = (
    'Abajur', 'Adega', 'Aspirador', 'Balanca', 'Bicicleta', 'Cadeira',
    'Cafeteira', 'Caixa de som', 'Colchao', 'Cortina', 'Espelho',
    'Espremedor', 'Estante', 'Faqueiro', 'Ferro de passar', 'Fogareiro',
    'Fone de ouvido', 'Furadeira', 'Grill eletrico', 'Lampada',
    'Liquidificador', 'Luminaria', 'Mala', 'Mesa', 'Micro-ondas', 'Mochila',
    'Panela de pressao', 'Patinete', 'Poltrona', 'Prateleira', 'Radio',
    'Relogio', 'Sanduicheira', 'Secador', 'Tapete', 'Teclado musical',
    'Telefone', 'Torradeira', 'Ventilador', 'Violao');
  Marcas: array[0..24] of string[11] = (
    'Alvorada', 'Aroeira', 'Bandeirante', 'Beija-Flor', 'Boa Vista',
    'Cerrado', 'Cruzeiro', 'Estrela', 'Gaivota', 'Ipe', 'Jacaranda',
    'Jangada', 'Mantiqueira', 'Minuano', 'Pantanal', 'Paraiso', 'Pioneira',
    'Planalto', 'Primavera', 'Ribeira', 'Sabia', 'Serrana', 'Triangulo',
    'Vitoria', 'Xodo');
  Tipos: array[0..9] of string[8] = (
    'azul', 'branco', 'preto', 'vermelho', 'verde', 'compacto', 'grande',
    'luxo', 'portatil', 'simples');

function DeUtf8(S: string; Pagina: Word): string;
var
  R: string;
  i, N: Integer;
begin
  R := '';
  i := 1;
  while i <= Length(S) do
  begin
    if (S[i] = #$C3) and (i < Length(S)) then
    begin
      Inc(i);
      N := Ord(S[i]) and 63;
      if Pagina = 850 then R := R + Chr(Na850[N]) else R := R + SemAcento[N];
    end
    else R := R + S[i];
    Inc(i);
  end;
  DeUtf8 := R;
end;

{ Os 10000 codigos possiveis dao nomes diferentes }
function NomeDoProduto(Codigo: Word): string;
var
  R: Word;
begin
  R := Codigo div 40;
  NomeDoProduto := Nomes[Codigo mod 40] + ' ' + Marcas[R mod 25] + ' '
    + Tipos[R div 25 mod 10];
end;

function DiasDoMes(Mes: TMes): Integer;
var
  A, M, E: Integer;
begin
  Val(Copy(Mes, 1, 4), A, E);
  Val(Copy(Mes, 5, 2), M, E);
  case M of
    2: if A mod 4 = 0 then DiasDoMes := 29 else DiasDoMes := 28;
    4, 6, 9, 11: DiasDoMes := 30;
  else
    DiasDoMes := 31;
  end;
end;

procedure TRelogioFixo.Le(var D: TData; var H: THora);
begin
  D := Data;
  H := Hora;
end;

function Zeros(V: LongInt; N: Integer): string;
var
  S: string;
begin
  Str(V, S);
  while Length(S) < N do S := '0' + S;
  Zeros := S;
end;

constructor TSemeador.Inicia(ACli: PClientes; APro: PProdutos; AReg: PVendas;
                             APagina: Word);
begin
  Cli := ACli;
  Pro := APro;
  Reg := AReg;
  Pagina := APagina;
  Relogio.Inicia;
  Venda.Inicia;
end;

procedure TSemeador.Andamento(Dia: Integer);
begin
end;

{ Pelo indice de nomes; se nao ha, cadastra com um CPF novo }
function TSemeador.AchaCliente(Nome: string; var C: TCliente): Boolean;
var
  K, KC: array[1..TamNomeIndice] of Char;
  Pos: LongInt;
  S: string;
  Tem: Boolean;
begin
  AchaCliente := True;
  ChaveTexto(Nome, K, TamNomeIndice);
  Cli^.Sec[ClientePorNome]^.Canoniza(K);
  Tem := Cli^.PrimeiroPor(ClientePorNome, K, Pos, C);
  while Tem do
  begin
    if C.Nome = Nome then Exit;
    { outro com a mesma chave: Jose e Jose com acento }
    Cli^.PegaSecundaria(ClientePorNome, C, KC);
    Cli^.Sec[ClientePorNome]^.Canoniza(KC);
    Tem := False;
    if KC = K then Tem := Cli^.VizinhoPor(ClientePorNome, True, Pos, C);
  end;
  AchaCliente := False;
  Erro := Cli^.Erro;
  if Erro <> 0 then Exit;

  Pos := Cli^.Dados.NumPaginas;
  repeat
    Inc(Pos);
    FillChar(C, SizeOf(C), 0);
    S := CpfCompleto(Zeros(Pos, 9));
    Move(S[1], C.Cpf, SizeOf(C.Cpf));
    C.Nome := Nome;
    Tem := Cli^.Insere(C);
  until Tem or (Cli^.Erro <> ErChaveRepetida);
  Erro := Cli^.Erro;
  if Tem then Inc(NovosClientes);
  AchaCliente := Tem;
end;

function TSemeador.AchaProduto(Codigo: Word; Preco: LongInt;
                               var P: TProduto): Boolean;
var
  S: string;
  K: TBarras;
  Tem: Boolean;
begin
  S := Zeros(Codigo, SizeOf(K));
  Move(S[1], K, SizeOf(K));
  Tem := Pro^.Acha(K, P);
  if not Tem and (Pro^.Erro = 0) then
  begin
    FillChar(P, SizeOf(P), 0);
    P.Barras := K;
    P.Descricao := NomeDoProduto(Codigo);
    P.Preco := Preco;
    Tem := Pro^.Insere(P);
    if Tem then Inc(NovosProdutos);
  end;
  Erro := Pro^.Erro;
  AchaProduto := Tem;
end;

{ Com as linhas do mesmo cliente, da Primeira em diante }
function TSemeador.UmaVenda(Primeira: Integer): Boolean;
var
  i, Q: Integer;
  C: TCliente;
  P: TProduto;
  N: LongInt;
begin
  UmaVenda := False;
  Venda.Limpa;
  if not AchaCliente(Linhas^[Primeira].Nome, C) then Exit;
  Venda.Cpf := C.Cpf;
  Venda.Cliente := C.Nome;
  for i := Primeira to Qtd do
    with Linhas^[i] do
      if (Valor >= 0) and (Nome = C.Nome) and (Venda.Qtd < MaxItens) then
      begin
        { de 1 a 5 unidades, sem mudar o valor: o preco e o do momento }
        Q := 1 + i mod 5;
        while Valor mod Q <> 0 do Dec(Q);
        if not AchaProduto(Codigo, Valor div Q, P) then Exit;
        P.Preco := Valor div Q;
        if not Venda.Poe(P, LongInt(Q) * 1000) then
        begin
          Erro := 203;              { falta memoria }
          Exit;
        end;
        Valor := -1;
      end;
  if Reg^.Registra(Venda, N) then;
  Erro := Reg^.Erro;
  Inc(QtdVendas);
  UmaVenda := Erro = 0;
end;

{ Registra as vendas do dia, das 8 as 18 horas }
function TSemeador.FechaDia: Boolean;
var
  i: Integer;
  M: LongInt;
  S: string[4];
begin
  FechaDia := False;
  for i := 1 to Qtd do
    if Linhas^[i].Valor >= 0 then
    begin
      M := 480 + LongInt(i - 1) * 600 div Qtd;
      S := Zeros(M div 60, 2) + Zeros(M mod 60, 2);
      Move(S[1], Relogio.Hora, SizeOf(Relogio.Hora));
      if not UmaVenda(i) then Exit;
    end;
  Qtd := 0;
  FechaDia := True;
end;

{ "Nome",4122,797.11 }
function Separa(S: string; var L: TLinhaCsv): Boolean;
var
  i, E1, E2: Integer;
begin
  Separa := False;
  if Copy(S, 1, 1) <> '"' then Exit;
  Delete(S, 1, 1);
  i := Pos('",', S);
  if i = 0 then Exit;
  L.Nome := Copy(S, 1, i - 1);
  Delete(S, 1, i + 1);
  i := Pos(',', S);
  Val(Copy(S, 1, i - 1), L.Codigo, E1);
  S := Copy(S, i + 1, 20);
  i := Pos('.', S);
  if i = 0 then
  begin
    S := S + '.';
    i := Length(S);
  end;
  while Length(S) < i + 2 do S := S + '0';
  Delete(S, i, 1);
  Val(S, L.Valor, E2);
  Separa := (E1 = 0) and (E2 = 0) and (L.Valor >= 0) and (L.Nome <> '');
end;

function TSemeador.Semeia(Arquivo: string; Mes: TMes): Boolean;
var
  F: Text;
  Bruto: file;
  Tam, Lido: LongInt;
  Dia, Novo, Dias: Integer;
  S: string;
  D: TDia;
  Antigo: PRelogio;

  function Fecha: Boolean;
  var
    T: string[8];
  begin
    Fecha := True;
    if Qtd = 0 then Exit;
    T := Mes + Zeros(Dia, 2);
    Move(T[1], Relogio.Data, SizeOf(Relogio.Data));
    Fecha := FechaDia;
    if Erro = 0 then Andamento(Dia);
  end;

begin
  Semeia := False;
  Lidas := 0;
  Soma := 0;
  QtdVendas := 0;
  NovosClientes := 0;
  NovosProdutos := 0;
  Qtd := 0;
  if Reg^.Dias^.DoMes(Mes, D) then;
  Erro := Reg^.Dias^.Erro;
  if Erro <> 0 then Exit;
  Erro := ErMesJaTem;
  if D.Vendas > 0 then Exit;

  Assign(Bruto, Arquivo);
  Reset(Bruto, 1);
  Tam := FileSize(Bruto);
  Close(Bruto);
  Assign(F, Arquivo);
  Reset(F);
  Erro := IOResult;
  if Erro <> 0 then Exit;
  Erro := 203;
  if MaxAvail < SizeOf(TDoDia) then Exit;
  New(Linhas);
  Erro := 0;
  Antigo := Reg^.Relogio;
  Reg^.Relogio := @Relogio;
  Dias := DiasDoMes(Mes);
  Dia := 1;
  Lido := 0;
  while (Erro = 0) and not Eof(F) do
  begin
    Novo := 1 + Lido * Dias div Tam;
    if (Novo <> Dia) or (Qtd = MaxDoDia) then
    begin
      if Fecha then;
      Dia := Novo;
    end;
    if Erro = 0 then
    begin
      ReadLn(F, S);
      Erro := IOResult;
      Inc(Lido, Length(S) + 2);
    end;
    if (Erro = 0) and (S <> '') then
    begin
      Inc(Lidas);
      Inc(Qtd);
      if Separa(S, Linhas^[Qtd]) then
      begin
        Linhas^[Qtd].Nome := DeUtf8(Linhas^[Qtd].Nome, Pagina);
        Inc(Soma, Linhas^[Qtd].Valor);
      end
      else Erro := ErFormato;
    end;
  end;
  if Erro = 0 then
    if Fecha then;
  Close(F);
  Dispose(Linhas);
  Reg^.Relogio := Antigo;
  Venda.Limpa;
  Semeia := Erro = 0;
end;

end.
