program Lojinha;
{ Sistema de controle de lojinha. Configuracao em LOJINHA.CFG, na pasta do
  programa; os cadastros ficam na pasta indicada la. }

uses Crt, Teclado, Collate, Tabela, Cadastro, Config, Lista, Busca, Clientes,
  Produtos;

var
  Teclas: TTeclado;
  Cfg: TConfig;
  Dados: string;                    { pasta dos cadastros }
  Texto: TCollate;
  TabCli: TClientes;
  TabPro: TProdutos;
  TelaCli: TCadClientes;
  TelaPro: TCadProdutos;
  ListaCli: TListaClientes;
  ListaPro: TListaProdutos;
  BuscaCli, BuscaPro: TBusca;
  Opcao: Char;
  T: Word;

{ Pergunta antes de criar: pode ser so um engano na configuracao }
procedure PreparaPasta;
begin
  if PastaExiste(Dados) then Exit;
  Write('A pasta dos cadastros, ', Dados, ', nao existe. Criar? (S/N) ');
  if UpCase(Chr(Lo(Teclas.Le))) <> 'S' then
  begin
    WriteLn;
    WriteLn('Confira a linha Dados= em ', Cfg.Arquivo);
    Halt(1);
  end;
  WriteLn;
  {$I-}
  MkDir(Dados);
  {$I+}
  if IOResult = 0 then Exit;
  WriteLn('Nao foi possivel criar ', Dados);
  Halt(1);
end;

procedure Abre(var Tab: TTabela; Nome: string);
begin
  if Tab.Abre then Exit;
  WriteLn('Nao foi possivel abrir ', Nome, '. ', TextoErro(Tab.Erro));
  Halt(1);
end;

procedure AvisaSe(var Tab: TTabela; Nome: string);
begin
  if Tab.PrecisaReindexar then
    WriteLn('  ATENCAO: ', Nome, ' precisa ser reindexado. Use a opcao 5.');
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
  Compacta(TabCli, 'Clientes');
  Compacta(TabPro, 'Produtos');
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
  WriteLn('  5. Manutencao');
  WriteLn('  0. Sair');
  GotoXY(2, 25);
  Write('Cadastros em ', Dados);
  GotoXY(1, 10);
  WriteLn;
  TextColor(Yellow);
  AvisaSe(TabCli, 'Clientes');
  AvisaSe(TabPro, 'Produtos');
  TextColor(LightGray);
  WriteLn;
  Write('  Opcao: ');
end;

begin
  CheckBreak := False;              { Ctrl-Break nao derruba o programa }
  Teclas.Inicia;
  Cfg.Inicia(PastaDoPrograma + 'LOJINHA.CFG');
  Dados := Cfg.Texto('Dados', 'C:\LOJDADOS');
  PreparaPasta;
  Dados := ComBarra(Dados);
  Texto.ParaPagina(Cfg.Numero('Pagina', 437, 0, 65535));
  TabCli.Inicia(Dados, Cfg.Numero('CacheClientes', 32, 8, 16000), @Texto);
  TabPro.Inicia(Dados, Cfg.Numero('CacheProdutos', 32, 8, 16000), @Texto);
  Abre(TabCli, 'clientes');
  Abre(TabPro, 'produtos');
  TelaCli.Inicia(@Teclas, @TabCli);
  TelaPro.Inicia(@Teclas, @TabPro);
  ListaCli.Inicia(@Teclas, @TabCli);
  ListaPro.Inicia(@Teclas, @TabPro);
  BuscaCli.Inicia(@ListaCli, @TelaCli, 'Buscar cliente');
  BuscaPro.Inicia(@ListaPro, @TelaPro, 'Buscar produto');
  repeat
    Menu;
    repeat
      T := Teclas.Le;
      if T < 256 then Opcao := Chr(T) else Opcao := #0;
    until Opcao in ['0'..'5'];
    case Opcao of
      '1': TelaCli.Executa;
      '2': TelaPro.Executa;
      '3': BuscaCli.Executa;
      '4': BuscaPro.Executa;
      '5': Manutencao;
    end;
  until Opcao = '0';
  ClrScr;
  if not TabCli.Fecha then WriteLn('Clientes: ', TextoErro(TabCli.Erro));
  if not TabPro.Fecha then WriteLn('Produtos: ', TextoErro(TabPro.Erro));
end.
