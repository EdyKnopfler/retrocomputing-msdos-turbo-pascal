program T_Tabela;
{ Testes do arquivo de registros com indice. Cria e apaga C:\T_CLI.* e
  C:\T_PRO.*. As duas subclasses guardam a chave e a marca de excluido em
  lugares e formatos diferentes, de proposito. }
{$I-}

uses Testes, BPTree, Tabela;

type
  TCpf = array[1..11] of Char;
  TCliente = record
    Excluido: Boolean;
    Cpf: TCpf;
    Nome: string[30];
  end;

  TClientes = object(TTabela)
    constructor Inicia;
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    function Acha(Cpf: TCpf; var C: TCliente): Boolean;
    function Insere(var C: TCliente): Boolean;
    function Altera(Cpf: TCpf; var C: TCliente): Boolean;
    function Exclui(Cpf: TCpf): Boolean;
    function APartirDe(var Cur: TCursor; Cpf: TCpf): Boolean;
    function Proximo(var Cur: TCursor; var C: TCliente): Boolean;
  end;

  TEan = array[1..13] of Char;
  TProduto = record
    Descricao: string[20];
    Centavos: LongInt;
    Ean: TEan;
    Situacao: Char;                 { 'A'tivo ou 'X' }
  end;

  TProdutos = object(TTabela)
    constructor Inicia;
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    function Acha(Ean: TEan; var P: TProduto): Boolean;
    function Insere(var P: TProduto): Boolean;
    function Exclui(Ean: TEan): Boolean;
  end;

const
  ArqCli = 'C:\T_CLI';
  ArqPro = 'C:\T_PRO';

var
  Cli: TClientes;
  Pro: TProdutos;

{ ---------------- clientes ---------------- }

constructor TClientes.Inicia;
begin
  TTabela.Inicia(ArqCli, SizeOf(TCliente), SizeOf(TCpf), 16, 16);
end;

procedure TClientes.PegaChave(var R; var Chave);
begin
  TCpf(Chave) := TCliente(R).Cpf;
end;

function TClientes.Excluido(var R): Boolean;
begin
  Excluido := TCliente(R).Excluido;
end;

procedure TClientes.MarcaExcluido(var R; Sim: Boolean);
begin
  TCliente(R).Excluido := Sim;
end;

function TClientes.Acha(Cpf: TCpf; var C: TCliente): Boolean;
begin
  Acha := TTabela.Acha(Cpf, C);
end;

function TClientes.Insere(var C: TCliente): Boolean;
begin
  Insere := TTabela.Insere(C);
end;

function TClientes.Altera(Cpf: TCpf; var C: TCliente): Boolean;
begin
  Altera := TTabela.Altera(Cpf, C);
end;

function TClientes.Exclui(Cpf: TCpf): Boolean;
begin
  Exclui := TTabela.Exclui(Cpf);
end;

function TClientes.APartirDe(var Cur: TCursor; Cpf: TCpf): Boolean;
begin
  APartirDe := TTabela.APartirDe(Cur, Cpf);
end;

function TClientes.Proximo(var Cur: TCursor; var C: TCliente): Boolean;
begin
  Proximo := TTabela.Proximo(Cur, C);
end;

{ ---------------- produtos ---------------- }

constructor TProdutos.Inicia;
begin
  TTabela.Inicia(ArqPro, SizeOf(TProduto), SizeOf(TEan), 16, 16);
end;

procedure TProdutos.PegaChave(var R; var Chave);
begin
  TEan(Chave) := TProduto(R).Ean;
end;

function TProdutos.Excluido(var R): Boolean;
begin
  Excluido := TProduto(R).Situacao = 'X';
end;

procedure TProdutos.MarcaExcluido(var R; Sim: Boolean);
begin
  if Sim then TProduto(R).Situacao := 'X' else TProduto(R).Situacao := 'A';
end;

function TProdutos.Acha(Ean: TEan; var P: TProduto): Boolean;
begin
  Acha := TTabela.Acha(Ean, P);
end;

function TProdutos.Insere(var P: TProduto): Boolean;
begin
  Insere := TTabela.Insere(P);
end;

function TProdutos.Exclui(Ean: TEan): Boolean;
begin
  Exclui := TTabela.Exclui(Ean);
end;

{ ---------------- apoio ---------------- }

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
  Apaga(ArqCli + '.DAT');
  Apaga(ArqCli + '.IDX');
  Apaga(ArqPro + '.DAT');
  Apaga(ArqPro + '.IDX');
