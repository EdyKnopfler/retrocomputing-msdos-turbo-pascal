program T_Venda;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes das vendas: gravacao, total do dia, recuperacao de queda e a tela.
  Cria e apaga arquivos em C:\T_VEN. }
{$I-}

uses Maquina, Crt, Testes, Roteiro, Collate, Tabela, Lista, Busca, Clientes, Produtos,
  Vendas, TelaVend;

const
  Pasta = Raiz + 'T_VEN' + Barra;

type
  TRelogioFixo = object(TRelogio)
    Data: TData;
    Hora: THora;
    procedure Le(var D: TData; var H: THora); virtual;
  end;

var
  Rot: TRoteiro;
  Col: TCollate;
  TabC: TClientes;
  TabP: TProdutos;
  Cli: TCadClientes;
  Pro: TCadProdutos;
  LPro: TListaProdutos;
  BPro: TBusca;
  Rel: TRelogioFixo;
  Dias: TDias;
  Reg: TVendas;
  Tela: TTelaVenda;
  V: TVenda;

procedure TRelogioFixo.Le(var D: TData; var H: THora);
begin
  D := Data;
  H := Hora;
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
  Apaga('CLIENTE.DAT');
  Apaga('CLIENTE.IDX');
  Apaga('CLIENTE.IX1');
  Apaga('PRODUTO.DAT');
  Apaga('PRODUTO.IDX');
  Apaga('PRODUTO.IX1');
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  Apaga('V202611.DAT');
  Apaga('V202612.DAT');
end;

procedure Produto(Cod: TBarras; Nome: string; Preco: LongInt; var P: TProduto);
begin
  FillChar(P, SizeOf(P), 0);
  P.Barras := Cod;
  P.Descricao := Nome;
  P.Preco := Preco;
end;

procedure AbreVendas;
begin
  Dias.Inicia(Pasta, 8);
  Confere('abre dias', Dias.Abre);
  Reg.Inicia(Pasta, @Dias, @Rel);
end;

procedure Abre;
var
  P: TProduto;
  C: TCliente;
begin
  MkDir(Raiz + 'T_VEN');
  if IOResult <> 0 then;
  ApagaTudo;
  Rot.Inicia;
  Col.ParaPagina(850);
  Rel.Inicia;
  Rel.Data := '20261228';
  Rel.Hora := '1015';
  TabC.Inicia(Pasta, 8, @Col);
  TabP.Inicia(Pasta, 8, @Col);
  Confere('abre clientes', TabC.Abre);
  Confere('abre produtos', TabP.Abre);
  AbreVendas;
  FillChar(C, SizeOf(C), 0);
  C.Cpf := '12345678909';
  C.Nome := 'Maria Silva';
  Confere('insere', TabC.Insere(C));
  Produto('7891000100103', 'Guarana 2L', 950, P);
  Confere('insere', TabP.Insere(P));
  Produto('0000000000015', 'Peito de frango (kg)', 1990, P);
  Confere('insere', TabP.Insere(P));
  Cli.Inicia(@Rot, @TabC);
  Pro.Inicia(@Rot, @TabP);
  LPro.Inicia(@Rot, @TabP);
  BPro.Inicia(@LPro, @Pro, 'Buscar produto');
  Tela.Inicia(@Rot, @TabC, @TabP, @Reg, @BPro);
  V.Inicia;
end;

procedure FechaVendas;
begin
  Confere('fecha', Reg.Fecha);
  Confere('fecha', Dias.Fecha);
end;

procedure Encerra;
begin
  V.Limpa;
  Tela.Venda.Limpa;
  FechaVendas;
  Confere('fecha', TabC.Fecha);
  Confere('fecha', TabP.Fecha);
  ApagaTudo;
  RmDir(Raiz + 'T_VEN');
  if IOResult <> 0 then;
end;

