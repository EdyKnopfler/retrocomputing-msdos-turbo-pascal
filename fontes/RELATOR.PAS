unit Relator;
{ Relatorios de um mes em arquivo texto, XXAAAAMM.TXT, onde XX e a sigla do
  relatorio. TRelatorio cuida do arquivo; a subclasse diz a sigla e o titulo, e
  escreve as linhas em F. }
{$R-,S-,I-}

interface

uses Vendas;

type
  TSigla = string[2];

  PRelatorio = ^TRelatorio;
  TRelatorio = object
    Erro: Integer;                  { do ultimo Gera; 0 = nenhum }
    Arquivo: string[79];            { que o ultimo Gera criou }
    Linhas: LongInt;                { de dados; a subclasse conta }
    Vendas, Total: LongInt;         { do mes; idem }

    { interno }
    Pasta: string[66];
    F: Text;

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

{ '202610' = '10/2026'; '20261031' = '31/10/2026' }
function DataEscrita(S: string): string;

implementation

uses Tabela, BPTree;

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

end.
