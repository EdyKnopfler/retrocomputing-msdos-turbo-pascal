unit Vendas;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Registro das vendas. Cada mes tem um arquivo, VAAAAMM.DAT, que so cresce: um
  registro por item, com tudo copiado (nomes, preco do momento). Ele e a
  verdade; o total de cada dia, em DIAS, e derivado dele.

  O registro do dia guarda ate que linha do arquivo do mes ja foi somada. Quem
  soma e sempre a mesma rotina, que parte dai: logo depois de uma venda ha uma
  a somar; depois de uma queda entre as duas gravacoes, a que faltou; e se
  DIAS.* forem apagados, todas. }
{$R-,S-,I-}

interface

uses Maquina, BPTree, Tabela, Clientes, Produtos;

const
  MaxItens = 200;                   { por venda }

type
  TData = array[1..8] of Char;      { AAAAMMDD }
  THora = array[1..4] of Char;      { HHMM }
  TMes = string[6];                 { AAAAMM }

  TItemVenda = record
    Numero: LongInt;                { da venda, a partir de 1 em cada mes }
    Item, DeItens: Word;            { item 1 de 3... }
    Data: TData;
    Hora: THora;
    Cpf: TCpf;                      { zeros = consumidor }
    Cliente: string[50];
    Barras: TBarras;
    Descricao: string[50];
    Preco: LongInt;                 { centavos }
    Qtd: LongInt;                   { milesimos }
    Total: LongInt;                 { centavos }
  end;

  { A venda em andamento, na memoria }
  PItemVenda = ^TItemVenda;
  TVenda = object
    Cpf: TCpf;
    Cliente: string[50];
    Qtd: Integer;
    Total: LongInt;
    Item: array[1..MaxItens] of PItemVenda;

    procedure Inicia;               { uma vez }
    procedure Limpa;                { comeca outra, para o consumidor }
    { False: venda cheia, falta memoria, ou total grande demais }
    function Poe(var P: TProduto; Milesimos: LongInt): Boolean;
    procedure Tira(N: Integer);
  end;

  { Data e hora por um objeto, para os testes poderem escolher }
  PRelogio = ^TRelogio;
  TRelogio = object
    constructor Inicia;
    procedure Le(var Data: TData; var Hora: THora); virtual;
  end;

  TDia = record
    Excluido: Boolean;
    Data: TData;
    Vendas: LongInt;
    Total: LongInt;                 { centavos }
    Ate: LongInt;                   { linhas do arquivo do mes ja somadas }
  end;

  PDias = ^TDias;
  TDias = object(TTabela)
    constructor Inicia(Pasta: string; Paginas: Word);
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    function Acha(Data: TData; var D: TDia): Boolean;
    { Soma dos dias; Ate = o maior }
    function DoMes(Mes: TMes; var D: TDia): Boolean;
  end;

  PLote = ^TLote;
  TLote = array[1..MaxItens] of TItemVenda;

  PVendas = ^TVendas;
  TVendas = object
    Erro: Integer;                  { da ultima operacao; 0 = nenhum }
    Dias: PDias;
    Relogio: PRelogio;

    { interno }
    Pasta: TNomeArq;
    Mes: TMes;                      { do arquivo aberto; '' = nenhum }
    F: file;
    Linhas: LongInt;
    Somadas: LongInt;               { -1 = falta perguntar a Dias }
    Ultimo: LongInt;                { numero da ultima venda }
    Lote: PLote;                    { nil = fora de lote }
    NoLote: Integer;                { itens la, ja contados em Linhas }
    Junto: TDia;                    { vendas do lote ainda fora de Dias }

    procedure Inicia(APasta: string; ADias: PDias; ARelogio: PRelogio);

    { Grava e soma no dia. False: a venda nao foi gravada. True com
      Erro <> 0: foi, mas a soma do dia ficou para depois }
    function Registra(var V: TVenda; var Numero: LongInt): Boolean;
    { Soma o que faltar, em todos os meses. Para quando o programa abre }
    function Confere: Boolean;
    function Fecha: Boolean;

    { Para carregar muitas vendas de uma vez: grava os itens em blocos e soma
      no dia quando a data muda. Queda no meio perde so as ultimas, e nunca
      deixa a soma errada }
    function ComecaLote: Boolean;
    function TerminaLote: Boolean;

    { interno }
    function AbreMes(AMes: TMes; Cria: Boolean): Boolean;
    function LeLinha(N: LongInt; var R: TItemVenda): Boolean;
    function SomaPendentes: Boolean;
    function SomaNoDia(var J: TDia): Boolean;
    function GravaItens(var Itens; N: Integer; Onde: LongInt): Boolean;
    function EsvaziaLote: Boolean;
    function SomaLote: Boolean;
  end;