{ Uma venda com N itens de 1 real }
procedure Vende(N: Integer);
var
  P: TProduto;
  i: Integer;
  Num: LongInt;
begin
  V.Limpa;
  Produto('0000000000001', 'Um real', 100, P);
  for i := 1 to N do Confere('poe', V.Poe(P, 1000));
  Confere('registra', Reg.Registra(V, Num));
  ConfereInt('sem erro', 0, Reg.Erro);
end;

{ Vendas e centavos do dia, como '2:300' }
function Dia(Data: TData): string;
var
  D: TDia;
  A, B: string[12];
begin
  if not Dias.Acha(Data, D) then
  begin
    Dia := 'nada';
    Exit;
  end;
  Str(D.Vendas, A);
  Str(D.Total, B);
  Dia := A + ':' + B;
end;

{ Le a linha N do arquivo de um mes }
function LinhaDe(Mes: string; N: LongInt; var R: TItemVenda): Boolean;
var
  F: file;
  Lidas: Word;
begin
  Assign(F, Pasta + 'V' + Mes + '.DAT');
  Reset(F, SizeOf(R));
  Seek(F, N);
  BlockRead(F, R, 1, Lidas);
  LinhaDe := (IOResult = 0) and (Lidas = 1);
  Close(F);
  if IOResult <> 0 then;
end;

{$F+}
procedure Contas;
begin
  ConfereInt('kg', 697, ValorItem(1990, 350));
  ConfereInt('inteiro', 1900, ValorItem(950, 2000));
  ConfereInt('meio centavo sobe', 1, ValorItem(1, 500));
  ConfereInt('abaixo de meio desce', 0, ValorItem(1, 499));
  ConfereInt('grande', 999999999, ValorItem(999999999, 1000));
  ConfereInt('grande com fracao', 123456788, ValorItem(98765430, 1250));
  ConfereInt('nao cabe', -1, ValorItem(999999999, 9999999));
  ConfereTxt('fracao', '0,350', Quantidade(350));
  ConfereTxt('zeros', '1,005', Quantidade(1005));
  ConfereTxt('sem virgula', '2', Quantidade(2000));
  ConfereTxt('centavos', '0,05', Centavos(5));
  ConfereTxt('reais', '1234,56', Centavos(123456));
end;

procedure GravaESoma;
var
  P: TProduto;
  R: TItemVenda;
  N: LongInt;
  D: TDia;
begin
  Abre;
  Produto('0000000000015', 'Peito de frango (kg)', 1990, P);
  Confere('poe', V.Poe(P, 350));
  Produto('7891000100103', 'Guarana 2L', 950, P);
  Confere('poe', V.Poe(P, 2000));
  V.Cpf := '12345678909';
  V.Cliente := 'Maria Silva';
  ConfereInt('total', 2597, V.Total);
  Confere('registra', Reg.Registra(V, N));
  ConfereInt('primeira', 1, N);
  Vende(3);
  ConfereTxt('dia', '2:2897', Dia('20261228'));

  Confere('le', LinhaDe('202612', 0, R));
  ConfereInt('item', 1, R.Item);
  ConfereInt('de', 2, R.DeItens);
  ConfereTxt('data', '20261228', R.Data);
  ConfereTxt('hora', '1015', R.Hora);
  ConfereTxt('cliente', 'Maria Silva', R.Cliente);
  ConfereTxt('produto', 'Peito de frango (kg)', R.Descricao);
  ConfereInt('preco do momento', 1990, R.Preco);
  ConfereInt('quantidade', 350, R.Qtd);
  ConfereInt('total', 697, R.Total);
  Confere('le', LinhaDe('202612', 4, R));
  ConfereInt('segunda venda', 2, R.Numero);
  ConfereTxt('consumidor', '00000000000', R.Cpf);

  Rel.Data := '20261229';
  Vende(1);
  ConfereTxt('outro dia', '1:100', Dia('20261229'));
  ConfereTxt('o primeiro nao muda', '2:2897', Dia('20261228'));
  Confere('mes', Dias.DoMes('202612', D));
  ConfereInt('vendas do mes', 3, D.Vendas);
  ConfereInt('total do mes', 2997, D.Total);
  Encerra;
