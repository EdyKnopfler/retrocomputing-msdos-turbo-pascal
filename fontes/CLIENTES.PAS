unit Clientes;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Tabela, tela de cadastro e lista de clientes. }

interface

uses Teclado, Campos, Collate, Tabela, Cadastro, Lista, Busca;

const
  ClientePorNome = 1;               { indice secundario }
  TamNomeIndice = 30;

type
  TCpf = array[1..11] of Char;

  TCliente = record
    Excluido: Boolean;
    Cpf: TCpf;
    Nome: string[50];
    Telefone: string[16];
    Endereco: string[60];
    Complemento: string[40];
    Cep: string[8];
    Cidade: string[30];
    Uf: string[2];
  end;

  PClientes = ^TClientes;
  TClientes = object(TTabela)
    { ACollate: para a busca por nome }
    constructor Inicia(Pasta: string; Paginas: Word; ACollate: PCollate);
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    procedure PegaSecundaria(N: Integer; var R; var Chave); virtual;
    function Acha(Cpf: TCpf; var C: TCliente): Boolean;
  end;

  TCadClientes = object(TCadastro)
    R: TCliente;
    Nome, Telefone, Endereco, Complemento, Cidade: TCampo;
    Cep: TCampoDigitos;
    Uf: TCampoMaiusculas;
    constructor Inicia(ATeclas: PTeclado; ATab: PClientes);
    procedure ParaCampos; virtual;
    procedure DosCampos; virtual;
    function CodigoValido: Boolean; virtual;
  end;

  TListaClientes = object(TListaTabela)
    R: TCliente;
    constructor Inicia(ATeclas: PTeclado; ATab: PClientes);
    function TextoLinha: string; virtual;
  end;

implementation

uses Chaves, Digitos;

{ ---------------- tabela ---------------- }

constructor TClientes.Inicia(Pasta: string; Paginas: Word;
                             ACollate: PCollate);
begin
  TTabela.Inicia(Pasta + 'CLIENTE', SizeOf(TCliente), SizeOf(TCpf), Paginas,
    Paginas);
  Secundario(TamNomeIndice, Paginas, ACollate);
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

procedure TClientes.PegaSecundaria(N: Integer; var R; var Chave);
begin
  ChaveTexto(TCliente(R).Nome, Chave, TamNomeIndice);
end;

function TClientes.Acha(Cpf: TCpf; var C: TCliente): Boolean;
begin
  Acha := TTabela.Acha(Cpf, C);
end;

{ ---------------- tela ---------------- }

constructor TCadClientes.Inicia(ATeclas: PTeclado; ATab: PClientes);
begin
  TCadastro.Prepara(ATeclas, ATab, @R, 'Cadastro de clientes',
    'CPF.........: ', '999.999.999-99');
  Nome.Inicia('Nome........: ', 2, 6, 50, 51);
  Telefone.Inicia('Telefone....: ', 2, 8, 16, 17);
  Endereco.Inicia('Endereco....: ', 2, 10, 60, 61);
  Complemento.Inicia('Complemento.: ', 2, 12, 40, 41);
  Cep.Inicia('CEP.........: ', 2, 14, 8, '99999-999');
  Cidade.Inicia('Cidade......: ', 2, 16, 30, 31);
  Uf.Inicia('UF: ', 50, 16, 2, 3);
  Nome.Obrigatorio := True;
  Form.Inclui(@Nome);
  Form.Inclui(@Telefone);
  Form.Inclui(@Endereco);
  Form.Inclui(@Complemento);
  Form.Inclui(@Cep);
  Form.Inclui(@Cidade);
  Form.Inclui(@Uf);
end;

procedure TCadClientes.ParaCampos;
begin
  Nome.Texto := R.Nome;
  Telefone.Texto := R.Telefone;
  Endereco.Texto := R.Endereco;
  Complemento.Texto := R.Complemento;
  Cep.Texto := R.Cep;
  Cidade.Texto := R.Cidade;
  Uf.Texto := R.Uf;
end;

procedure TCadClientes.DosCampos;
begin
  Move(Codigo.Texto[1], R.Cpf, SizeOf(R.Cpf));
  R.Nome := Nome.Texto;
  R.Telefone := Telefone.Texto;
  R.Endereco := Endereco.Texto;
  R.Complemento := Complemento.Texto;
  R.Cep := Cep.Texto;
  R.Cidade := Cidade.Texto;
  R.Uf := Uf.Texto;
end;

function TCadClientes.CodigoValido: Boolean;
begin
  CodigoValido := CpfValido(Codigo.Texto);
end;

{ ---------------- lista ---------------- }

constructor TListaClientes.Inicia(ATeclas: PTeclado; ATab: PClientes);
begin
  TListaTabela.Prepara(ATeclas, ATab, ClientePorNome, @R);
end;

{ O CPF separa os de mesmo nome }
function TListaClientes.TextoLinha: string;
begin
  TextoLinha := Esquerda(R.Nome, 52) + Copy(R.Cpf, 1, 3) + '.'
    + Copy(R.Cpf, 4, 3) + '.' + Copy(R.Cpf, 7, 3) + '-' + Copy(R.Cpf, 10, 2);
end;

end.
