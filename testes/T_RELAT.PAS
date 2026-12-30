program T_Relat;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes dos relatorios em arquivo e da tela deles. Cria e apaga arquivos em
  C:\T_REL. }
{$I-}

uses Maquina, Crt, Testes, Roteiro, Tabela, Clientes, Produtos, Vendas, Relator,
  TelaRel;

const
  Pasta = Raiz + 'T_REL' + Barra;

type
  TRelogioFixo = object(TRelogio)
    procedure Le(var D: TData; var H: THora); virtual;
  end;

var
  Rot: TRoteiro;
  Rel: TRelogioFixo;
  Dias: TDias;
  PorDia: TVendasPorDia;
  Prod: TPorProduto;
  Cli: TPorCliente;
  Tela: TTelaRelatorio;

procedure TRelogioFixo.Le(var D: TData; var H: THora);
begin
  D := '20261228';
  H := '1015';
end;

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
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  Apaga('V202610.DAT');
  Apaga('FP202610.TXT');
  Apaga('FC202610.TXT');
  Apaga('VD202610.TXT');
  Apaga('VD202611.TXT');
  Apaga('VD202612.TXT');
end;

procedure Dia(Data: TData; Vendas, Total: LongInt);
var
  D: TDia;
begin
  FillChar(D, SizeOf(D), 0);
  D.Data := Data;
  D.Vendas := Vendas;
  D.Total := Total;
  Confere('insere', Dias.Insere(D));
end;

{ Fora de ordem, e com os meses vizinhos }
procedure Abre;
begin
  MkDir(Raiz + 'T_REL');
  if IOResult <> 0 then;
  ApagaTudo;
  Dias.Inicia(Pasta, 8);
  Confere('abre', Dias.Abre);
  Dia('20261130', 7, 77777);
  Dia('20261031', 1, 5);
  Dia('20261002', 286, 14650012);
  Dia('20260930', 9, 99999);
  Dia('20261015', 12, 123456);
  PorDia.Inicia(Pasta, @Dias);
  Rot.Inicia;
  Rel.Inicia;
  Tela.Inicia(@Rot, @PorDia, @Rel);
end;

procedure Encerra;
begin
  Confere('fecha', Dias.Fecha);
  ApagaTudo;
  RmDir(Raiz + 'T_REL');
  if IOResult <> 0 then;
end;

{$F+}
procedure Conteudo;
const
  Certo: array[1..8] of string[36] = (
    'Vendas por dia - 10/2026',
    '',
    '       Dia    Vendas           Total',
    '02/10/2026       286       146500,12',
    '15/10/2026        12         1234,56',
    '31/10/2026         1            0,05',
    '',
    '     TOTAL       299       147734,73');
var
  F: Text;
  S: string;
  i: Integer;
begin
  Abre;
  Confere('gera', PorDia.Gera('202610'));
  ConfereTxt('nome', Pasta + 'VD202610.TXT', PorDia.Arquivo);
  ConfereInt('dias', 3, PorDia.Linhas);
  Confere('gera por cima', PorDia.Gera('202610'));
  Assign(F, PorDia.Arquivo);
  Reset(F);
  for i := 1 to 8 do
  begin
    ReadLn(F, S);
    ConfereTxt('linha', Certo[i], S);
  end;
  Confere('acabou', Eof(F));
  Close(F);
  ConfereInt('leu', 0, IOResult);
  Encerra;
end;

procedure SemVendas;
var
  F: file;
begin
  Abre;
  Confere('nao gera', not PorDia.Gera('202612'));
  ConfereInt('nem e erro', 0, PorDia.Erro);
  Assign(F, Pasta + 'VD202612.TXT');
  Reset(F);
  ConfereInt('nao deixa arquivo', 2, IOResult);
  PorDia.Inicia(Raiz + 'NAOTEM' + Barra, @Dias);
  Confere('pasta que nao existe', not PorDia.Gera('202610'));
  ConfereInt('motivo', ErSemPasta, PorDia.Erro);
  Encerra;
end;

{ Vazio = mes atual }
procedure NaTelaDele;
begin
  Abre;
  Dia('20261228', 1, 100);
  Rot.Digita('{N}{S}');
  Tela.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
  ConfereTxt('mes atual', '12/2026: 1 venda(s), 1,00', NaTela(2, 6, 25));
  Rot.Digita('132026{N}{S}');
  Tela.Executa;
  ConfereTxt('mes 13: nada gerado', '       ', NaTela(2, 6, 7));
  Rot.Digita('102026{N}{S}');
  Tela.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
  ConfereTxt('total', '10/2026: 299 venda(s), 147734,73', NaTela(2, 6, 32));
  ConfereTxt('arquivo', 'Arquivo: ' + Pasta + 'VD202610.TXT',
    NaTela(2, 7, 21 + Length(Pasta)));
  ClrScr;
  Encerra;
end;
{ Uma venda direto no arquivo do mes }
procedure PoeVenda(var F: file; ACpf: TCpf; Nome: string; Itens: string);
var
  R: TItemVenda;
  i: Integer;
