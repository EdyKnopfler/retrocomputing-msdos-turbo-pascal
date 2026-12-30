unit Semear;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Enche a base a partir de um CSV de vendas,  "nome",codigo,valor : cadastra
  quem falta, registra a venda e soma no dia. O resultado e o mesmo do
  programa, mas feito em lote, sem esperar o disco a cada venda.

  Cada linha vira um item, com o valor exato. As do mesmo cliente no mesmo dia
  formam uma venda. As linhas se espalham pelos dias do mes, na ordem do
  arquivo. O CSV nao tem CPF nem descricao do produto: sao inventados.

  Trabalha um dia por vez. Duas arvores em memoria lembram os clientes e os
  produtos ja vistos, e cada linha aponta para os seus. No fim do dia, os que
  faltam sao procurados ou cadastrados em ordem de chave, o que aproveita as
  mesmas folhas do indice; depois as vendas saem sem busca nenhuma. Se a
  arvore encher, e esvaziada e comeca de novo. }
{$R-,S-,I-}

interface

uses Maquina, RBTree, Clientes, Produtos, Vendas;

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

  PVisto = ^TVisto;
  TVisto = record                   { cliente }
    Primeira, Ultima: Integer;      { linhas dele no dia; 0 = nao veio }
    Pronto: Boolean;                { ja se sabe o CPF }
    Cpf: TCpf;
  end;
  PArtigo = ^TArtigo;
  TArtigo = record                  { produto }
    Pronto: Boolean;
    Preco: LongInt;                 { se for preciso cadastrar }
    Descricao: string[50];
  end;

  TLinhaCsv = record
    Nome: string[50];
    Codigo: Word;
    Valor: LongInt;                 { centavos }
    Prox: Integer;                  { linha do mesmo cliente; 0 = nao ha }
    Cliente: PVisto;
    Produto: PArtigo;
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
    Vistos: TArvore;                { nome -> TVisto }
    Artigos: TArvore;               { codigo -> TArtigo }

    { APagina: de codigo, para os acentos dos nomes }
    constructor Inicia(ACli: PClientes; APro: PProdutos; AReg: PVendas;
                       APagina: Word);
    { Mes: AAAAMM, ainda sem vendas }
    function Semeia(Arquivo: string; Mes: TMes): Boolean;
    { Chamado ao fim de cada dia }
    procedure Andamento(Dia: Integer); virtual;

    { interno }
    function Le(Arquivo: string; Mes: TMes): Boolean;
    function PoeLinha(N: Integer): Boolean;
    function FechaDia: Boolean;
    function AcertaCadastros: Boolean;
    function UmaVenda(Primeira: Integer): Boolean;
    function AchaCliente(Nome: string; var Cpf: TCpf): Boolean;
    function AchaProduto(Codigo: Word; var A: TArtigo): Boolean;
  end;

{ Nome em UTF-8 para a pagina de codigo: na 850 com acentos, nas outras sem }
function DeUtf8(S: string; Pagina: Word): string;
function NomeDoProduto(Codigo: Word): string;
function DiasDoMes(Mes: TMes): Integer;

implementation

uses Chaves, Digitos, Tabela, BPTree;

type
  TNomeChave = array[1..50] of Char;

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
  i, N: Integer;
