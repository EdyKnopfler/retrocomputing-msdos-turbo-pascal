program T_Tabela;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes do arquivo de registros com indice. Cria e apaga C:\T_CLI.* e
  C:\T_PRO.*. As duas subclasses guardam a chave e a marca de excluido em
  lugares e formatos diferentes, de proposito. }
{$I-}

uses Maquina, Testes, Queda, Chaves, Collate, BPTree, Tabela;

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

  { com dois indices secundarios }
  TPessoa = record
    Excluido: Boolean;
    Codigo: array[1..2] of Byte;
    Nome: string[20];
    Cidade: string[15];
  end;
  TChNome = array[1..20] of Char;
  TChCidade = array[1..15] of Char;

  TPessoas = object(TTabela)
    Texto: TCollate;
    constructor Inicia(ComCidade: Boolean; ColCidade: PCollate);
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    procedure PegaSecundaria(N: Integer; var R; var Chave); virtual;
    function Insere(Cod: Integer; ANome, ACidade: string): Boolean;
    function Altera(Cod, Novo: Integer; ANome, ACidade: string): Boolean;
    function Exclui(Cod: Integer): Boolean;
    function Lista(N: Integer; Desde: string): string;
  end;

const
  PorNome = 1;
  PorCidade = 2;
  ArqPes = Raiz + 'T_PES';
  ArqCli = Raiz + 'T_CLI';
  ArqPro = Raiz + 'T_PRO';

var
  Cli: TClientes;
  Pes: TPessoas;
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

{ ---------------- pessoas ---------------- }

constructor TPessoas.Inicia(ComCidade: Boolean; ColCidade: PCollate);
begin
  Texto.SemAcento850;
  TTabela.Inicia(ArqPes, SizeOf(TPessoa), 2, 8, 8);
  Secundario(SizeOf(TChNome), 8, @Texto);
  if ComCidade then Secundario(SizeOf(TChCidade), 8, ColCidade);
end;

procedure TPessoas.PegaChave(var R; var Chave);
begin
  Move(TPessoa(R).Codigo, Chave, 2);
end;

function TPessoas.Excluido(var R): Boolean;
begin
  Excluido := TPessoa(R).Excluido;
end;

procedure TPessoas.MarcaExcluido(var R; Sim: Boolean);
begin
  TPessoa(R).Excluido := Sim;
end;

procedure TPessoas.PegaSecundaria(N: Integer; var R; var Chave);
begin
  case N of
    PorNome: ChaveTexto(TPessoa(R).Nome, Chave, SizeOf(TChNome));
    PorCidade: ChaveTexto(TPessoa(R).Cidade, Chave, SizeOf(TChCidade));
  end;
end;

procedure Pessoa(Cod: Integer; Nome, Cidade: string; var P: TPessoa);
begin
  FillChar(P, SizeOf(P), 0);
  P.Codigo[1] := Hi(Cod);
  P.Codigo[2] := Lo(Cod);
  P.Nome := Nome;
  P.Cidade := Cidade;
end;

function TPessoas.Insere(Cod: Integer; ANome, ACidade: string): Boolean;
var
  P: TPessoa;
begin
  Pessoa(Cod, ANome, ACidade, P);
  Insere := TTabela.Insere(P);
end;

function TPessoas.Altera(Cod, Novo: Integer; ANome, ACidade: string): Boolean;
var
  Velha, P: TPessoa;
begin
  Pessoa(Cod, '', '', Velha);
  Pessoa(Novo, ANome, ACidade, P);
  Altera := TTabela.Altera(Velha.Codigo, P);
end;

function TPessoas.Exclui(Cod: Integer): Boolean;
var
  P: TPessoa;
begin
  Pessoa(Cod, '', '', P);
  Exclui := TTabela.Exclui(P.Codigo);
end;

{ Os codigos (ate 9), na ordem do indice N, a partir do texto }
function TPessoas.Lista(N: Integer; Desde: string): string;
var
  C: TCursor;
  K: array[1..20] of Char;
  P: TPessoa;
  S: string;
