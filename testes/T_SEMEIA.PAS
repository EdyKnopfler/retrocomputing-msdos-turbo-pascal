program T_Semeia;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes da semeadura a partir de um CSV pequeno. Cria e apaga arquivos em
  C:\T_SEM. }
{$I-}

uses Maquina, Testes, Collate, Tabela, Digitos, Clientes, Produtos, Vendas, Semear;

const
  Pasta = Raiz + 'T_SEM' + Barra;
  Csv = Raiz + 'T_SEM' + Barra + 'X.CSV';

var
  Col: TCollate;
  Cli: TClientes;
  Pro: TProdutos;
  Dias: TDias;
  Reg: TVendas;
  Rel: TRelogio;
  Sem: TSemeador;

procedure Apaga(Nome: string);
var
  F: file;
begin
  Assign(F, Pasta + Nome);
  Erase(F);
  if IOResult <> 0 then;
end;

procedure ApagaTudo;
begin
  Apaga('CLIENTE.DAT');
  Apaga('CLIENTE.IDX');
  Apaga('CLIENTE.IX1');
  Apaga('PRODUTO.DAT');
  Apaga('PRODUTO.IDX');
  Apaga('PRODUTO.IX1');
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  Apaga('V202611.DAT');
  Apaga('V202610.DAT');
  Apaga('X.CSV');
end;

procedure Abre;
begin
  MkDir(Raiz + 'T_SEM');
  if IOResult <> 0 then;
  ApagaTudo;
  Col.ParaPagina(850);
  Rel.Inicia;
  Cli.Inicia(Pasta, 8, @Col);
  Pro.Inicia(Pasta, 8, @Col);
  Dias.Inicia(Pasta, 8);
  Confere('abre', Cli.Abre and Pro.Abre and Dias.Abre);
  Reg.Inicia(Pasta, @Dias, @Rel);
  Sem.Inicia(@Cli, @Pro, @Reg, 850);
end;

procedure Encerra;
begin
  Confere('fecha', Reg.Fecha and Dias.Fecha and Cli.Fecha and Pro.Fecha);
  ApagaTudo;
  RmDir(Raiz + 'T_SEM');
  if IOResult <> 0 then;
end;

{ 30 linhas de 20 caracteres: uma por dia em novembro. Ana sempre }
procedure UmaPorDia;
var
  F: Text;
  i: Integer;
begin
  Assign(F, Csv);
  Rewrite(F);
  for i := 1 to 30 do WriteLn(F, '"Ana Lima",', 1000 + i mod 3, ',1.5');
  Close(F);
  ConfereInt('escreve', 0, IOResult);
end;

{$F+}
procedure Apoio;
begin
  ConfereTxt('cpf', '12345678909', CpfCompleto('123456789'));
  Confere('valido', CpfValido(CpfCompleto('000000001')));
  ConfereTxt('850', 'S'#160' '#198'o', DeUtf8('S'#195#161' '#195#163'o', 850));
  ConfereTxt('outra pagina', 'Sa ao', DeUtf8('S'#195#161' '#195#163'o', 437));
  ConfereInt('fevereiro', 28, DiasDoMes('202602'));
  ConfereInt('bissexto', 29, DiasDoMes('202802'));
  ConfereInt('novembro', 30, DiasDoMes('202611'));
  Confere('nomes diferentes', NomeDoProduto(1000) <> NomeDoProduto(2000));
end;

procedure Espalha;
var
  D: TDia;
  C: TCliente;
begin
  Abre;
  UmaPorDia;
  Confere('semeia', Sem.Semeia(Csv, '202611'));
  ConfereInt('linhas', 30, Sem.Lidas);
  ConfereInt('soma', 4500, Sem.Soma);
  ConfereInt('um cliente', 1, Sem.NovosClientes);
  ConfereInt('tres produtos', 3, Sem.NovosProdutos);
  ConfereInt('trinta vendas', 30, Sem.QtdVendas);
  Confere('primeiro dia', Dias.Acha('20261101', D));
  ConfereInt('uma', 150, D.Total);
  Confere('ultimo dia', Dias.Acha('20261130', D));
  ConfereInt('uma', 150, D.Total);
  Confere('mes', Dias.DoMes('202611', D));
  ConfereInt('total', 4500, D.Total);
  Confere('cliente', Cli.Acha('00000000191', C));
  ConfereTxt('nome', 'Ana Lima', C.Nome);

  { outro mes: ninguem e cadastrado de novo }
  Confere('outro mes', Sem.Semeia(Csv, '202610'));
  ConfereInt('clientes novos', 0, Sem.NovosClientes);
  ConfereInt('produtos novos', 0, Sem.NovosProdutos);
  Confere('o mesmo mes: recusa', not Sem.Semeia(Csv, '202611'));
  ConfereInt('motivo', ErMesJaTem, Sem.Erro);
  Confere('arquivo que nao existe', not Sem.Semeia(Raiz + 'NAOTEM.CSV', '202609'));
  ConfereInt('motivo', 2, Sem.Erro);
  Encerra;
end;

{ No mesmo dia: duas linhas de Ana sao uma venda; Jose sem acento e outro }
procedure JuntaOCliente;
var
  F: Text;
  R: TItemVenda;
  V: file;
  i: Integer;
  D: TDia;
  P: TProduto;
begin
  Abre;
  Assign(F, Csv);
  Rewrite(F);
  WriteLn(F, '"Ana",4122,797.11');
  WriteLn(F, '"Jos'#195#169'",4122,58.9');
  WriteLn(F, '"Ana",17,10');
  WriteLn(F, '"Jose",4122,0.05');
  { enche o arquivo, para as quatro cairem no dia 1 }
  for i := 1 to 196 do WriteLn(F, '"Zeca",', 5000 + i, ',1');
  Close(F);
  Confere('semeia', Sem.Semeia(Csv, '202611'));
  ConfereInt('clientes', 4, Sem.NovosClientes);
  Confere('mes', Dias.DoMes('202611', D));
  ConfereInt('total', 79711 + 5890 + 1000 + 5 + 19600, D.Total);
  Confere('produto', Pro.Acha('0000000004122', P));
  Confere('fecha', Reg.Fecha);
  Assign(V, Pasta + 'V202611.DAT');
  Reset(V, SizeOf(R));
  BlockRead(V, R, 1);
  ConfereTxt('Ana', 'Ana', R.Cliente);
  ConfereInt('dois itens', 2, R.DeItens);
  ConfereInt('valor exato', 79711, R.Total);
  ConfereTxt('oito horas', '0800', R.Hora);
  BlockRead(V, R, 1);
  ConfereInt('o outro item', 1000, R.Total);
  BlockRead(V, R, 1);
  ConfereTxt('com acento', 'Jos'#130, R.Cliente);
  Close(V);
  ConfereInt('leu', 0, IOResult);
  Encerra;
end;

procedure LinhaTorta;
var
  F: Text;
begin
  Abre;
  Assign(F, Csv);
  Rewrite(F);
  WriteLn(F, '"Ana",4122,797.11');
  WriteLn(F, 'Ana;4122;797.11');
  Close(F);
  Confere('recusa', not Sem.Semeia(Csv, '202611'));
  ConfereInt('motivo', ErFormato, Sem.Erro);
  ConfereInt('linha', 2, Sem.Lidas);
  Encerra;
end;
{$F-}

begin
  Inicio('T_SEMEIA');
  Caso('apoio', Apoio);
  Caso('espalha pelos dias', Espalha);
  Caso('junta as linhas do cliente', JuntaOCliente);
  Caso('linha fora do formato', LinhaTorta);
  Fim;
end.