end;

procedure ViradaDoMes;
var
  D: TDia;
  R: TItemVenda;
begin
  Abre;
  Rel.Data := '20261130';
  Vende(2);
  Rel.Data := '20261201';
  Vende(1);
  Confere('arquivo novo', LinhaDe('202612', 0, R));
  ConfereInt('numeracao recomeca', 1, R.Numero);
  { relogio atrasado: volta ao arquivo de novembro }
  Rel.Data := '20261115';
  Vende(1);
  Confere('novembro', Dias.DoMes('202611', D));
  ConfereInt('vendas', 2, D.Vendas);
  ConfereInt('total', 300, D.Total);
  Rel.Data := '20261130';
  Vende(1);
  ConfereTxt('nada somado duas vezes', '2:300', Dia('20261130'));
  FechaVendas;
  AbreVendas;
  Confere('confere', Reg.Confere);
  Confere('novembro', Dias.DoMes('202611', D));
  ConfereInt('igual depois de reabrir', 400, D.Total);
  Confere('dezembro', Dias.DoMes('202612', D));
  ConfereInt('dezembro', 100, D.Total);
  Encerra;
end;

{ A luz caiu depois de gravar a venda e antes de somar }
procedure QuedaAntesDeSomar;
var
  F: file;
  R: TItemVenda;
begin
  Abre;
  Vende(2);
  FechaVendas;
  Assign(F, Pasta + 'V202612.DAT');
  Reset(F, SizeOf(R));
  Seek(F, 1);
  BlockRead(F, R, 1);
  R.Numero := 2;
  R.Item := 1;
  R.DeItens := 1;
  R.Total := 5000;
  Seek(F, 2);
  BlockWrite(F, R, 1);
  Close(F);
  ConfereInt('venda sem soma', 0, IOResult);
  AbreVendas;
  ConfereTxt('falta uma', '1:200', Dia('20261228'));
  Confere('confere', Reg.Confere);
  ConfereTxt('somou', '2:5200', Dia('20261228'));
  Confere('de novo', Reg.Confere);
  ConfereTxt('uma vez so', '2:5200', Dia('20261228'));
  Vende(1);
  ConfereTxt('continua', '3:5300', Dia('20261228'));
  Encerra;
end;

{ A luz caiu no meio da gravacao: 2 de 3 itens, e um pedaco do terceiro }
procedure QuedaNoMeioDaVenda;
var
  F: file;
  R: TItemVenda;
begin
  Abre;
  Vende(2);
  FechaVendas;
  Assign(F, Pasta + 'V202612.DAT');
  Reset(F, SizeOf(R));
  BlockRead(F, R, 1);
  R.Numero := 2;
  R.DeItens := 3;
  Seek(F, 2);
  BlockWrite(F, R, 1);
  R.Item := 2;
  BlockWrite(F, R, 1);
  Close(F);
  Reset(F, 1);
  Seek(F, FileSize(F));
  BlockWrite(F, R, 50);
  Close(F);
  ConfereInt('meia venda', 0, IOResult);
  AbreVendas;
  Confere('confere', Reg.Confere);
  ConfereTxt('nao conta', '1:200', Dia('20261228'));
  Vende(1);
  ConfereTxt('continua', '2:300', Dia('20261228'));
  Confere('le', LinhaDe('202612', 2, R));
  ConfereInt('no lugar dela', 2, R.Numero);
  ConfereInt('inteira', 1, R.DeItens);
  Encerra;
end;