begin
  i := Pos(#$C3, S);
  while (i > 0) and (i < Length(S)) do
  begin
    N := Ord(S[i + 1]) and 63;
    if Pagina = 850 then S[i + 1] := Chr(Na850[N])
    else S[i + 1] := SemAcento[N];
    Delete(S, i, 1);
    i := Pos(#$C3, S);
  end;
  DeUtf8 := S;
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
function TSemeador.AchaCliente(Nome: string; var Cpf: TCpf): Boolean;
var
  C: TCliente;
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
    Cpf := C.Cpf;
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
    S := CpfCompleto(ComZeros(Pos, 9));
    Move(S[1], C.Cpf, SizeOf(C.Cpf));
    C.Nome := Nome;
    Tem := Cli^.Insere(C);
  until Tem or (Cli^.Erro <> ErChaveRepetida);
  Erro := Cli^.Erro;
  if Tem then Inc(NovosClientes);
  Cpf := C.Cpf;
  AchaCliente := Tem;
end;

procedure CodigoDeBarras(Codigo: Word; var K: TBarras);
var
  S: string[13];
begin
  S := ComZeros(Codigo, SizeOf(K));
  Move(S[1], K, SizeOf(K));
end;

function TSemeador.AchaProduto(Codigo: Word; var A: TArtigo): Boolean;
var
  P: TProduto;
  K: TBarras;
  Tem: Boolean;
begin
  CodigoDeBarras(Codigo, K);
  Tem := Pro^.Acha(K, P);
  if not Tem and (Pro^.Erro = 0) then
  begin
    FillChar(P, SizeOf(P), 0);
    P.Barras := K;
    P.Descricao := NomeDoProduto(Codigo);
    P.Preco := A.Preco;
    Tem := Pro^.Insere(P);
    if Tem then Inc(NovosProdutos);
  end;
  Erro := Pro^.Erro;
  A.Descricao := P.Descricao;
  AchaProduto := Tem;
end;

{ Os vistos pela primeira vez hoje, em ordem }
function TSemeador.AcertaCadastros: Boolean;
var
  N: PNo;
  V: PVisto;
  A: PArtigo;
begin
  N := Vistos.Primeiro;
  while (N <> nil) and (Erro = 0) do
  begin
    V := Vistos.ValorDe(N);
    if not V^.Pronto then
      V^.Pronto := AchaCliente(Linhas^[V^.Primeira].Nome, V^.Cpf);
    N := Vistos.Proximo(N);
  end;
  N := Artigos.Primeiro;
  while (N <> nil) and (Erro = 0) do
  begin
    A := Artigos.ValorDe(N);
    if not A^.Pronto then
      A^.Pronto := AchaProduto(Swap(Word(Artigos.ChaveDe(N)^)), A^);
    N := Artigos.Proximo(N);
  end;
  AcertaCadastros := Erro = 0;
end;

{ De 1 a 5 unidades, sem mudar o valor da linha N }
function Unidades(N: Integer; Valor: LongInt): Integer;
var
  Q: Integer;
begin
  Q := 1 + N mod 5;
  while Valor mod Q <> 0 do Dec(Q);
  Unidades := Q;
end;

{ Com as linhas do mesmo cliente, da Primeira em diante }
function TSemeador.UmaVenda(Primeira: Integer): Boolean;
var
  i, Q: Integer;
  P: TProduto;
  N: LongInt;
begin
  UmaVenda := False;
  Venda.Limpa;
  Venda.Cpf := Linhas^[Primeira].Cliente^.Cpf;
  Venda.Cliente := Linhas^[Primeira].Nome;
  i := Primeira;
  while (i > 0) and (Venda.Qtd < MaxItens) do
    with Linhas^[i] do
    begin
      CodigoDeBarras(Codigo, P.Barras);
      P.Descricao := Produto^.Descricao;
      Q := Unidades(i, Valor);
      P.Preco := Valor div Q;       { o do momento }
      if not Venda.Poe(P, Q * 1000) then
      begin
        Erro := 203;                { falta memoria }
        Exit;
      end;
      i := Prox;
    end;
  if Reg^.Registra(Venda, N) then;
  Erro := Reg^.Erro;
  Inc(QtdVendas);
  if (Erro = 0) and (i > 0) then UmaVenda := UmaVenda(i)    { nao coube }
  else UmaVenda := Erro = 0;
end;

{ Liga a linha N ao cliente e ao produto dela }
function TSemeador.PoeLinha(N: Integer): Boolean;
var
  K: TNomeChave;
  C: Word;
  Criou: Boolean;
begin
  PoeLinha := False;
  with Linhas^[N] do
  begin
    Prox := 0;
    FillChar(K, SizeOf(K), 0);
    Move(Nome[1], K, Length(Nome));
    Cliente := Vistos.Insere(K, Criou);
    if Cliente = nil then Exit;
    if Cliente^.Primeira = 0 then Cliente^.Primeira := N
    else Linhas^[Cliente^.Ultima].Prox := N;
    Cliente^.Ultima := N;

    C := Swap(Codigo);              { o byte mais significativo primeiro }
    Produto := Artigos.Insere(C, Criou);
    if Produto = nil then Exit;
    if Criou then Produto^.Preco := Valor div Unidades(N, Valor);
  end;
  PoeLinha := True;
end;

{ Registra as vendas do dia, das 8 as 18 horas }
function TSemeador.FechaDia: Boolean;
var
  i: Integer;
  M: LongInt;
  S: string[4];
begin
  FechaDia := False;
  if not AcertaCadastros then Exit;
  for i := 1 to Qtd do
    if Linhas^[i].Cliente^.Primeira = i then
    begin
      M := 480 + LongInt(i - 1) * 600 div Qtd;
      S := ComZeros(M div 60, 2) + ComZeros(M mod 60, 2);
      Move(S[1], Relogio.Hora, SizeOf(Relogio.Hora));
      if not UmaVenda(i) then Exit;
    end;
  for i := 1 to Qtd do Linhas^[i].Cliente^.Primeira := 0;
  Qtd := 0;
  { sempre com lugar para mais um dia }
  if Vistos.Qtd + MaxDoDia > Vistos.MaxNos then Vistos.Esvazia;
  if Artigos.Qtd + MaxDoDia > Artigos.MaxNos then Artigos.Esvazia;
  FechaDia := True;
end;

{ "Nome",4122,797.11 }
function Separa(var S: string; var L: TLinhaCsv): Boolean;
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

function TSemeador.Le(Arquivo: string; Mes: TMes): Boolean;
var
  F: Text;
  Bruto: file;
  Buf: array[1..4096] of Char;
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
    T := Mes + ComZeros(Dia, 2);
    Move(T[1], Relogio.Data, SizeOf(Relogio.Data));
    Fecha := FechaDia;
    if Erro = 0 then Andamento(Dia);
  end;

begin
  Le := False;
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
  SetTextBuf(F, Buf);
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
        if not PoeLinha(Qtd) then Erro := 203;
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
  Le := Erro = 0;
end;

function TSemeador.Semeia(Arquivo: string; Mes: TMes): Boolean;
var
  Cabem: LongInt;
begin
  Semeia := False;
  Vistos.Inicia(SizeOf(TNomeChave), SizeOf(TVisto));
  Artigos.Inicia(SizeOf(Word), SizeOf(TArtigo));
  if Cli^.ComecaLote and Pro^.ComecaLote and Reg^.ComecaLote then
  begin
    { metade para cada, fora as linhas do dia e uma folga }
    Cabem := (MemAvail - SizeOf(TDoDia) - 40000) div 2;
    Vistos.MaxNos := Cabem div (Vistos.TamNo + 2);
    Artigos.MaxNos := Cabem div (Artigos.TamNo + 2);
    if (Vistos.MaxNos < MaxDoDia) or (Artigos.MaxNos < MaxDoDia) then
      Erro := 203
    else if Le(Arquivo, Mes) then;
    Venda.Limpa;
    Vistos.Esvazia;
    Artigos.Esvazia;
  end
  else
  begin
    Erro := Cli^.Erro;
    if Erro = 0 then Erro := Pro^.Erro;
    if Erro = 0 then Erro := Reg^.Erro;
  end;
  if not Reg^.TerminaLote and (Erro = 0) then Erro := Reg^.Erro;
  if not Pro^.TerminaLote and (Erro = 0) then Erro := Pro^.Erro;
  if not Cli^.TerminaLote and (Erro = 0) then Erro := Cli^.Erro;
  Semeia := Erro = 0;
end;

end.
