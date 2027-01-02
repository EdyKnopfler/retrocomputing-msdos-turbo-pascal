program T_Busca;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes da busca por nome, digitando na tela. Cria e apaga
  arquivos em C:\T_BUS. }
{$I-}

uses Maquina, Crt, Testes, Roteiro, Collate, Tabela, Lista, Busca,
  Clientes, Produtos;

const
  Pasta = Raiz + 'T_BUS' + Barra;

var
  Rot: TRoteiro;
  Col: TCollate;
  Tab: TClientes;
  TabP: TProdutos;
  Cli: TCadClientes;
  Pro: TCadProdutos;
  LCli: TListaClientes;
  LPro: TListaProdutos;
  BCli, BPro: TBusca;

procedure Apaga(Nome: string);
var
  F: file;
begin
  Assign(F, Nome);
  Erase(F);
  if IOResult <> 0 then;
end;

procedure ApagaTudo;
begin
  Apaga(Pasta + 'CLIENTE.DAT');
  Apaga(Pasta + 'CLIENTE.IDX');
  Apaga(Pasta + 'CLIENTE.IX1');
  Apaga(Pasta + 'PRODUTO.DAT');
  Apaga(Pasta + 'PRODUTO.IDX');
  Apaga(Pasta + 'PRODUTO.IX1');
end;

procedure Abre;
begin
  MkDir(Raiz + 'T_BUS');
  if IOResult <> 0 then;
  ApagaTudo;
  Rot.Inicia;
  Col.ParaPagina(850);
  Tab.Inicia(Pasta, 8, @Col);
  TabP.Inicia(Pasta, 8, @Col);
  Confere('abre clientes', Tab.Abre);
  Confere('abre produtos', TabP.Abre);
  Cli.Inicia(@Rot, @Tab);
  Pro.Inicia(@Rot, @TabP);
  LCli.Inicia(@Rot, @Tab);
  LPro.Inicia(@Rot, @TabP);
  BCli.Inicia(@LCli, @Cli, 'Buscar cliente');
  BPro.Inicia(@LPro, @Pro, 'Buscar produto');
end;

procedure Encerra;
begin
  Confere('fecha', Tab.Fecha);
  Confere('fecha', TabP.Fecha);
  ApagaTudo;
  RmDir(Raiz + 'T_BUS');
  if IOResult <> 0 then;
end;

{ Os roteiros terminam com Esc no campo, que sai da busca }
procedure Digita(S: string);
begin
  Rot.Digita(S);
  BCli.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
end;

{ Cada cliente com um CPF que termina em N }
procedure Poe(N: Integer; Nome: string);
var
  C: TCliente;
  S: string[11];
begin
  FillChar(C, SizeOf(C), 0);
  Str(N: 11, S);
  while Pos(' ', S) > 0 do S[Pos(' ', S)] := '0';
  Move(S[1], C.Cpf, 11);
  C.Nome := Nome;
  Confere('insere', Tab.Insere(C));
end;

function NomeDe(Cpf: TCpf): string;
var
  C: TCliente;
begin
  if Tab.Acha(Cpf, C) then NomeDe := C.Nome else NomeDe := '';
end;

{ Os nomes na janela da lista, na ordem, separados por virgula }
function Janela(var L: TLista; Tam: Byte): string;
var
  S: string;
  i: Integer;
begin
  S := '';
  for i := 1 to L.Qtd do
    S := S + Copy(L.Linha[i], 1, Tam) + ',';
  Janela := S;
end;

procedure Cinco;
begin
  Abre;
  Poe(1, 'Maria Souza');
  Poe(2, 'MARIA ALVES');
  Poe(3, 'Mario Dias');
  Poe(4, 'Bia Rocha');
  Poe(5, 'maria');
end;

function Numero(N: Integer): string;
var
  S: string[4];
begin
  Str(N + 1000, S);
  Numero := Copy(S, 2, 3);
end;

{ N clientes: Nome 001, Nome 002... e um antes e um depois }
procedure Muitos(Quantos: Integer);
var
  i: Integer;
begin
  Abre;
  Tab.Dados.Sincrono := False;
  Tab.Indice.Paginas.Sincrono := False;
  Tab.Sec[1]^.Paginas.Sincrono := False;
  Poe(901, 'Abel');
  Poe(902, 'Zeca');
  for i := Quantos downto 1 do
  begin
    Poe(i, 'Nome ' + Numero(i));
  end;
end;

{$F+}
procedure SoOsQueCombinam;
begin
  Cinco;
  Confere('acha', LCli.Procura('maria'));
  ConfereTxt('so os que comecam assim', 'maria      ,MARIA ALVES,Maria Souza,',
    Janela(LCli, 11));
  Confere('prefixo menor', LCli.Procura('MARI'));
  ConfereInt('mais um', 4, LCli.Qtd);
  Confere('com espaco', LCli.Procura('maria s'));
  ConfereInt('um', 1, LCli.Qtd);
  Confere('nenhum', not LCli.Procura('x'));
  ConfereInt('sem erro', 0, Tab.Erro);
  Encerra;
end;