procedure RefazOsDias;
begin
  Abre;
  Rel.Data := '20261130';
  Vende(2);
  Rel.Data := '20261201';
  Vende(1);
  Rel.Data := '20261202';
  Vende(3);
  Vende(1);
  FechaVendas;
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  AbreVendas;
  Confere('confere', Reg.Confere);
  ConfereTxt('novembro', '1:200', Dia('20261130'));
  ConfereTxt('dia 1', '1:100', Dia('20261201'));
  ConfereTxt('dia 2', '2:400', Dia('20261202'));
  Encerra;
end;

procedure SomaDepois;
var
  P: TProduto;
  N: LongInt;
begin
  Abre;
  Vende(1);
  Dias.PrecisaReindexar := True;
  Produto('0000000000001', 'Um real', 100, P);
  V.Limpa;
  Confere('poe', V.Poe(P, 1000));
  Confere('a venda entra', Reg.Registra(V, N));
  ConfereInt('mas avisa', 1102, Reg.Erro);
  Confere('reindexa', Dias.Reindexa);
  ConfereTxt('falta', '1:100', Dia('20261228'));
  Confere('confere', Reg.Confere);
  ConfereTxt('completou', '2:200', Dia('20261228'));
  Encerra;
end;

procedure Venda(S: string);
begin
  Rot.Digita(S);
  Tela.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
end;

procedure NaTelaDeVenda;
var
  R: TItemVenda;
begin
  Abre;
  { com cliente; codigo com quantidade; F2 pelo nome }
  Venda('12345678909{N}7891000100103{N}2{N}{2}peito{N}{N}0,350{N}{G}s{S}');
  ConfereTxt('dia', '1:2597', Dia('20261228'));
  Confere('le', LinhaDe('202612', 1, R));
  ConfereTxt('cliente', 'Maria Silva', R.Cliente);
  ConfereInt('quantidade', 350, R.Qtd);
  { consumidor; so Enter vale 1; duas vendas seguidas }
  Venda('{N}7891000100103{N}{N}{G}s{N}15{N}{N}{G}s{S}');
  ConfereTxt('mais duas', '3:5537', Dia('20261228'));
  ConfereTxt('total do dia na tela', 'Hoje: 3 venda(s), 55,37',
    NaTela(2, 21, 23));
  Encerra;
end;

procedure CorrigeEDesiste;
begin
  Abre;
  { tres itens; tira o do meio }
  Venda('{N}15{N}{N}7891000100103{N}{N}15{N}2{N}{C}{C}{X}{S}{G}s{S}');
  ConfereTxt('sem o guarana', '1:5970', Dia('20261228'));
  { desiste; F10 sem itens; quantidade zero; produto que nao existe }
  Venda('{N}15{N}{N}{S}n{S}s{N}{G}15{N}0{N}999{N}{A}{A}{A}{S}{S}');
  ConfereTxt('nada gravado', '1:5970', Dia('20261228'));
  { cliente que nao existe: apaga e vende sem ele }
  Venda('191{N}{A}{A}{A}{A}{A}{A}{A}{A}{A}{A}{A}{N}15{N}{N}{G}n{G}s{S}');
  ConfereTxt('vendeu', '2:7960', Dia('20261228'));
  Encerra;
end;

procedure MuitosItens;
var
  P: TProduto;
  i: Integer;
  N, Livre: LongInt;
begin
  Abre;
  Vende(1);                         { o cache dos dias ja reserva o dele }
  V.Limpa;
  Livre := MemAvail;
  Produto('0000000000001', 'Um real', 100, P);
  for i := 1 to MaxItens do
    if not V.Poe(P, 1000) then Confere('poe', False);
  Confere('cheia', not V.Poe(P, 1000));
  Confere('registra', Reg.Registra(V, N));
  ConfereTxt('soma', '2:20100', Dia('20261228'));
  V.Limpa;
  ConfereInt('devolveu a memoria', Livre, MemAvail);
  Encerra;
end;

procedure Tempos;
const
  N = 300;
