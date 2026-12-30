unit Produtos;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Tabela, tela de cadastro e lista de produtos. }

interface

uses Teclado, Campos, Collate, Tabela, Cadastro, Lista, Busca;

const
  ProdutoPorDescricao = 1;          { indice secundario }
  TamDescricaoIndice = 30;

type
  TBarras = array[1..13] of Char;

  TProduto = record
    Excluido: Boolean;
    Barras: TBarras;
    Descricao: string[50];
    Preco: LongInt;                 { centavos }
  end;

  PProdutos = ^TProdutos;
  TProdutos = object(TTabela)
    { ACollate: para a busca por descricao }
    constructor Inicia(Pasta: string; Paginas: Word; ACollate: PCollate);
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    procedure PegaSecundaria(N: Integer; var R; var Chave); virtual;
    function Acha(Barras: TBarras; var P: TProduto): Boolean;
  end;

  TCadProdutos = object(TCadastro)
    R: TProduto;
    Descricao: TCampo;
    Preco: TCampoDinheiro;
    constructor Inicia(ATeclas: PTeclado; ATab: PProdutos);
    procedure ParaCampos; virtual;
    procedure DosCampos; virtual;
    function CodigoValido: Boolean; virtual;
  end;

  TListaProdutos = object(TListaTabela)
    R: TProduto;
    Preco: TCampoDinheiro;          { so para formatar }
    constructor Inicia(ATeclas: PTeclado; ATab: PProdutos);
    function TextoLinha: string; virtual;
  end;

implementation

uses Chaves, Digitos;

{ ---------------- tabela ---------------- }

constructor TProdutos.Inicia(Pasta: string; Paginas: Word;
                             ACollate: PCollate);
begin
  TTabela.Inicia(Pasta + 'PRODUTO', SizeOf(TProduto), SizeOf(TBarras),
    Paginas, Paginas);
  Secundario(TamDescricaoIndice, Paginas, ACollate);
end;

procedure TProdutos.PegaChave(var R; var Chave);
begin
  TBarras(Chave) := TProduto(R).Barras;
end;

function TProdutos.Excluido(var R): Boolean;
begin
  Excluido := TProduto(R).Excluido;
end;

procedure TProdutos.MarcaExcluido(var R; Sim: Boolean);
begin
  TProduto(R).Excluido := Sim;
end;

procedure TProdutos.PegaSecundaria(N: Integer; var R; var Chave);
begin
  ChaveTexto(TProduto(R).Descricao, Chave, TamDescricaoIndice);
end;

function TProdutos.Acha(Barras: TBarras; var P: TProduto): Boolean;
begin
  Acha := TTabela.Acha(Barras, P);
end;

{ ---------------- tela ---------------- }

{ Produto sem codigo de fabrica pode ter um codigo da loja, sem verificador }
constructor TCadProdutos.Inicia(ATeclas: PTeclado; ATab: PProdutos);
begin
  TCadastro.Prepara(ATeclas, ATab, @R, 'Cadastro de produtos',
    'Codigo de barras: ', '');
  AceitaInvalido := True;
  Descricao.Inicia('Descricao.......: ', 2, 6, 50, 51);
  Preco.Inicia('Preco R$........: ', 2, 8);
  Descricao.Obrigatorio := True;
  Preco.Obrigatorio := True;
  Form.Inclui(@Descricao);
  Form.Inclui(@Preco);
end;

procedure TCadProdutos.ParaCampos;
begin
  Descricao.Texto := R.Descricao;
  Preco.PoeCentavos(R.Preco);
end;

procedure TCadProdutos.DosCampos;
begin
  Move(Codigo.Texto[1], R.Barras, SizeOf(R.Barras));
  R.Descricao := Descricao.Texto;
  R.Preco := Preco.Centavos;
end;

function TCadProdutos.CodigoValido: Boolean;
begin
  CodigoValido := EanValido(Codigo.Texto);
end;

{ ---------------- lista ---------------- }

constructor TListaProdutos.Inicia(ATeclas: PTeclado; ATab: PProdutos);
begin
  TListaTabela.Prepara(ATeclas, ATab, ProdutoPorDescricao, @R);
  Preco.Inicia('', 1, 1);
end;

function TListaProdutos.TextoLinha: string;
begin
  Preco.PoeCentavos(R.Preco);
  TextoLinha := Esquerda(R.Descricao, 52) + Direita(Preco.Texto, 10);
end;

end.