begin
  S := '';
  ChaveTexto(Desde, K, TamSec[N]);
  if APartirDePor(N, C, K) then
    while ProximoPor(N, C, P) do S := S + Chr(48 + P.Codigo[2]);
  if Erro <> 0 then S := S + '!';
  Lista := S;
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

function ExisteArq(Nome: string): Boolean;
var
  F: file;
begin
  Assign(F, Nome);
  Reset(F, 1);
  ExisteArq := IOResult = 0;
  Close(F);
  if IOResult <> 0 then;
end;

{ O que sobra de uma compactacao interrompida }
function SobrouTroca: Boolean;
begin
  SobrouTroca := ExisteArq(ArqCli + '.NOV') or ExisteArq(ArqCli + '.ANT');
end;

procedure ApagaTudo;
begin
  Apaga(ArqCli + '.DAT');
  Apaga(ArqCli + '.IDX');
  Apaga(ArqCli + '.NOV');
  Apaga(ArqCli + '.ANT');
  Apaga(ArqPro + '.DAT');
  Apaga(ArqPro + '.IDX');
  Apaga(ArqPes + '.DAT');
  Apaga(ArqPes + '.IDX');
  Apaga(ArqPes + '.IX1');
  Apaga(ArqPes + '.IX2');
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

{ Registros em dobro no arquivo (a primeira compactacao, no proprio arquivo,
  os deixava numa queda): 1, 3 e 4, e copias antigas do 3 e do 4 no fim }
procedure RegistrosEmDobro;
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

{ Compacta uma tabela de 40 com a luz caindo em cada uma das gravacoes, da
  primeira ate a que deixa terminar. Depois de cada queda, reabre, reindexa
  se pedir, e confere que nenhum registro valido sumiu }
{$IFDEF FPC}
procedure QuedaNaCompactacao;
begin
  Nota('pulado: a queda simulada so existe no DOS');
end;
{$ELSE}
function ExcluidoNoPadrao(Padrao, K: Integer): Boolean;
begin
  if Padrao = 1 then ExcluidoNoPadrao := K = 1
  else ExcluidoNoPadrao := K mod 3 = 0;
end;

procedure CompactaCaindo(Padrao: Integer; Descricao: string);
const
  Total = 40;
var
  F: file of TCliente;
  C: TCliente;
  K, N, Perdidos, Ruins: Integer;
  Compactou: Boolean;
  S, T: string[10];
begin
  N := 0;
  Ruins := 0;
  repeat
    ApagaTudo;
    Assign(F, ArqCli + '.DAT');
    Rewrite(F);
    for K := 1 to Total do
    begin
      Cliente(K, C);
      C.Excluido := ExcluidoNoPadrao(Padrao, K);
      Write(F, C);
    end;
    Close(F);
    Cli.Inicia;
    Confere(Descricao + ': abre', Cli.Abre);
    ComecaQueda(N);
    Compactou := Cli.Compacta;
    { a maquina morre: fecha com as gravacoes ainda recusadas, e so vale o
      que chegou ao DOS }
    if Cli.Fecha then;
    if TerminaQueda = 0 then;
    Cli.Inicia;
    Confere(Descricao + ': reabre', Cli.Abre);
    if Cli.PrecisaReindexar then Confere(Descricao + ': reindexa', Cli.Reindexa);
    Perdidos := 0;
    for K := 1 to Total do
      if not ExcluidoNoPadrao(Padrao, K) then
      begin
        Cliente(K, C);
        if NomeDe(K) <> C.Nome then Inc(Perdidos);
      end;
    if Perdidos > 0 then Inc(Ruins);
    Str(N, S);
    Confere(Descricao + ': sem sobra da troca, queda ' + S, not SobrouTroca);
    ConfereInt(Descricao + ': perdidos na queda ' + S, 0, Perdidos);
    Encerra;
    Inc(N);
  until Compactou or (N > 400);
  Confere(Descricao + ': uma hora completa', Compactou);
  Str(N - 1, S);
  Str(Ruins, T);
  Nota(Descricao + ': ' + S + ' gravacoes, ' + T + ' quedas com perda');
end;

procedure QuedaNaCompactacao;
begin
  CompactaCaindo(1, 'primeiro excluido');
  CompactaCaindo(2, 'um em cada tres');
end;
{$ENDIF}