var
  i: Integer;
  T: LongInt;
  D: TDia;

  procedure Diz(M: string; Qtd: Integer);
  var
    X: string[12];
  begin
    Str((Tiques - T) * 54.9254 / Qtd: 0: 1, X);
    Nota(M + ': ' + X + ' ms');
  end;

begin
  Abre;
  T := Tiques;
  for i := 1 to N do Vende(5);
  Diz('venda de 5 itens, com a soma do dia', N);
  FechaVendas;
  T := Tiques;
  AbreVendas;
  Confere('confere', Reg.Confere);
  Diz('conferir ao abrir', 1);
  FechaVendas;
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  AbreVendas;
  T := Tiques;
  Confere('confere', Reg.Confere);
  Diz('refazer os dias, por venda', N);
  ConfereTxt('igual', '300:150000', Dia('20261228'));
  T := Tiques;
  for i := 1 to 20 do Confere('mes', Dias.DoMes('202612', D));
  Diz('total do mes, com 1 dia', 20);
  Encerra;
end;
{ O mesmo resultado, so que os itens saem em blocos e a soma, por dia }
procedure EmLote;
var
  i: Integer;
  D: TDia;
  R: TItemVenda;
  F: file;
begin
  Abre;
  Rel.Data := '20261130';
  Vende(1);                         { fora do lote }
  Confere('comeca', Reg.ComecaLote);
  for i := 1 to 3 do Vende(2);
  Rel.Data := '20261201';           { outro mes }
  Vende(150);
  Vende(100);                       { nao cabe junto: grava antes }
  ConfereTxt('o mes anterior ja somou', '4:700', Dia('20261130'));
  ConfereTxt('o de hoje ainda nao', 'nada', Dia('20261201'));
  Rel.Data := '20261202';
  Vende(3);
  ConfereTxt('mudou o dia: somou', '2:25000', Dia('20261201'));
  Confere('termina', Reg.TerminaLote);
  ConfereTxt('o ultimo dia', '1:300', Dia('20261202'));
  Vende(1);                         { de volta ao normal }
  ConfereTxt('soma na hora', '2:400', Dia('20261202'));
  Confere('mes', Dias.DoMes('202612', D));
  ConfereInt('ate a ultima linha', 254, D.Ate);
  FechaVendas;
  Confere('linha', LinhaDe('202612', 253, R));
  ConfereInt('numero em sequencia', 4, R.Numero);
  Confere('linha', LinhaDe('202611', 6, R));
  ConfereInt('numero em sequencia', 4, R.Numero);

  { queda: o lote e abandonado sem gravar nem somar o fim }
  AbreVendas;
  Confere('comeca', Reg.ComecaLote);
  Rel.Data := '20261203';
  Vende(150);
  Vende(100);
  Close(Reg.F);
  if IOResult <> 0 then;
  Dispose(Reg.Lote);
  Confere('fecha', Dias.Fecha);
  AbreVendas;
  ConfereTxt('nada somado', 'nada', Dia('20261203'));
  Confere('confere', Reg.Confere);
  ConfereTxt('so a que chegou ao disco', '1:15000', Dia('20261203'));
  Encerra;
end;
{$F-}

begin
  Inicio('T_VENDA');
  Caso('contas', Contas);
  Caso('grava e soma no dia', GravaESoma);
  Caso('virada do mes', ViradaDoMes);
  Caso('queda antes de somar', QuedaAntesDeSomar);
  Caso('queda no meio da venda', QuedaNoMeioDaVenda);
  Caso('refaz os dias', RefazOsDias);
  Caso('soma que ficou para depois', SomaDepois);
  Caso('na tela', NaTelaDeVenda);
  Caso('corrige e desiste', CorrigeEDesiste);
  Caso('muitos itens', MuitosItens);
  Caso('em lote', EmLote);
  Caso('tempos', Tempos);
  ClrScr;                           { os detalhes ficam em T_VENDA.LOG }
  Fim;
end.
