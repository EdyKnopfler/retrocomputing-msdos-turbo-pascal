unit Relator;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Relatorios de um mes em arquivo texto, XXAAAAMM.TXT, onde XX e a sigla do
  relatorio. TRelatorio cuida do arquivo; a subclasse diz a sigla e o titulo, e
  escreve as linhas em F. }
{$R-,S-,I-}

interface

uses Maquina, Produtos, Vendas, Agrega, Ordena;

type
  TSigla = string[2];

  PRelatorio = ^TRelatorio;
  TRelatorio = object
    Erro: Integer;                  { do ultimo Gera; 0 = nenhum }
    Arquivo: TNomeArq;            { que o ultimo Gera criou }
    Linhas: LongInt;                { de dados; a subclasse conta }
    Vendas, Total: LongInt;         { do mes; idem }

    { interno }
    Pasta: TNomeArq;
    F: Text;
    Buf: array[1..2048] of Char;

    { APasta: onde criar os arquivos, com a barra no fim }
    constructor Inicia(APasta: string);

    { False com Erro = 0: o mes nao tem vendas, e nao ha arquivo }
    function Gera(Mes: TMes): Boolean;

    { cada subclasse define. Corpo devolve o codigo de erro da leitura }
    function Sigla: TSigla; virtual;
    function Titulo: string; virtual;
    function Corpo(Mes: TMes): Integer; virtual;
  end;

  { VD: le so os totais ja somados, pela B+Tree das datas }
  TVendasPorDia = object(TRelatorio)
    Dias: PDias;
    constructor Inicia(APasta: string; ADias: PDias);
    function Sigla: TSigla; virtual;
    function Titulo: string; virtual;
    function Corpo(Mes: TMes): Integer; virtual;
  end;

  TSoma = record
    Nome: string[50];               { o da ultima venda }
    Qtd: LongInt;
    Total: LongInt;                 { centavos }
  end;
  TGrupo = record
    Chave: TBarras;                 { ou o CPF }
    S: TSoma;
  end;

  { Le as vendas do mes, agrega por uma chave e ordena do maior total para o
    menor. Volume nao importa: o que nao cabe na memoria vai para o disco, em
    arquivos temporarios na mesma pasta }
  PFaturamento = ^TFaturamento;

  TPorGrupo = object(TAgregacao)
    Rel: PFaturamento;
    procedure Combina(var Total, Valor); virtual;
    procedure Entrega(var Chave, Total); virtual;
  end;

  TMaiores = object(TOrdenacao)
    Rel: PFaturamento;
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;

  TFaturamento = object(TRelatorio)
    Memoria: LongInt;               { que pode usar; 0 = toda a livre }

    { interno }
    Grupos: TPorGrupo;
    Ordem: TMaiores;

    constructor Inicia(APasta: string);
    function Corpo(Mes: TMes): Integer; virtual;
    function LeVendas(Mes: TMes): Integer;

    { cada subclasse define }
    procedure PegaGrupo(var I: TItemVenda; var G: TGrupo); virtual;
    function Cabecalho: string; virtual;
    function Linha(var G: TGrupo): string; virtual;
  end;

  { FP }
  TPorProduto = object(TFaturamento)
    function Sigla: TSigla; virtual;
    function Titulo: string; virtual;
    procedure PegaGrupo(var I: TItemVenda; var G: TGrupo); virtual;
    function Cabecalho: string; virtual;
    function Linha(var G: TGrupo): string; virtual;
  end;

  { FC }
  TPorCliente = object(TFaturamento)
    function Sigla: TSigla; virtual;
    function Titulo: string; virtual;
    procedure PegaGrupo(var I: TItemVenda; var G: TGrupo); virtual;
    function Cabecalho: string; virtual;
    function Linha(var G: TGrupo): string; virtual;
  end;

{ '202610' = '10/2026'; '20261031' = '31/10/2026' }
function DataEscrita(S: string): string;

implementation

uses Tabela, BPTree, Blocos;

function DataEscrita(S: string): string;
var
  R: string;
begin
  R := Copy(S, 5, 2) + '/' + Copy(S, 1, 4);
  if Length(S) = 8 then R := Copy(S, 7, 2) + '/' + R;
  DataEscrita := R;
end;

{ ---------------- qualquer relatorio ---------------- }

constructor TRelatorio.Inicia(APasta: string);
begin
  Pasta := APasta;
  Arquivo := '';
  Erro := 0;
end;

function TRelatorio.Sigla: TSigla;
begin
  RunError(ErMetodoAbstrato);
end;

function TRelatorio.Titulo: string;
begin
  RunError(ErMetodoAbstrato);
end;

function TRelatorio.Corpo(Mes: TMes): Integer;
begin
  RunError(ErMetodoAbstrato);
end;