{ Com zeros na frente ate N digitos, no maximo 20 }
function ComZeros(V: LongInt; N: Integer): string;
{ Preco em centavos vezes milesimos, arredondado; -1 = nao cabe }
function ValorItem(Preco, Milesimos: LongInt): LongInt;
{ 1234 = 12,34 }
function Centavos(V: LongInt): string;
{ 350 = 0,350; 2000 = 2 }
function Quantidade(V: LongInt): string;

implementation

uses Dos, Disco;

const
  Consumidor = 'Consumidor';
  ErIncompleto = 101;               { o mesmo codigo do Turbo Pascal }

function ValorItem(Preco, Milesimos: LongInt): LongInt;
var
  V: Real;
begin
  { o caso comum, quantidade inteira, sem Real }
  if (Milesimos > 0) and (Milesimos < 32000) and (Preco < 60000000) then
    if Milesimos mod 1000 = 0 then
    begin
      ValorItem := Preco * (Milesimos div 1000);
      Exit;
    end;
  V := Int((1.0 * Preco * Milesimos + 500) / 1000);
  if V > MaxLongInt then ValorItem := -1 else ValorItem := Trunc(V);
end;

function ComZeros(V: LongInt; N: Integer): string;
var
  S, R: string[20];
begin
  Str(V, S);
  if Length(S) >= N then
  begin
    ComZeros := S;
    Exit;
  end;
  R[0] := Chr(N);
  FillChar(R[1], N, '0');
  Move(S[1], R[N - Length(S) + 1], Length(S));
  ComZeros := R;
end;

function Centavos(V: LongInt): string;
var
  S: string;
begin
  S := ComZeros(V, 3);
  Insert(',', S, Length(S) - 1);
  Centavos := S;
end;

function Quantidade(V: LongInt): string;
var
  S: string;
begin
  Str(V div 1000, S);
  if V mod 1000 <> 0 then S := S + ',' + ComZeros(V mod 1000, 3);
  Quantidade := S;
end;

{ ---------------- venda em andamento ---------------- }

procedure TVenda.Inicia;
begin
  Qtd := 0;
  Limpa;
end;

procedure TVenda.Limpa;
begin
  while Qtd > 0 do Tira(Qtd);
  Total := 0;
  FillChar(Cpf, SizeOf(Cpf), '0');
  Cliente := Consumidor;
end;

function TVenda.Poe(var P: TProduto; Milesimos: LongInt): Boolean;
var
  V: LongInt;
begin
  Poe := False;
  V := ValorItem(P.Preco, Milesimos);
  if (Qtd = MaxItens) or (MaxAvail < SizeOf(TItemVenda)) or (V < 0)
    or (V > MaxLongInt - Total) then Exit;
  Inc(Qtd);
  New(Item[Qtd]);
  FillChar(Item[Qtd]^, SizeOf(TItemVenda), 0);
  Item[Qtd]^.Barras := P.Barras;
  Item[Qtd]^.Descricao := P.Descricao;
  Item[Qtd]^.Preco := P.Preco;
  Item[Qtd]^.Qtd := Milesimos;
  Item[Qtd]^.Total := V;
  Inc(Total, V);
  Poe := True;
end;

procedure TVenda.Tira(N: Integer);
var
  i: Integer;
