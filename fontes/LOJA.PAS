unit Loja;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ As tabelas da lojinha, abertas conforme a configuracao. Usada pelo programa e
  pelos utilitarios. }

interface

uses Collate, Config, Clientes, Produtos, Vendas;

type
  TLoja = object
    Cfg: TConfig;
    Pasta: string;                  { dos dados, com a barra no fim }
    Texto: TCollate;
    Pagina: Word;                   { de codigo do DOS }
    Clientes: TClientes;
    Produtos: TProdutos;
    Dias: TDias;
    Vendas: TVendas;

    { Avisa e encerra o programa se nao conseguir. Soma as vendas que uma
      queda deixou para tras; se isso falhar, o motivo fica em Vendas.Erro }
    procedure Abre(ARelogio: PRelogio);
    procedure Fecha;

    { interno }
    procedure PreparaPasta;
  end;

implementation

uses Crt, Tabela, Cadastro;

{ Pergunta antes de criar: pode ser so um engano na configuracao }
procedure TLoja.PreparaPasta;
begin
  if PastaExiste(Pasta) then Exit;
  Write('A pasta dos cadastros, ', Pasta, ', nao existe. Criar? (S/N) ');
  if UpCase(ReadKey) <> 'S' then
  begin
    WriteLn;
    WriteLn('Confira a linha Dados= em ', Cfg.Arquivo);
    Halt(1);
  end;
  WriteLn;
  {$I-}
  MkDir(Pasta);
  {$I+}
  if IOResult = 0 then Exit;
  WriteLn('Nao foi possivel criar ', Pasta);
  Halt(1);
end;

procedure AbreTabela(var Tab: TTabela; Nome: string);
begin
  if Tab.Abre then Exit;
  WriteLn('Nao foi possivel abrir ', Nome, '. ', TextoErro(Tab.Erro));
  Halt(1);
end;

procedure TLoja.Abre(ARelogio: PRelogio);
begin
  Cfg.Inicia(PastaDoPrograma + 'LOJINHA.CFG');
{$IFDEF FPC}
  Pasta := Cfg.Texto('Dados', PastaDoPrograma + 'lojdados');
{$ELSE}
  Pasta := Cfg.Texto('Dados', 'C:\LOJDADOS');
{$ENDIF}
  PreparaPasta;
  Pasta := ComBarra(Pasta);
  Pagina := Cfg.Numero('Pagina', 437, 0, 65535);
{$IFDEF FPC}
  if not UsaTerminal(Cfg.Texto('Terminal', 'UTF-8')) then
  begin
    WriteLn('Confira a linha Terminal= em ', Cfg.Arquivo);
    Halt(1);
  end;
  if not UsaPagina(Pagina) then
  begin
    WriteLn('Pagina de codigo desconhecida: ', Pagina);
    WriteLn('Confira a linha Pagina= em ', Cfg.Arquivo);
    Halt(1);
  end;
{$ENDIF}
  Texto.ParaPagina(Pagina);
  Clientes.Inicia(Pasta, Cfg.Numero('CacheClientes', 32, 8, 16000), @Texto);
  Produtos.Inicia(Pasta, Cfg.Numero('CacheProdutos', 32, 8, 16000), @Texto);
  Dias.Inicia(Pasta, 8);
  AbreTabela(Clientes, 'clientes');
  AbreTabela(Produtos, 'produtos');
  AbreTabela(Dias, 'totais por dia');
  Vendas.Inicia(Pasta, @Dias, ARelogio);
  if not Dias.PrecisaReindexar then
    if Vendas.Confere then;
end;

procedure TLoja.Fecha;
begin
  if not Vendas.Fecha then WriteLn('Vendas: ', TextoErro(Vendas.Erro));
  if not Dias.Fecha then WriteLn('Totais por dia: ', TextoErro(Dias.Erro));
  if not Clientes.Fecha then WriteLn('Clientes: ', TextoErro(Clientes.Erro));
  if not Produtos.Fecha then WriteLn('Produtos: ', TextoErro(Produtos.Erro));
end;

end.