{ Grava crus os clientes De a Ate }
procedure GravaClientes(Arq: string; De, Ate: Integer);
var
  F: file of TCliente;
  C: TCliente;
  K: Integer;
begin
  Assign(F, Arq);
  Rewrite(F);
  for K := De to Ate do
  begin
    Cliente(K, C);
    Write(F, C);
  end;
  Close(F);
end;

{ Abre a tabela, que deve arrumar a sobra da troca, e confere quantos ficaram
  e qual e o ultimo }
procedure ArrumaEConfere(Descricao: string; Ficam: Integer);
var
  S: string[6];
begin
  Cli.Inicia;
  Confere(Descricao + ': abre', Cli.Abre);
  Confere(Descricao + ': sem sobra', not SobrouTroca);
  if Cli.PrecisaReindexar then Confere(Descricao + ': reindexa', Cli.Reindexa);
  ConfereInt(Descricao + ': ficam', Ficam, Cli.Dados.NumPaginas);
  Str(Ficam, S);
  ConfereTxt(Descricao + ': o ultimo', 'Cliente ' + S, NomeDe(Ficam));
  ConfereTxt(Descricao + ': e nada alem', '', NomeDe(Ficam + 1));
  Encerra;
end;

{ Cada jeito que uma queda pode deixar os arquivos da troca. O original tem
  5 clientes, e a copia, 3 }
procedure TrocaInterrompida;
begin
  ApagaTudo;
  GravaClientes(ArqCli + '.DAT', 1, 5);
  GravaClientes(ArqCli + '.NOV', 1, 2);
  ArrumaEConfere('caiu na copia: volta o original', 5);

  GravaClientes(ArqCli + '.ANT', 1, 5);
  GravaClientes(ArqCli + '.NOV', 1, 3);
  ArrumaEConfere('caiu entre as trocas: volta o original', 5);

  GravaClientes(ArqCli + '.DAT', 1, 3);
  GravaClientes(ArqCli + '.ANT', 1, 5);
  ArrumaEConfere('caiu antes de apagar o antigo: fica a copia', 3);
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

procedure CriaPessoas;
begin
  ApagaTudo;
  Pes.Inicia(True, @Pes.Texto);
  Confere('abre', Pes.Abre);
  Confere('1', Pes.Insere(1, 'Jose da Silva', 'Uberaba'));
  Confere('2', Pes.Insere(2, 'Maria', 'Araxa'));
  Confere('3', Pes.Insere(3, 'jose da silva', 'Araxa'));
  Confere('4', Pes.Insere(4, 'Ana', 'Uberaba'));
  Confere('5', Pes.Insere(5, 'Josefina', 'Patos'));
end;

{ Os codigos por nome, com PrimeiroPor e VizinhoPor }
function Anda(Adiante: Boolean; Desde: string): string;
var
  P: TPessoa;
  K: TChNome;
  Pos: LongInt;
  S: string;
  Tem: Boolean;
begin
  S := '';
  ChaveTexto(Desde, K, SizeOf(K));
  Tem := Pes.PrimeiroPor(PorNome, K, Pos, P);
  if Tem and not Adiante then
    while Pes.VizinhoPor(PorNome, True, Pos, P) do;
  if not Adiante then Tem := Pes.LeRegistro(Pos, P);
  while Tem do
  begin
    S := S + Chr(48 + P.Codigo[2]);
    Tem := Pes.VizinhoPor(PorNome, Adiante, Pos, P);
  end;
  if Pes.Erro <> 0 then S := S + '!';
  Anda := S;
end;

procedure EmLote;
var
  i: Integer;
  Outra: TPessoas;
  A, B: string[2];