end;

procedure Cpf(K: Integer; var C: TCpf);
var
  S: string[11];
begin
  Str(K:11, S);
  Move(S[1], C, 11);
  for K := 1 to 11 do if C[K] = ' ' then C[K] := '0';
end;

procedure Cliente(K: Integer; var C: TCliente);
var
  S: string[6];
begin
  FillChar(C, SizeOf(C), 0);
  Cpf(K, C.Cpf);
  Str(K, S);
  C.Nome := 'Cliente ' + S;
end;

function Poe(K: Integer): Boolean;
var
  C: TCliente;
begin
  Cliente(K, C);
  Poe := Cli.Insere(C);
end;

function Tira(K: Integer): Boolean;
var
  C: TCpf;
begin
  Cpf(K, C);
  Tira := Cli.Exclui(C);
end;

function NomeDe(K: Integer): string;          { '' = nao achou }
var
  C: TCliente;
  X: TCpf;
begin
  Cpf(K, X);
  if Cli.Acha(X, C) then NomeDe := C.Nome else NomeDe := '';
end;

procedure Cria;
begin
  ApagaTudo;
  Cli.Inicia;
  Confere('abre', Cli.Abre);
end;

procedure Encerra;
begin
  Confere('fecha', Cli.Fecha);
  ApagaTudo;
end;

{$F+}
{ ---------------- casos ---------------- }

procedure Cadastro;
var
  C: TCliente;
  X: TCpf;
begin
  Cria;
  Confere('insere', Poe(10));
  Confere('insere', Poe(5));
  Confere('repetido', not Poe(10));
  ConfereInt('erro', ErChaveRepetida, Cli.Erro);
  ConfereTxt('acha', 'Cliente 5', NomeDe(5));
  ConfereTxt('nao existe', '', NomeDe(7));
  ConfereInt('sem erro', 0, Cli.Erro);

  Cliente(5, C);
  C.Nome := 'Maria';
  Confere('altera', Cli.Altera(C.Cpf, C));
  ConfereTxt('alterado', 'Maria', NomeDe(5));

  Confere('exclui', Tira(5));
  ConfereTxt('sumiu', '', NomeDe(5));
  Confere('nao exclui de novo', not Tira(5));
  Confere('cadastra outra vez', Poe(5));
  ConfereTxt('voltou', 'Cliente 5', NomeDe(5));

  Confere('fecha', Cli.Fecha);
  Confere('reabre', Cli.Abre);
  ConfereTxt('continua la', 'Cliente 10', NomeDe(10));
  Encerra;
end;

{ CPF digitado errado }
procedure CorrigeChave;
var
  C: TCliente;
  Errado: TCpf;
begin
  Cria;
  Confere('insere', Poe(1));
  Confere('insere', Poe(2));
  Cliente(1, C);
  Errado := C.Cpf;
  Cpf(2, C.Cpf);
  Confere('CPF de outro: recusa', not Cli.Altera(Errado, C));
  ConfereInt('erro', ErChaveRepetida, Cli.Erro);
  ConfereTxt('nada mudou', 'Cliente 1', NomeDe(1));
  Cpf(3, C.Cpf);
  Confere('corrige', Cli.Altera(Errado, C));
  ConfereTxt('acha pelo certo', 'Cliente 1', NomeDe(3));
  ConfereTxt('e nao pelo errado', '', NomeDe(1));
  Encerra;
end;

{ No .DAT, so os registros }
procedure ArquivoCru;
var
  F: file of TCliente;
  C: TCliente;
  i: Integer;
begin
  Cria;
  for i := 1 to 3 do Confere('insere', Poe(i));
  Confere('exclui', Tira(2));
  Confere('fecha', Cli.Fecha);
  Assign(F, ArqCli + '.DAT');
  Reset(F);
  ConfereInt('tamanho', 3, FileSize(F));
  for i := 1 to 3 do
  begin
    Read(F, C);
    ConfereInt('excluido so o 2', Ord(i = 2), Ord(C.Excluido));
    Confere('nome', C.Nome = 'Cliente ' + Chr(48 + i));
  end;
  Close(F);
  ApagaTudo;
end;

procedure EmOrdem;
var
  Cur: TCursor;
  C: TCliente;
  X: TCpf;
  i: Integer;