begin
  Dec(Total, Item[N]^.Total);
  Dispose(Item[N]);
  for i := N to Qtd - 1 do Item[i] := Item[i + 1];
  Dec(Qtd);
end;

{ ---------------- relogio ---------------- }

constructor TRelogio.Inicia;
begin
end;

procedure TRelogio.Le(var Data: TData; var Hora: THora);
var
  A, M, D, S, H, Min, Seg, C: Word;
  T: string[8];
begin
  repeat                            { pode virar o dia entre as duas }
    GetDate(A, M, D, S);
    GetTime(H, Min, Seg, C);
    GetDate(A, M, C, S);
  until C = D;
  T := ComZeros(A, 4) + ComZeros(M, 2) + ComZeros(D, 2);
  Move(T[1], Data, SizeOf(Data));
  T := ComZeros(H, 2) + ComZeros(Min, 2);
  Move(T[1], Hora, SizeOf(Hora));
end;

{ ---------------- total de cada dia ---------------- }

constructor TDias.Inicia(Pasta: string; Paginas: Word);
begin
  TTabela.Inicia(Pasta + 'DIAS', SizeOf(TDia), SizeOf(TData), Paginas,
    Paginas);
end;

procedure TDias.PegaChave(var R; var Chave);
begin
  TData(Chave) := TDia(R).Data;
end;

function TDias.Excluido(var R): Boolean;
begin
  Excluido := TDia(R).Excluido;
end;

procedure TDias.MarcaExcluido(var R; Sim: Boolean);
begin
  TDia(R).Excluido := Sim;
end;

function TDias.Acha(Data: TData; var D: TDia): Boolean;
begin
  Acha := TTabela.Acha(Data, D);
end;

function TDias.DoMes(Mes: TMes; var D: TDia): Boolean;
var
  Cur: TCursor;
  K: string[8];
  Um: TDia;
  Mais: Boolean;
begin
  FillChar(D, SizeOf(D), 0);
  K := Mes + '00';
  Move(K[1], D.Data, SizeOf(D.Data));
  Mais := APartirDe(Cur, D.Data);
  while Mais do
  begin
    Mais := Proximo(Cur, Um);
    if Mais then Mais := Copy(Um.Data, 1, 6) = Mes;
    if Mais then
    begin
      Inc(D.Vendas, Um.Vendas);
      Inc(D.Total, Um.Total);
      if Um.Ate > D.Ate then D.Ate := Um.Ate;
    end;
  end;
  DoMes := Erro = 0;
end;

{ ---------------- arquivo do mes ---------------- }

procedure TVendas.Inicia(APasta: string; ADias: PDias; ARelogio: PRelogio);
begin
  Pasta := APasta;
  Dias := ADias;
  Relogio := ARelogio;
  Mes := '';
  Erro := 0;
  Lote := nil;
  NoLote := 0;
  Junto.Vendas := 0;
end;

function TVendas.Fecha: Boolean;
begin
  Erro := 0;
  if (Mes <> '') and (Lote <> nil) then
    if SomaLote then;
  if Mes <> '' then
  begin
    Close(F);
    if Erro = 0 then Erro := IOResult else if IOResult <> 0 then;
    Mes := '';
  end;
  Fecha := Erro = 0;
end;

function TVendas.LeLinha(N: LongInt; var R: TItemVenda): Boolean;
var
  Lidas: Word;
begin
  Seek(F, N);
  Erro := IOResult;
  if Erro = 0 then
  begin
    BlockRead(F, R, 1, Lidas);
    Erro := IOResult;
    if (Erro = 0) and (Lidas <> 1) then Erro := ErIncompleto;
  end;
  LeLinha := Erro = 0;
end;

{ Se a ultima venda esta pela metade, por uma queda, ela sai: os itens dela
  nunca foram somados }
function TVendas.AbreMes(AMes: TMes; Cria: Boolean): Boolean;
var
  R: TItemVenda;