begin
  Pes.Inicia(True, nil);
  Confere('abre', Pes.Abre);
  Confere('fora do lote', Pes.Insere(1000, 'Zeca', 'Recife'));
  Confere('comeca', Pes.ComecaLote);
  for i := 1 to 200 do
  begin
    A := Chr(65 + i mod 26);
    B := Chr(65 + i mod 7);
    if not Pes.Insere(i * 37 mod 997, A, B) then Confere('insere', False);
  end;
  { para quem abrisse agora, depois de uma queda }
  Outra.Inicia(True, nil);
  Confere('abre de novo', Outra.Abre);
  Confere('a queda e percebida', Outra.PrecisaReindexar);
  Confere('fecha', Outra.Fecha);
  Confere('termina', Pes.TerminaLote);
  Confere('fecha', Pes.Fecha);

  Pes.Inicia(True, nil);
  Confere('abre', Pes.Abre);
  Confere('nada a refazer', not Pes.PrecisaReindexar);
  ConfereInt('todos', 201, Pes.Dados.NumPaginas);
  for i := 1 to 200 do
    if not Pes.Exclui(i * 37 mod 997) then Confere('acha', False);
  ConfereInt('sobrou um', 1, Length(Pes.Lista(PorNome, 'A')));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

procedure BuscaPorNome;
var
  C: TCursor;
  P: TPessoa;
begin
  CriaPessoas;
  ConfereTxt('por nome', '41352', Pes.Lista(PorNome, ''));
  ConfereTxt('a partir de JOS', '1352', Pes.Lista(PorNome, 'jos'));
  ConfereTxt('por cidade', '23514', Pes.Lista(PorCidade, ''));
  ConfereTxt('depois de todos', '', Pes.Lista(PorNome, 'Z'));
  Confere('inicio', Pes.InicioPor(PorNome, C));
  Confere('registro inteiro', Pes.ProximoPor(PorNome, C, P));
  ConfereTxt('nome', 'Ana', P.Nome);
  ConfereTxt('cidade', 'Uberaba', P.Cidade);
  { nos dois sentidos, sem cursor }
  ConfereTxt('ida', '41352', Anda(True, ''));
  ConfereTxt('volta', '25314', Anda(False, ''));
  Confere('codigo repetido', not Pes.Insere(2, 'Outra', 'Outra'));
  ConfereTxt('nao entrou nos indices', '41352', Pes.Lista(PorNome, ''));
  Confere('fecha', Pes.Fecha);
  Confere('reabre', Pes.Abre);
  ConfereTxt('continua', '23514', Pes.Lista(PorCidade, ''));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

{ Textos na pagina 850, escritos com os codigos: o fonte e so ASCII }
procedure FormaCanonica;
var
  C: TCollate;

  procedure Vira(De, Para: string);
  var
    K: array[1..20] of Char;
  begin
    ChaveTexto(De, K, 20);
    C.Aplica(K, 20);
    while Length(Para) < 20 do Para := Para + ' ';
    ConfereTxt('canonica', Para, K);
  end;