begin
  Cria;
  for i := 1 to 100 do Confere('insere', Poe(i * 37 mod 101));
  Confere('exclui', Tira(50));
  Confere('inicio', Cli.Inicio(Cur));
  for i := 1 to 100 do
    if i <> 50 then
    begin
      Confere('proximo', Cli.Proximo(Cur, C));
      Cpf(i, X);
      Confere('em ordem', C.Cpf = X);
    end;
  Confere('fim', not Cli.Proximo(Cur, C));
  Cpf(50, X);
  Confere('a partir do excluido', Cli.APartirDe(Cur, X));
  Confere('proximo', Cli.Proximo(Cur, C));
  ConfereTxt('o seguinte', 'Cliente 51', C.Nome);
  Encerra;
end;

{ Perde o indice e refaz a partir dos dados }
procedure SemIndice;
var
  i: Integer;
begin
  Cria;
  for i := 1 to 60 do Confere('insere', Poe(i * 7 mod 61));
  for i := 1 to 20 do Confere('exclui', Tira(i * 3));
  Confere('fecha', Cli.Fecha);
  Apaga(ArqCli + '.IDX');

  Confere('abre sem indice', Cli.Abre);
  Confere('avisa', Cli.PrecisaReindexar);
  Confere('nao deixa inserir', not Poe(500));
  ConfereInt('erro', ErPrecisaReindexar, Cli.Erro);
  Confere('fecha sem reindexar', Cli.Fecha);
  Confere('abre de novo', Cli.Abre);
  Confere('continua avisando', Cli.PrecisaReindexar);

  Confere('reindexa', Cli.Reindexa);
  ConfereInt('nenhum repetido', 0, Cli.Repetidos);
  Confere('nao avisa mais', not Cli.PrecisaReindexar);
  for i := 1 to 60 do
    Confere('so os nao excluidos', (NomeDe(i) = '') = (i mod 3 = 0));
  Confere('volta a inserir', Poe(500));
  Encerra;
end;

{ Queda depois dos dados e antes do indice: registro que o indice ignora.
  O usuario cadastra de novo, e ficam dois; vale o mais novo }
procedure QuedaEntreOsDois;
var
  F: file of TCliente;
  C: TCliente;
begin
  Cria;
  Confere('insere', Poe(1));
  Confere('fecha', Cli.Fecha);
  Assign(F, ArqCli + '.DAT');
  Reset(F);
  Seek(F, 1);
  Cliente(2, C);
  C.Nome := 'Antigo';
  Write(F, C);
  FillChar(C, SizeOf(C), 0);        { e um que ficou zerado }
  Write(F, C);
  Close(F);
  Confere('abre', Cli.Abre);
  ConfereTxt('o indice nao conhece', '', NomeDe(2));
  Confere('cadastra de novo', Poe(2));
  Confere('reindexa', Cli.Reindexa);
  ConfereInt('um repetido', 1, Cli.Repetidos);
  ConfereTxt('vale o novo', 'Cliente 2', NomeDe(2));
  FillChar(C, SizeOf(C), 0);
  Confere('o zerado nao entrou', not Cli.Acha(C.Cpf, C));
  Confere('exclui', Tira(2));
  Confere('reindexa outra vez', Cli.Reindexa);
  ConfereTxt('o antigo nao ressuscita', '', NomeDe(2));
  Encerra;
end;

procedure CompactaTudo;
var
  F: file of TCliente;
  C: TCliente;
  i: Integer;
begin
  Cria;
  Confere('compacta vazia', Cli.Compacta);
  for i := 1 to 90 do Confere('insere', Poe(i * 10 mod 91));
  for i := 1 to 30 do Confere('exclui', Tira(i * 3));
  ConfereInt('ocupa 90', 90, Cli.Dados.NumPaginas);
  Confere('compacta', Cli.Compacta);
  ConfereInt('tirou 30', 30, Cli.Retirados);
  ConfereInt('ocupa 60', 60, Cli.Dados.NumPaginas);
  for i := 1 to 90 do
    if i mod 3 = 0 then ConfereTxt('excluido', '', NomeDe(i))
    else Confere('continua', Pos('Cliente ', NomeDe(i)) = 1);
  Confere('insere depois', Poe(3));
  Confere('compacta sem excluidos', Cli.Compacta);
  ConfereInt('nada a tirar', 0, Cli.Retirados);

  for i := 1 to 90 do
    if i mod 3 <> 0 then Confere('exclui', Tira(i));
  Confere('compacta', Cli.Compacta);
  Confere('fecha', Cli.Fecha);
  Assign(F, ArqCli + '.DAT');
  Reset(F);
  ConfereInt('no disco, so um', 1, FileSize(F));
  Read(F, C);
  Close(F);
  ConfereTxt('o certo', 'Cliente 3', C.Nome);
  ApagaTudo;