begin
  AbreMes := True;
  Erro := 0;
  if AMes = Mes then Exit;
  AbreMes := False;
  if not Fecha then Exit;
  Assign(F, Pasta + 'V' + AMes + '.DAT');
  Reset(F, SizeOf(TItemVenda));
  Erro := IOResult;
  if (Erro = 2) and Cria then
  begin
    Rewrite(F, SizeOf(TItemVenda));
    Erro := IOResult;
  end;
  if Erro <> 0 then Exit;
  Mes := AMes;
  Somadas := -1;
  Ultimo := 0;
  Linhas := FileSize(F);            { sem um pedaco de registro no fim }
  if Linhas > 0 then
  begin
    if LeLinha(Linhas - 1, R) then
    begin
      Ultimo := R.Numero;
      if R.Item <> R.DeItens then
      begin
        Dec(Ultimo);
        Dec(Linhas, R.Item);
        Seek(F, Linhas);
        Truncate(F);
        Erro := IOResult;
      end;
    end;
    if Erro <> 0 then
    begin
      Close(F);
      if IOResult <> 0 then;
      Mes := '';
      Exit;
    end;
  end;
  AbreMes := True;
end;

{ Acrescenta J ao que o dia ja tem }
function TVendas.SomaNoDia(var J: TDia): Boolean;
var
  D: TDia;
  Ok: Boolean;
begin
  if Dias^.Acha(J.Data, D) then
  begin
    Inc(D.Vendas, J.Vendas);
    Inc(D.Total, J.Total);
    D.Ate := J.Ate;
    Ok := Dias^.Altera(J.Data, D);
  end
  else
  begin
    Ok := False;
    if Dias^.Erro = 0 then Ok := Dias^.Insere(J);
  end;
  Erro := Dias^.Erro;
  if Ok then Somadas := J.Ate
  else Somadas := -1;               { nao se sabe se gravou: pergunta }
  SomaNoDia := Ok;
end;

{ Conta em J mais uma venda, que termina antes da linha Ate }
procedure Conta(var J: TDia; Data: TData; Valor, Ate: LongInt);
begin
  if J.Vendas = 0 then FillChar(J, SizeOf(J), 0);
  J.Data := Data;
  Inc(J.Vendas);
  Inc(J.Total, Valor);
  J.Ate := Ate;
end;

{ Do que ja foi somado ate o fim do arquivo aberto, um dia por vez }
function TVendas.SomaPendentes: Boolean;
var
  R: TItemVenda;
  D, J: TDia;
  N, Valor: LongInt;
begin
  SomaPendentes := False;
  J.Vendas := 0;
  if Somadas < 0 then
  begin
    if not Dias^.DoMes(Mes, D) then
    begin
      Erro := Dias^.Erro;
      Exit;
    end;
    Somadas := D.Ate;
  end;
  N := Somadas;
  Valor := 0;
  while N < Linhas do
  begin
    if not LeLinha(N, R) then Exit;
    Inc(N);
    Inc(Valor, R.Total);
    if R.Item = R.DeItens then
    begin
      if (J.Vendas > 0) and (J.Data <> R.Data) then
      begin
        if not SomaNoDia(J) then Exit;
        J.Vendas := 0;
      end;
      Conta(J, R.Data, Valor, N);
      Valor := 0;
    end;
  end;
  if J.Vendas > 0 then
    if not SomaNoDia(J) then Exit;
  SomaPendentes := True;
end;

{ N itens a partir da linha Onde. Se nao conseguir, corta o que ficou }
function TVendas.GravaItens(var Itens; N: Integer; Onde: LongInt): Boolean;
var
  Gravadas: Word;
begin
  Seek(F, Onde);
  Erro := IOResult;
  if Erro = 0 then
  begin
    BlockWrite(F, Itens, N, Gravadas);
    Erro := IOResult;
    if (Erro = 0) and (Gravadas <> N) then Erro := ErIncompleto;
  end;
  GravaItens := Erro = 0;
end;

procedure Corta(var F: file; Onde: LongInt);
begin
  Seek(F, Onde);
  if IOResult = 0 then Truncate(F);
  if IOResult <> 0 then;
end;

{ ---------------- lote ---------------- }