function TRelatorio.Gera(Mes: TMes): Boolean;
var
  Gravou: Integer;
begin
  Gera := False;
  Linhas := 0;
  Vendas := 0;
  Total := 0;
  Arquivo := Pasta + Sigla + Mes + '.TXT';
  Assign(F, Arquivo);
  SetTextBuf(F, Buf);
  Rewrite(F);
  Erro := IOResult;
  if Erro <> 0 then Exit;
  WriteLn(F, Titulo, ' - ', DataEscrita(Mes));
  WriteLn(F);
  Erro := Corpo(Mes);
  Gravou := IOResult;
  Close(F);
  if Gravou = 0 then Gravou := IOResult else if IOResult <> 0 then;
  if Erro = 0 then Erro := Gravou;
  if (Erro <> 0) or (Linhas = 0) then
  begin
    Erase(F);                       { nao deixa um pela metade }
    if IOResult <> 0 then;
    Exit;
  end;
  Gera := True;
end;

{ ---------------- vendas por dia ---------------- }

constructor TVendasPorDia.Inicia(APasta: string; ADias: PDias);
begin
  TRelatorio.Inicia(APasta);
  Dias := ADias;
end;

function TVendasPorDia.Sigla: TSigla;
begin
  Sigla := 'VD';
end;

function TVendasPorDia.Titulo: string;
begin
  Titulo := 'Vendas por dia';
end;

{ Desce na arvore ate o comeco do mes e segue pelas folhas ate ele acabar }
function TVendasPorDia.Corpo(Mes: TMes): Integer;
var
  C: TCursor;
  D: TDia;
  K: string[8];
  Mais: Boolean;
begin
  WriteLn(F, 'Dia': 10, 'Vendas': 10, 'Total': 16);
  K := Mes + '00';
  Move(K[1], D.Data, SizeOf(D.Data));
  Mais := Dias^.APartirDe(C, D.Data);
  while Mais do
  begin
    Mais := Dias^.Proximo(C, D);
    if Mais then Mais := Copy(D.Data, 1, 6) = Mes;
    if Mais then
    begin
      WriteLn(F, DataEscrita(D.Data): 10, D.Vendas: 10, Centavos(D.Total): 16);
      Inc(Linhas);
      Inc(Vendas, D.Vendas);
      Inc(Total, D.Total);
    end;
  end;
  WriteLn(F);
  WriteLn(F, 'TOTAL': 10, Vendas: 10, Centavos(Total): 16);
  Corpo := Dias^.Erro;
end;

{ ---------------- faturamento ---------------- }

{ Serve para uma venda e para um parcial que veio do disco }
procedure TPorGrupo.Combina(var Total, Valor);
begin
  Inc(TSoma(Total).Qtd, TSoma(Valor).Qtd);
  Inc(TSoma(Total).Total, TSoma(Valor).Total);
  TSoma(Total).Nome := TSoma(Valor).Nome;
end;

{ A saida da agregacao e a entrada da ordenacao }
procedure TPorGrupo.Entrega(var Chave, Total);
var
  G: TGrupo;
begin
  Move(Chave, G.Chave, SizeOf(G.Chave));
  G.S := TSoma(Total);
  Rel^.Ordem.Poe(G);
end;

{ Empate: fica a ordem em que vieram, que e a da chave }
function TMaiores.Compara(var A, B): Integer;
begin
  if TGrupo(A).S.Total > TGrupo(B).S.Total then Compara := -1
  else Compara := Ord(TGrupo(A).S.Total < TGrupo(B).S.Total);
end;

procedure TMaiores.Entrega(var R);
begin
  Inc(Rel^.Linhas);
  WriteLn(Rel^.F, Rel^.Linhas: 5, '  ', Rel^.Linha(TGrupo(R)));
end;

constructor TFaturamento.Inicia(APasta: string);
begin
  TRelatorio.Inicia(APasta);
  Memoria := 0;
end;

procedure TFaturamento.PegaGrupo(var I: TItemVenda; var G: TGrupo);
begin
  RunError(ErMetodoAbstrato);
end;

function TFaturamento.Cabecalho: string;
begin
  RunError(ErMetodoAbstrato);
end;

function TFaturamento.Linha(var G: TGrupo): string;
begin
  RunError(ErMetodoAbstrato);
end;

{ Do comeco ao fim do arquivo do mes, 50 itens de cada vez }
function TFaturamento.LeVendas(Mes: TMes): Integer;
const
  Vez = 50;
type
  TItens = array[1..Vez] of TItemVenda;
var
  Arq: file;
  Itens: ^TItens;
  G: TGrupo;
  Lidos, i: Word;
  Codigo: Integer;
