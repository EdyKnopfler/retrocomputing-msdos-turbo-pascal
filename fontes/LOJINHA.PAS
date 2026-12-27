program Lojinha;
{ Sistema de controle de lojinha. Configuracao em LOJINHA.CFG, na pasta atual. }

uses Crt, Teclado, Collate, Tabela, Cadastro, Config, Clientes, Produtos;

var
  Teclas: TTeclado;
  Cfg: TConfig;
  Texto: TCollate;
  TabCli: TClientes;
  TabPro: TProdutos;
  TelaCli: TCadClientes;
  TelaPro: TCadProdutos;
  Opcao: Char;
  T: Word;

procedure Abre(var Tab: TTabela; Nome: string);
begin
  if Tab.Abre then Exit;
  WriteLn('Nao foi possivel abrir ', Nome, '. ', TextoErro(Tab.Erro));
  Halt(1);
end;

procedure AvisaSe(var Tab: TTabela; Nome: string);
begin
  if Tab.PrecisaReindexar then
    WriteLn('  ATENCAO: ', Nome, ' precisa ser reindexado. Use a opcao 3.');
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
  WriteLn('  3. Manutencao');
  WriteLn('  0. Sair');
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
  Cfg.Inicia('LOJINHA.CFG');
  Texto.ParaPagina(Cfg.Numero('Pagina', 437, 0, 65535));
  TabCli.Inicia('', Cfg.Numero('CacheClientes', 32, 8, 16000), @Texto);
  TabPro.Inicia('', Cfg.Numero('CacheProdutos', 32, 8, 16000), @Texto);
  Abre(TabCli, 'clientes');
  Abre(TabPro, 'produtos');
  TelaCli.Inicia(@Teclas, @TabCli);
  TelaPro.Inicia(@Teclas, @TabPro);
  repeat
    Menu;
    repeat
      T := Teclas.Le;
      if T < 256 then Opcao := Chr(T) else Opcao := #0;
    until Opcao in ['0'..'3'];
    case Opcao of
      '1': TelaCli.Executa;
      '2': TelaPro.Executa;
      '3': Manutencao;
    end;
  until Opcao = '0';
  ClrScr;
  if not TabCli.Fecha then WriteLn('Clientes: ', TextoErro(TabCli.Erro));
  if not TabPro.Fecha then WriteLn('Produtos: ', TextoErro(TabPro.Erro));
end.