function TVendas.ComecaLote: Boolean;
begin
  Erro := 0;
  if Lote = nil then
    if MaxAvail < SizeOf(TLote) then Erro := 203 else New(Lote);
  ComecaLote := Erro = 0;
end;

function TVendas.TerminaLote: Boolean;
begin
  Erro := 0;
  if Lote <> nil then
  begin
    if Mes <> '' then
      if SomaLote then;
    Dispose(Lote);
    Lote := nil;
  end;
  TerminaLote := Erro = 0;
end;

{ So os itens, sem esperar o disco. Num erro, as vendas que estavam so no lote
  se perdem, e o arquivo e fechado: a proxima operacao rele tudo dele }
function TVendas.EsvaziaLote: Boolean;
begin
  Erro := 0;
  if NoLote > 0 then
    if not GravaItens(Lote^, NoLote, Linhas - NoLote) then
    begin
      Corta(F, Linhas - NoLote);
      Close(F);
      if IOResult <> 0 then;
      Mes := '';
      Junto.Vendas := 0;
    end;
  NoLote := 0;
  EsvaziaLote := Erro = 0;
end;

{ Itens no disco, e so depois a soma }
function TVendas.SomaLote: Boolean;
begin
  SomaLote := False;
  if not EsvaziaLote then Exit;
  if Junto.Vendas > 0 then
  begin
    Erro := ForcaDisco(F);
    if Erro = 0 then
      if SomaNoDia(Junto) then;
    if Erro <> 0 then Somadas := -1;
    Junto.Vendas := 0;
  end;
  SomaLote := Erro = 0;
end;

function TVendas.Registra(var V: TVenda; var Numero: LongInt): Boolean;
var
  Data: TData;
  Hora: THora;
  i: Integer;
begin
  Registra := False;
  Relogio^.Le(Data, Hora);
  if not AbreMes(Copy(Data, 1, 6), True) then Exit;
  if Lote <> nil then
  begin
    if (Junto.Vendas > 0) and (Junto.Data <> Data) then
      if not SomaLote then Exit;
    if NoLote + V.Qtd > MaxItens then
      if not EsvaziaLote then Exit;
    if (Somadas < 0) and (NoLote = 0) and (Junto.Vendas = 0) then
      if not SomaPendentes then Exit;
  end;
  Numero := Ultimo + 1;
  i := 1;
  while (i <= V.Qtd) and (Erro = 0) do
  begin
    V.Item[i]^.Numero := Numero;
    V.Item[i]^.Item := i;
    V.Item[i]^.DeItens := V.Qtd;
    V.Item[i]^.Cliente := V.Cliente;
    V.Item[i]^.Data := Data;
    V.Item[i]^.Hora := Hora;
    V.Item[i]^.Cpf := V.Cpf;
    if Lote <> nil then Lote^[NoLote + i] := V.Item[i]^
    else if GravaItens(V.Item[i]^, 1, Linhas + i - 1) then;
    Inc(i);
  end;
  if (Erro = 0) and (Lote = nil) then Erro := ForcaDisco(F);
  if Erro <> 0 then
  begin
    Corta(F, Linhas);
    Exit;
  end;
  Inc(Linhas, V.Qtd);
  Ultimo := Numero;
  Registra := True;
  if Lote = nil then
  begin
    if SomaPendentes then;
  end
  else
  begin
    Inc(NoLote, V.Qtd);
    Conta(Junto, Data, V.Total, Linhas);
  end;
end;

function TVendas.Confere: Boolean;
var
  Busca: SearchRec;
  Nome: string[12];
begin
  Confere := False;
  Erro := 0;
  FindFirst(Pasta + 'V??????.DAT', Archive, Busca);
  while DosError = 0 do
  begin
    Nome := Busca.Name;
    if not AbreMes(Copy(Nome, 2, 6), False) then Exit;
    if not SomaPendentes then Exit;
    FindNext(Busca);
  end;
{$IFDEF FPC}
  FindClose(Busca);
{$ENDIF}
  Confere := True;
end;

end.
