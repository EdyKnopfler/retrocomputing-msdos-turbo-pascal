program Lojinha;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Sistema de controle de lojinha. Configuracao em LOJINHA.CFG, na pasta do
  programa; os cadastros ficam na pasta indicada la. }

uses Crt, Config, Teclado, Tabela, Cadastro, Lista, Busca, Clientes, Produtos, Vendas,
  TelaVend, Loja, Relator, TelaRel;

var
  Teclas: TTeclado;
  L: TLoja;
  TelaCli: TCadClientes;
  TelaPro: TCadProdutos;
  ListaCli: TListaClientes;
  ListaPro: TListaProdutos;
  BuscaCli, BuscaPro: TBusca;
  Relogio: TRelogio;
  TelaVenda: TTelaVenda;
  PorDia: TVendasPorDia;
  PorProduto: TPorProduto;
  PorCliente: TPorCliente;
  TelaPorDia, TelaPorProduto, TelaPorCliente: TTelaRelatorio;
  Opcao: Char;
  T: Word;

procedure AvisaSe(var Tab: TTabela; Nome: string);
begin
  if Tab.PrecisaReindexar then
    WriteLn('  ATENCAO: ', Nome, ' precisa ser reindexado. Use a opcao 9.');
end;

procedure Compacta(var Tab: TTabela; Nome: string);
begin
  Write('  ', Nome, '... ');
  if Tab.Compacta then
    WriteLn('pronto. Excluidos retirados: ', Tab.Retirados)
  else WriteLn(TextoErro(Tab.Erro));
end;

procedure Manutencao;
begin
  ClrScr;
  WriteLn;
  WriteLn(' Manutencao: compacta os arquivos e refaz os indices');
  WriteLn;
  WriteLn('  Pode demorar. Nao desligue o computador.');
  Write('  Continuar? (S/N) ');
  if UpCase(Chr(Lo(Teclas.Le))) <> 'S' then Exit;
  WriteLn;
  WriteLn;
  Compacta(L.Clientes, 'Clientes');
  Compacta(L.Produtos, 'Produtos');
  Compacta(L.Dias, 'Totais por dia');
  if not L.Vendas.Confere then
    WriteLn('  Soma das vendas: ', TextoErro(L.Vendas.Erro));
  WriteLn;
  Write('  Tecle algo para voltar ');
  if Teclas.Le = 0 then;
end;

procedure Menu;
begin
  TextColor(LightGray);
  TextBackground(Black);
  ClrScr;
  WriteLn;
  TextColor(White);
  WriteLn(' Sistema de Controle de Lojinha');
  TextColor(LightGray);
  WriteLn;
  WriteLn('  1. Cadastro de clientes');
  WriteLn('  2. Cadastro de produtos');
  WriteLn('  3. Buscar cliente');
  WriteLn('  4. Buscar produto');
  WriteLn('  5. Venda');
  WriteLn('  6. Relatorio: vendas por dia');
  WriteLn('  7. Relatorio: faturamento por produto');
  WriteLn('  8. Relatorio: faturamento por cliente');
  WriteLn('  9. Manutencao');
  WriteLn('  0. Sair');
  GotoXY(2, 25);
  Write('Cadastros em ', Encurta(L.Pasta, 60));
  GotoXY(1, 14);
  WriteLn;
  TextColor(Yellow);
  AvisaSe(L.Clientes, 'Clientes');
  AvisaSe(L.Produtos, 'Produtos');
  AvisaSe(L.Dias, 'Totais por dia');
  TextColor(LightGray);
  WriteLn;
  Write('  Opcao: ');
end;

begin
  CheckBreak := False;              { Ctrl-Break nao derruba o programa }
  Teclas.Inicia;
  Relogio.Inicia;
  L.Abre(@Relogio);
  if L.Vendas.Erro <> 0 then
  begin
    WriteLn('Vendas: ', TextoErro(L.Vendas.Erro), '. Tecle algo para continuar');
    if Teclas.Le = 0 then;
  end;
  TelaCli.Inicia(@Teclas, @L.Clientes);
  TelaPro.Inicia(@Teclas, @L.Produtos);
  ListaCli.Inicia(@Teclas, @L.Clientes);
  ListaPro.Inicia(@Teclas, @L.Produtos);
  BuscaCli.Inicia(@ListaCli, @TelaCli, 'Buscar cliente');
  BuscaPro.Inicia(@ListaPro, @TelaPro, 'Buscar produto');
  TelaVenda.Inicia(@Teclas, @L.Clientes, @L.Produtos, @L.Vendas, @BuscaPro);
  PorDia.Inicia(L.Pasta, @L.Dias);
  TelaPorDia.Inicia(@Teclas, @PorDia, @Relogio);
  PorProduto.Inicia(L.Pasta);
  TelaPorProduto.Inicia(@Teclas, @PorProduto, @Relogio);
  PorCliente.Inicia(L.Pasta);
  TelaPorCliente.Inicia(@Teclas, @PorCliente, @Relogio);
  repeat
    Menu;
    repeat
      T := Teclas.Le;
      if T < 256 then Opcao := Chr(T) else Opcao := #0;
    until Opcao in ['0'..'9'];
    case Opcao of
      '1': TelaCli.Executa;
      '2': TelaPro.Executa;
      '3': BuscaCli.Executa;
      '4': BuscaPro.Executa;
      '5': TelaVenda.Executa;
      '6': TelaPorDia.Executa;
      '7': TelaPorProduto.Executa;
      '8': TelaPorCliente.Executa;
      '9': Manutencao;
    end;
  until Opcao = '0';
  ClrScr;
  L.Fecha;
end.