begin
  C.SemAcento850;
  Vira('a'#135#163'car', 'ACUCAR');
  Vira('P'#199'O', 'PAO');
  Vira('Cora'#135#198'o', 'CORACAO');
  Vira('Jo'#198'o', 'JOAO');
  Vira(#182'ngela', 'ANGELA');
  Vira(#133's tr'#136's', 'AS TRES');
  Vira(#226'NIBUS '#161'ndio', 'ONIBUS INDIO');
  Vira('ling'#129'i'#135'a', 'LINGUICA');
  Vira('A'#128#229'ES a'#135#228'es', 'ACOES ACOES');
  Vira('Mu'#164'oz '#181#144#214#224#233, 'MUNOZ AEIOU');
  Vira('av'#147' e av'#162, 'AVO E AVO');
  Vira(#183#182#210' '#131#136, 'AAE AE');
  Vira('N.8/B-2', 'N.8/B-2');
  C.Troca('.-/', ' ');
  Vira('n.8/b-2', 'N 8 B 2');
  C.ParaPagina(850);
  Vira('caf'#130, 'CAFE');
  C.ParaPagina(437);
  Vira('caf'#130, 'CAF'#130);
  C.Exato;
  Vira('aB'#135, 'aB'#135);
end;

procedure BuscaComAcento;
var
  C: TCursor;
  P: TPessoa;
begin
  ApagaTudo;
  Pes.Inicia(True, @Pes.Texto);
  Confere('abre', Pes.Abre);
  Confere('1', Pes.Insere(1, 'Jos'#130' Souza', 'Arax'#160));
  Confere('2', Pes.Insere(2, 'JOSE ALVES', 'ARAXA'));
  Confere('3', Pes.Insere(3, 'JOS'#144' BRAGA', 'Patroc'#161'nio'));
  Confere('4', Pes.Insere(4, #182'ngela', 'araxa'));
  Confere('5', Pes.Insere(5, 'Zeca', 'Patos'));
  ConfereTxt('misturados na ordem certa', '42315', Pes.Lista(PorNome, ''));
  ConfereTxt('procura sem acento', '2315', Pes.Lista(PorNome, 'jose'));
  ConfereTxt('procura com acento', '2315', Pes.Lista(PorNome, 'jos'#130));
  ConfereTxt('por cidade', '12453', Pes.Lista(PorCidade, ''));
  Confere('inicio', Pes.InicioPor(PorNome, C));
  Confere('primeiro', Pes.ProximoPor(PorNome, C, P));
  Confere('o registro guarda o acento', P.Nome = #182'ngela');
  Confere('muda so o acento', Pes.Altera(2, 2, 'Jos'#130' Alves', 'Araxa'));
  ConfereTxt('mesma ordem', '42315', Pes.Lista(PorNome, ''));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

{ Na mesma tabela, um indice com collate e outro com os caracteres exatos }
procedure CollatePorIndice;
begin
  ApagaTudo;
  Pes.Inicia(True, nil);
  Confere('abre', Pes.Abre);
  Confere('1', Pes.Insere(1, 'bia', 'ab-1'));
  Confere('2', Pes.Insere(2, 'Ana', 'AB-1'));
  Confere('3', Pes.Insere(3, 'Caio', 'AC-9'));
  ConfereTxt('nome: tanto faz', '213', Pes.Lista(PorNome, ''));
  ConfereTxt('codigo: maiusculas antes', '231', Pes.Lista(PorCidade, ''));
  ConfereTxt('codigo: procura exata', '1', Pes.Lista(PorCidade, 'ab-1'));
  Confere('fecha', Pes.Fecha);
  { trocar o collate exige reindexar }
  Pes.Inicia(True, @Pes.Texto);
  Confere('abre', Pes.Abre);
  ConfereTxt('percebe a troca', '23!', Pes.Lista(PorCidade, ''));
  Confere('reindexa', Pes.Reindexa);
  ConfereTxt('agora tanto faz', '123', Pes.Lista(PorCidade, 'ab'));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

procedure AlteraEExclui;
begin
  CriaPessoas;
  Confere('muda o nome', Pes.Altera(4, 4, 'Zilda', 'Uberaba'));
  ConfereTxt('por nome', '13524', Pes.Lista(PorNome, ''));
  ConfereTxt('cidade igual', '23514', Pes.Lista(PorCidade, ''));
  Confere('muda so o codigo', Pes.Altera(2, 9, 'Maria', 'Araxa'));
  ConfereTxt('por nome', '13594', Pes.Lista(PorNome, ''));
  Confere('exclui um dos dois Jose', Pes.Exclui(1));
  ConfereTxt('o outro fica', '3594', Pes.Lista(PorNome, ''));
  ConfereTxt('por cidade', '9354', Pes.Lista(PorCidade, ''));
  Confere('compacta', Pes.Compacta);
  ConfereInt('tirou 1', 1, Pes.Retirados);
  ConfereTxt('por nome', '3594', Pes.Lista(PorNome, ''));
  ConfereTxt('por cidade', '9354', Pes.Lista(PorCidade, ''));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

{ Tabela que ja existia e ganha a busca por cidade }
procedure SecundarioNovo;
var
  Memoria: LongInt;
begin
  ApagaTudo;
  Memoria := MemAvail;
  Pes.Inicia(False, nil);
  Confere('abre', Pes.Abre);
  Confere('1', Pes.Insere(1, 'Beto', 'Patos'));
  Confere('2', Pes.Insere(2, 'Ana', 'Uberaba'));
  Confere('3', Pes.Insere(3, 'Caio', 'Araxa'));
  Confere('fecha', Pes.Fecha);
  Pes.Inicia(True, @Pes.Texto);
  Confere('abre com mais um', Pes.Abre);
  Confere('pede para reindexar', Pes.PrecisaReindexar);
  Confere('reindexa', Pes.Reindexa);
  ConfereTxt('por nome', '213', Pes.Lista(PorNome, ''));
  ConfereTxt('por cidade', '312', Pes.Lista(PorCidade, ''));
  Confere('fecha', Pes.Fecha);
  ConfereInt('memoria devolvida', Memoria, MemAvail);
  ApagaTudo;
end;

{ Queda depois de gravar os dados e antes de mexer nos indices }
procedure SecundarioAtrasado;
var
  F: file of TPessoa;
  P: TPessoa;
begin
  CriaPessoas;
  Confere('fecha', Pes.Fecha);
  Assign(F, ArqPes + '.DAT');
  Reset(F);
  Seek(F, 1);
  Pessoa(2, 'Bia', 'Araxa', P);
  Write(F, P);
  Close(F);
  Confere('abre', Pes.Abre);
  ConfereTxt('para na que nao bate', '4135!', Pes.Lista(PorNome, ''));
  ConfereInt('erro', ErPrecisaReindexar, Pes.Erro);
  Confere('reindexa', Pes.Reindexa);
  ConfereTxt('certo de novo', '42135', Pes.Lista(PorNome, ''));
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
end;

procedure TemposSecundarios;
var
  i: Integer;
  T: LongInt;
  S: string[6];
  C: TCursor;
  P: TPessoa;

  procedure Diz(M: string; Qtd: Integer);
  var
    X: string[12];
  begin
    Str((Tiques - T) * 54.9254 / Qtd:0:2, X);
    Nota(M + ': ' + X + ' ms por registro');
  end;

begin
  ApagaTudo;
  Pes.Inicia(True, @Pes.Texto);
  Confere('abre', Pes.Abre);
  T := Tiques;
  for i := 1 to 500 do
  begin
    Str(LongInt(i) * 377 mod 503 + 1000, S);
    if not Pes.Insere(i, 'Nome ' + S, 'Cidade ' + S[4]) then
      Confere('insere', False);
  end;
  Diz('cadastrar com 2 secundarios', 500);
  T := Tiques;
  Confere('inicio', Pes.InicioPor(PorNome, C));
  i := 0;
  while Pes.ProximoPor(PorNome, C, P) do Inc(i);
  Diz('listar por nome', 500);
  ConfereInt('todos', 500, i);
  T := Tiques;
  Confere('reindexa', Pes.Reindexa);
  Diz('reindexar os 3 indices', 500);
  Confere('fecha', Pes.Fecha);
  ApagaTudo;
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
    Str((Tiques - T) * 54.9254 / Qtd:0:2, X);
    Nota(M + ': ' + X + ' ms por registro');
  end;

begin
  Cria;
  T := Tiques;
  for i := 1 to N do
    if not Poe(LongInt(i) * 377 mod 1009) then Confere('insere', False);
  Diz('cadastrar', N);
  T := Tiques;
  for i := 1 to 500 do
    if NomeDe(LongInt(i) * 377 mod 1009) = '' then Confere('acha', False);
  Diz('achar', 500);
  T := Tiques;
  Confere('reindexa', Cli.Reindexa);
  Diz('reindexar', N);
  for i := 1 to N do
    if Odd(i) then
      if not Tira(LongInt(i) * 377 mod 1009) then Confere('exclui', False);
  T := Tiques;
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
  Caso('registros em dobro', RegistrosEmDobro);
  Caso('queda de luz na compactacao', QuedaNaCompactacao);
  Caso('troca interrompida', TrocaInterrompida);
  Caso('duas tabelas', DuasTabelas);
  Caso('busca por nome e cidade', BuscaPorNome);
  Caso('forma canonica do texto', FormaCanonica);
  Caso('busca com e sem acento', BuscaComAcento);
  Caso('collate por indice', CollatePorIndice);
  Caso('altera e exclui com secundarios', AlteraEExclui);
  Caso('secundario novo em tabela antiga', SecundarioNovo);
  Caso('secundario atrasado por queda', SecundarioAtrasado);
  Caso('em lote', EmLote);
  Caso('tempos', Tempos);
  Caso('tempos com secundarios', TemposSecundarios);
  Fim;
end.