begin
  Assign(Arq, Pasta + 'V' + Mes + '.DAT');
  Reset(Arq, SizeOf(TItemVenda));
  Codigo := IOResult;
  if Codigo <> 0 then
  begin
    if Codigo = 2 then Codigo := 0;           { mes sem vendas }
    LeVendas := Codigo;
    Exit;
  end;
  New(Itens);
  repeat
    BlockRead(Arq, Itens^, Vez, Lidos);
    Codigo := IOResult;
    if Codigo = 0 then
      for i := 1 to Lidos do
      begin
        FillChar(G, SizeOf(G), 0);
        PegaGrupo(Itens^[i], G);
        G.S.Total := Itens^[i].Total;
        Grupos.Poe(G.Chave, G.S);
        Inc(Total, G.S.Total);
        if Itens^[i].Item = 1 then Inc(Vendas);
      end;
  until (Codigo <> 0) or (Lidos < Vez) or (Grupos.Erro <> 0);
  Dispose(Itens);
  Close(Arq);
  if IOResult <> 0 then;
  LeVendas := Codigo;
end;

function TFaturamento.Corpo(Mes: TMes): Integer;
var
  M: LongInt;
  Codigo: Integer;
begin
  WriteLn(F, Cabecalho);
  { as duas convivem na memoria: metade para cada uma }
  M := Memoria;
  if M = 0 then M := MemoriaLivre - 16000;    { fora os itens de LeVendas }
  Grupos.Inicia(SizeOf(TBarras), SizeOf(TSoma), M div 2, Pasta + Sigla + 'G');
  Grupos.Rel := @Self;
  Codigo := LeVendas(Mes);
  Ordem.Inicia(SizeOf(TGrupo), M div 2, Pasta + Sigla + 'O');
  Ordem.Rel := @Self;
  if not Grupos.Termina and (Codigo = 0) then Codigo := Grupos.Erro;
  if not Ordem.Termina and (Codigo = 0) then Codigo := Ordem.Erro;
  case Codigo of
    ErMemoria: Codigo := 203;       { os codigos do Turbo Pascal }
    ErTempIncompleto: Codigo := 101;
  end;
  WriteLn(F);
  WriteLn(F, 'TOTAL': 63, Centavos(Total): 14);
  Corpo := Codigo;
end;

{ N colunas, cortando ou completando com espacos }
function Coluna(S: string; N: Byte): string;
begin
  while Length(S) < N do S := S + ' ';
  Coluna := Copy(S, 1, N);
end;

function Direita(S: string; N: Byte): string;
begin
  while Length(S) < N do S := ' ' + S;
  Direita := S;
end;

function TPorProduto.Sigla: TSigla;
begin
  Sigla := 'FP';
end;

function TPorProduto.Titulo: string;
begin
  Titulo := 'Faturamento por produto';
end;

procedure TPorProduto.PegaGrupo(var I: TItemVenda; var G: TGrupo);
begin
  G.Chave := I.Barras;
  G.S.Nome := I.Descricao;
  G.S.Qtd := I.Qtd;
end;

function TPorProduto.Cabecalho: string;
begin
  Cabecalho := Coluna('', 7) + Coluna('Codigo', 16) + Coluna('Produto', 30)
    + Direita('Quantidade', 10) + Direita('Total', 14);
end;

function TPorProduto.Linha(var G: TGrupo): string;
begin
  Linha := Coluna(G.Chave, 16) + Coluna(G.S.Nome, 30)
    + Direita(Quantidade(G.S.Qtd), 10) + Direita(Centavos(G.S.Total), 14);
end;

function TPorCliente.Sigla: TSigla;
begin
  Sigla := 'FC';
end;

function TPorCliente.Titulo: string;
begin
  Titulo := 'Faturamento por cliente';
end;

{ Cada venda tem um so item 1: contar os itens 1 e contar as vendas }
procedure TPorCliente.PegaGrupo(var I: TItemVenda; var G: TGrupo);
begin
  Move(I.Cpf, G.Chave, SizeOf(I.Cpf));
  G.S.Nome := I.Cliente;
  G.S.Qtd := Ord(I.Item = 1);
end;

function TPorCliente.Cabecalho: string;
begin
  Cabecalho := Coluna('', 7) + Coluna('CPF', 16) + Coluna('Cliente', 30)
    + Direita('Vendas', 10) + Direita('Total', 14);
end;

function TPorCliente.Linha(var G: TGrupo): string;
var
  C, V: string[16];
begin
  C := Copy(G.Chave, 1, 3) + '.' + Copy(G.Chave, 4, 3) + '.'
    + Copy(G.Chave, 7, 3) + '-' + Copy(G.Chave, 10, 2);
  if C = '000.000.000-00' then C := '';       { consumidor }
  Str(G.S.Qtd, V);
  Linha := Coluna(C, 16) + Coluna(G.S.Nome, 30) + Direita(V, 10)
    + Direita(Centavos(G.S.Total), 14);
end;

end.