procedure EscolheEEdita;
begin
  Cinco;
  { segunda da lista; edita o nome; a lista ve a mudanca }
  Digita('maria{N}{B}{N}e2{G}{S}');
  ConfereTxt('abriu a segunda', 'MARIA ALVES2', NomeDe('00000000002'));
  Digita('maria alves2{N}{N}rs{S}');
  ConfereTxt('removeu', '', NomeDe('00000000002'));
  Confere('some da lista', not LCli.Procura('maria a'));
  Encerra;
end;

procedure EscVolta;
begin
  Cinco;
  { Esc na lista volta ao campo, com o texto: completa e acha outro }
  Digita('mari{N}{S}o{N}{N}e3{G}{S}');
  ConfereTxt('achou o Mario', 'Mario Dias3', NomeDe('00000000003'));
  Digita('xis{N}{A}{A}{A}bia{N}{N}v{S}');
  ConfereTxt('nada mudou', 'Bia Rocha', NomeDe('00000000004'));
  Digita('{N}{S}');
  Encerra;
end;

procedure Rolagem;
var
  i: Integer;

  procedure Lista(Nome, Teclas, Linha: string);
  begin
    Rot.Digita(Teclas);
    Confere('escolheu', LCli.Executa);
    ConfereTxt(Nome, Linha, Copy(LCli.Linha[LCli.Atual], 1, 8));
  end;

begin
  Muitos(60);
  Confere('acha', LCli.Procura('nome'));
  ConfereInt('enche a janela', LCli.Altura, LCli.Qtd);
  Lista('primeiro', '{C}{N}', 'Nome 001');
  Lista('pagina', '{V}{N}', 'Nome 017');
  ConfereTxt('rolou uma', 'Nome 002', Copy(LCli.Linha[1], 1, 8));
  Lista('mais tres', '{V}{B}{B}{N}', 'Nome 035');
  Lista('alem do fim', '{V}{V}{V}{B}{N}', 'Nome 060');
  ConfereTxt('janela cheia no fim', 'Nome 045', Copy(LCli.Linha[1], 1, 8));
  Lista('sobe', '{P}{N}', 'Nome 044');
  Lista('alem do comeco', '{P}{P}{P}{P}{C}{N}', 'Nome 001');
  for i := 1 to LCli.Altura do
    ConfereTxt('janela', 'Nome ' + Numero(i), Copy(LCli.Linha[i], 1, 8));
  Lista('volta ao comeco', '{V}{V}{H}{N}', 'Nome 001');
  Encerra;
end;

procedure OQueAparece;
begin
  Cinco;
  Confere('acha', LCli.Procura('maria'));
  TextBackground(Black);
  ClrScr;
  Rot.Digita('{B}{N}');
  Confere('escolhe', LCli.Executa);
  ConfereTxt('nome', ' MARIA ALVES ', NaTela(2, 7, 13));
  ConfereTxt('cpf', '000.000.000-02', NaTela(55, 7, 14));
  ConfereInt('selecionada em azul', $1F, CorNaTela(3, 7));
  ConfereInt('a outra nao', $07, CorNaTela(3, 6));
  ConfereTxt('vazio abaixo', '     ', NaTela(3, 9, 5));
  Encerra;
end;

procedure DeProdutos;
var
  P: TProduto;
begin
  Abre;
  FillChar(P, SizeOf(P), 0);
  P.Barras := '7891000100103';
  P.Descricao := 'Leite';
  P.Preco := 549;
  Confere('insere', TabP.Insere(P));
  Confere('acha', LPro.Procura('lei'));
  ConfereTxt('linha', Esquerda('Leite', 52) + '      5,49', LPro.Linha[1]);
  Rot.Digita('lei{N}{N}e{B}{A}{A}5{G}{S}');
  BPro.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
  Confere('acha', TabP.Acha('7891000100103', P));
  ConfereInt('preco novo', 550, P.Preco);
  Encerra;
end;

procedure Tempos;
var
  T: LongInt;

  function Ticks: LongInt;
  begin
    Ticks := Tiques;
  end;

  procedure Relata(M: string; Desde: LongInt; Qtd: Integer);
  var
    X: string[12];
  begin
    Str((Ticks - Desde) * 54.9254 / Qtd: 0: 0, X);
    NotaTempo(M + ': ' + X + ' ms');
  end;

begin
  Muitos(300);
  T := Ticks;
  Confere('acha', LCli.Procura('nome'));
  Relata('abrir a lista', T, 1);
  Rot.Digita('{V}{V}{V}{V}{V}{N}');
  T := Ticks;
  Confere('desce', LCli.Executa);
  Relata('cada PgDn', T, 5);
  Rot.Digita('{P}{P}{P}{P}{P}{N}');
  T := Ticks;
  Confere('sobe', LCli.Executa);
  Relata('cada PgUp', T, 5);
  Encerra;
end;
{$F-}

begin
  Inicio('T_BUSCA');
  Caso('so os que combinam', SoOsQueCombinam);
  Caso('escolhe, edita e remove', EscolheEEdita);
  Caso('Esc volta ao campo', EscVolta);
  Caso('rolagem', Rolagem);
  Caso('o que aparece na tela', OQueAparece);
  Caso('produtos', DeProdutos);
  Caso('tempos', Tempos);
  ClrScr;                           { os detalhes ficam em T_BUSCA.LOG }
  Fim;
end.