end;

{ Como fica o arquivo se a luz cair antes do corte: 1, 3 e 4 ja desceram, e
  as copias antigas do 3 e do 4 continuam no fim }
procedure CompactaInterrompida;
const
  Ordem: array[1..5] of Integer = (1, 3, 4, 3, 4);
var
  F: file of TCliente;
  C: TCliente;
  i: Integer;
begin
  ApagaTudo;
  Assign(F, ArqCli + '.DAT');
  Rewrite(F);
  for i := 1 to 5 do
  begin
    Cliente(Ordem[i], C);
    Write(F, C);
  end;
  Close(F);
  Cli.Inicia;
  Confere('abre', Cli.Abre);
  Confere('pede para reindexar', Cli.PrecisaReindexar);
  Confere('compacta de novo', Cli.Compacta);
  ConfereInt('dobrados', 2, Cli.Repetidos);
  Confere('e na seguinte eles saem', Cli.Compacta);
  ConfereInt('ficam 3', 3, Cli.Dados.NumPaginas);
  ConfereTxt('1', 'Cliente 1', NomeDe(1));
  ConfereTxt('3', 'Cliente 3', NomeDe(3));
  ConfereTxt('4', 'Cliente 4', NomeDe(4));
  Encerra;
end;

procedure DuasTabelas;
var
  P: TProduto;
  i: Integer;
begin
  Cria;
  Pro.Inicia;
  Confere('abre produtos', Pro.Abre);
  for i := 1 to 50 do
  begin
    Confere('cliente', Poe(i));
    FillChar(P, SizeOf(P), 0);
    P.Ean := '7891000000000';
    P.Ean[12] := Chr(48 + i div 10);
    P.Ean[13] := Chr(48 + i mod 10);
    P.Centavos := i * 100;
    Confere('produto', Pro.Insere(P));
  end;
  P.Ean := '7891000000025';
  Confere('exclui produto', Pro.Exclui(P.Ean));
  Confere('reindexa produtos', Pro.Reindexa);
  Confere('excluido nao volta', not Pro.Acha(P.Ean, P));
  P.Ean := '7891000000026';
  Confere('acha produto', Pro.Acha(P.Ean, P));
  ConfereInt('preco', 2600, P.Centavos);
  ConfereTxt('cliente 25 continua', 'Cliente 25', NomeDe(25));
  Confere('fecha produtos', Pro.Fecha);
  Encerra;
end;

procedure Tempos;
const
  N = 1000;
var
  i: Integer;
  T: LongInt;

  procedure Diz(M: string; Qtd: Integer);
  var
    X: string[12];
  begin
    Str((MemL[$40:$6C] - T) * 54.9254 / Qtd:0:2, X);
    Nota(M + ': ' + X + ' ms por registro');
  end;

begin
  Cria;
  T := MemL[$40:$6C];
  for i := 1 to N do
    if not Poe(LongInt(i) * 377 mod 1009) then Confere('insere', False);
  Diz('cadastrar', N);
  T := MemL[$40:$6C];
  for i := 1 to 500 do
    if NomeDe(LongInt(i) * 377 mod 1009) = '' then Confere('acha', False);
  Diz('achar', 500);
  T := MemL[$40:$6C];
  Confere('reindexa', Cli.Reindexa);
  Diz('reindexar', N);
  for i := 1 to N do
    if Odd(i) then
      if not Tira(LongInt(i) * 377 mod 1009) then Confere('exclui', False);
  T := MemL[$40:$6C];
  Confere('compacta', Cli.Compacta);
  Diz('compactar, com metade excluida', N);
  Encerra;
end;
{$F-}

begin
  Inicio('T_TABELA');
  Caso('cadastra, altera, exclui', Cadastro);
  Caso('corrige chave digitada errada', CorrigeChave);
  Caso('arquivo so com registros crus', ArquivoCru);
  Caso('leitura em ordem', EmOrdem);
  Caso('indice perdido: reindexa', SemIndice);
  Caso('queda entre dados e indice', QuedaEntreOsDois);
  Caso('compacta', CompactaTudo);
  Caso('compactacao interrompida', CompactaInterrompida);
  Caso('duas tabelas', DuasTabelas);
  Caso('tempos', Tempos);
  Fim;
end.