begin
  { cada letra de Itens e um produto; A custa 1 real, B 2... }
  for i := 1 to Length(Itens) do
  begin
    FillChar(R, SizeOf(R), 0);
    R.Item := i;
    R.DeItens := Length(Itens);
    R.Cpf := ACpf;
    R.Cliente := Nome;
    FillChar(R.Barras, SizeOf(R.Barras), '0');
    R.Barras[13] := Itens[i];
    R.Descricao := 'Produto ' + Itens[i];
    R.Qtd := 1500;
    R.Total := (Ord(Itens[i]) - 64) * 100;
    BlockWrite(F, R, 1);
  end;
end;

procedure ConfereLinhas(Nome: string; De: Integer; Certo: string);
var
  F: Text;
  S, T: string;
  i: Integer;
begin
  Assign(F, Pasta + Nome);
  Reset(F);
  for i := 1 to De - 1 do ReadLn(F, S);
  T := '';
  ReadLn(F, S);
  while S <> '' do                  { ate a linha em branco antes do TOTAL }
  begin
    T := T + S + '|';
    ReadLn(F, S);
  end;
  Close(F);
  ConfereInt('leu', 0, IOResult);
  ConfereTxt('linhas', Certo, T);
end;

procedure Faturamento;
var
  F: file;
  Livre: LongInt;
begin
  Abre;
  Assign(F, Pasta + 'V202610.DAT');
  Rewrite(F, SizeOf(TItemVenda));
  PoeVenda(F, '00000000191', 'Ana', 'AB');
  PoeVenda(F, '00000000000', 'Consumidor', 'C');
  PoeVenda(F, '00000000272', 'Bia', 'A');
  PoeVenda(F, '00000000191', 'Ana Lima', 'A');       { mudou de nome }
  Close(F);
  Prod.Inicia(Pasta);
  Cli.Inicia(Pasta);
  Livre := MemAvail;
  Confere('por produto', Prod.Gera('202610'));
  ConfereInt('grupos', 3, Prod.Linhas);
  ConfereInt('vendas', 4, Prod.Vendas);
  ConfereInt('total', 800, Prod.Total);
  { A e C empatam em 3 reais: ordem de codigo }
  ConfereLinhas('FP202610.TXT', 4,
    '    1  000000000000A   Produto A                          4,500          3,00|' +
    '    2  000000000000C   Produto C                          1,500          3,00|' +
    '    3  000000000000B   Produto B                          1,500          2,00|');
  Confere('por cliente', Cli.Gera('202610'));
  ConfereLinhas('FC202610.TXT', 4,
    '    1  000.000.001-91  Ana Lima                               2          4,00|' +
    '    2                  Consumidor                             1          3,00|' +
    '    3  000.000.002-72  Bia                                    1          1,00|');
  Confere('mes sem vendas', not Cli.Gera('202611'));
  ConfereInt('nem e erro', 0, Cli.Erro);
  ConfereInt('devolveu a memoria', Livre, MemAvail);
  Encerra;
end;

{ 600 clientes, com e sem memoria: o arquivo tem que ser igual }
procedure PoucaMemoria;
var
  F: file;
  A, B: Text;
  S, T: string;
  i: Integer;
  C: string[11];
  Cpf: TCpf;
  Iguais: Boolean;
begin
  Abre;
  Assign(F, Pasta + 'V202610.DAT');
  Rewrite(F, SizeOf(TItemVenda));
  for i := 1 to 1200 do
  begin
    C := ComZeros(LongInt(i) * 377 mod 601, 11);
    Move(C[1], Cpf, 11);
    PoeVenda(F, Cpf, 'Cliente ' + C, Chr(65 + LongInt(i) * 7 mod 26));
  end;
  Close(F);
  Cli.Inicia(Pasta);
  Confere('com folga', Cli.Gera('202610'));
  ConfereInt('sem disco', 0, Cli.Grupos.QtdBlocos);
  ConfereInt('grupos', 601, Cli.Linhas);
  Assign(A, Cli.Arquivo);
  Rename(A, Pasta + 'VD202610.TXT');
  Cli.Memoria := 12000;
  Confere('com 12000 bytes', Cli.Gera('202610'));
  Confere('passou pelo disco', Cli.Grupos.Passadas > 0);
  Reset(A);
  Assign(B, Cli.Arquivo);
  Reset(B);
  Iguais := True;
  while not Eof(A) do
  begin
    ReadLn(A, S);
    ReadLn(B, T);
    if S <> T then Iguais := False;
  end;
  Confere('iguais', Iguais and Eof(B));
  Close(A);
  Close(B);
  ConfereInt('leu', 0, IOResult);
  Encerra;
end;
{$F-}

begin
  Inicio('T_RELAT');
  Caso('conteudo', Conteudo);
  Caso('mes sem vendas e erro', SemVendas);
  Caso('na tela', NaTelaDele);
  Caso('faturamento', Faturamento);
  Caso('pouca memoria', PoucaMemoria);
  Fim;
end.
