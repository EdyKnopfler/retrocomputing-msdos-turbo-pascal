unit TelaVend;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ A tela de venda. CPF (vazio = consumidor); depois, para cada item, codigo
  (ou F2, que busca pelo nome) e quantidade (vazio = 1); F10 fecha a venda e
  comeca a proxima. }
{$R-,S-}

interface

uses Teclado, Campos, Formular, Lista, Busca, Clientes, Produtos, Vendas;

type
  { Os itens da venda em andamento. O Id e a posicao }
  TListaItens = object(TLista)
    Venda: ^TVenda;
    function Primeiro(var AId: LongInt; var S: string): Boolean; virtual;
    function Vizinho(Adiante: Boolean; var AId: LongInt;
                     var S: string): Boolean; virtual;
    function Encerra(T: Word): Boolean; virtual;    { tambem Del }
    procedure NoFim;                { os ultimos, sem marcar nenhum }
    function Texto(N: Integer): string;
  end;

  TTelaVenda = object
    Venda: TVenda;

    { interno }
    TabCli: PClientes;
    TabPro: PProdutos;
    Reg: PVendas;
    BuscaPro: PBusca;
    Form: TFormulario;              { so para mensagens e campos avulsos }
    Cpf, Codigo: TCampoDigitos;
    Qtd: TCampoQuantidade;
    Itens: TListaItens;
    Aviso: string[78];

    constructor Inicia(ATeclas: PTeclado; ATabCli: PClientes;
                       ATabPro: PProdutos; AReg: PVendas; ABusca: PBusca);
    procedure Executa;

    { interno }
    procedure Redesenha;
    procedure MostraTotal;
    function PedeCliente: Boolean;
    procedure UmaVenda;
    procedure Lanca;
    procedure Corrige;
    function Encerrou: Boolean;
  end;

implementation

uses Crt, Tabela, Cadastro;

const
  LinhaItens = 9;
  LinhaTotal = 21;
  ColNome = 40;

{ ---------------- itens ---------------- }

function TListaItens.Texto(N: Integer): string;
begin
  with Venda^.Item[N]^ do
    Texto := Esquerda(Descricao, 34) + Direita(Quantidade(Qtd), 9) + ' x '
      + Direita(Centavos(Preco), 11) + ' = ' + Direita(Centavos(Total), 13);
end;

function TListaItens.Primeiro(var AId: LongInt; var S: string): Boolean;
begin
  Primeiro := False;
  if Venda^.Qtd = 0 then Exit;
  AId := 1;
  S := Texto(1);
  Primeiro := True;
end;

function TListaItens.Vizinho(Adiante: Boolean; var AId: LongInt;
                             var S: string): Boolean;
begin
  if Adiante then Inc(AId) else Dec(AId);
  Vizinho := False;
  if (AId < 1) or (AId > Venda^.Qtd) then Exit;
  S := Texto(AId);
  Vizinho := True;
end;

function TListaItens.Encerra(T: Word): Boolean;
begin
  Encerra := (T = TcDel) or (T = TcEsc);
end;

procedure TListaItens.NoFim;
var
  i, Antes: Integer;
begin
  Antes := Venda^.Qtd - Altura;
  if Antes < 0 then Antes := 0;
  Self.Qtd := Venda^.Qtd - Antes;
  for i := 1 to Self.Qtd do
  begin
    Id[i] := Antes + i;
    Linha[i] := Texto(Antes + i);
  end;
  Atual := 0;
  Mostra;
end;

{ ---------------- tela ---------------- }

constructor TTelaVenda.Inicia(ATeclas: PTeclado; ATabCli: PClientes;
  ATabPro: PProdutos; AReg: PVendas; ABusca: PBusca);
begin
  TabCli := ATabCli;
  TabPro := ATabPro;
  Reg := AReg;
  BuscaPro := ABusca;
  Aviso := '';
  Venda.Inicia;
  Form.Inicia(ATeclas, LinhaMensagem);
  Cpf.Inicia('CPF.......: ', 2, 4, 11, '999.999.999-99');
  Codigo.Inicia('Codigo....: ', 2, 6, 13, '');
  Qtd.Inicia('Quantidade: ', 2, 7);
  Itens.Inicia(ATeclas, 2, LinhaItens, 78, LinhaTotal - 1 - LinhaItens);
  Itens.Venda := @Venda;
end;

procedure NaColuna(Y: Byte; S: string);
begin
  GotoXY(ColNome, Y);
  Write(Copy(S, 1, 80 - ColNome));
  ClrEol;
end;

{ A venda, e o que o dia ja soma }
procedure TTelaVenda.MostraTotal;
var
  Data: TData;
  Hora: THora;
  D: TDia;
begin
  Reg^.Relogio^.Le(Data, Hora);
  GotoXY(2, LinhaTotal);
  if not Reg^.Dias^.Acha(Data, D) then
  begin
    D.Vendas := 0;
    D.Total := 0;
  end;
  if Reg^.Dias^.Erro = 0 then
    Write('Hoje: ', D.Vendas, ' venda(s), ', Centavos(D.Total));
  ClrEol;
  GotoXY(55, LinhaTotal);
  TextColor(White);
  Write('TOTAL ', Direita(Centavos(Venda.Total), 15));
  TextColor(LightGray);
end;

procedure TTelaVenda.Redesenha;
begin
  TelaNova('Venda');
  Cpf.Desenha(False);
  NaColuna(4, Venda.Cliente);
  Codigo.Desenha(False);
  Qtd.Desenha(False);
  Itens.NoFim;
  MostraTotal;
  Form.Mensagem(Aviso);
  Aviso := '';
end;

{ Numero com zeros a esquerda ate o tamanho do campo }
procedure Completa(var C: TCampoDigitos);
begin
  while Length(C.Texto) < C.Tam do C.Texto := '0' + C.Texto;
end;

{ False = Esc }
function TTelaVenda.PedeCliente: Boolean;
var
  C: TCliente;
  K: TCpf;
begin
  PedeCliente := False;
  repeat
    Ajuda('CPF do cliente, ou so Enter para consumidor.  Esc: volta ao menu');
    if not Form.Pede(@Cpf) then Exit;
    if Cpf.Texto = '' then
    begin
      PedeCliente := True;
      Exit;
    end;
    Completa(Cpf);
    Move(Cpf.Texto[1], K, SizeOf(K));
    if TabCli^.Acha(K, C) then
    begin
      Venda.Cpf := K;
      Venda.Cliente := C.Nome;
      NaColuna(4, C.Nome);
      PedeCliente := True;
      Exit;
    end;
    if TabCli^.Erro <> 0 then Form.Mensagem(TextoErro(TabCli^.Erro))
    else Form.Mensagem('Cliente nao cadastrado. Apague o CPF para vender sem ele');
  until False;
end;

{ Com o codigo no campo: acha o produto, pede a quantidade e poe na venda }
procedure TTelaVenda.Lanca;
var
  P: TProduto;
  K: TBarras;
begin
  Completa(Codigo);
  Codigo.Desenha(False);
  Move(Codigo.Texto[1], K, SizeOf(K));
  if not TabPro^.Acha(K, P) then
  begin
    if TabPro^.Erro <> 0 then Form.Mensagem(TextoErro(TabPro^.Erro))
    else Form.Mensagem('Produto nao cadastrado');
    Exit;                           { com o codigo no campo, para corrigir }
  end;
  NaColuna(6, P.Descricao);
  NaColuna(7, 'R$ ' + Centavos(P.Preco));
  Ajuda('Quantidade, ou so Enter para 1.  Esc: outro produto');
  Qtd.Texto := '';
  if Form.Pede(@Qtd) then
    if Qtd.Milesimos = 0 then Form.Mensagem('Quantidade zero: nao lancado')
    else if not Venda.Poe(P, Qtd.Milesimos) then
      Form.Mensagem('Nao cabe mais nesta venda: feche e comece outra');
  Codigo.Texto := '';
  Qtd.Texto := '';
  Qtd.Desenha(False);
  NaColuna(6, '');
  NaColuna(7, '');
  Itens.NoFim;
  MostraTotal;
end;

{ Anda pelos itens; Del tira }
procedure TTelaVenda.Corrige;
begin
  Ajuda('Cima/Baixo: escolhe o item  Del: tira da venda  Esc: volta');
  while Venda.Qtd > 0 do
  begin
    Itens.Atual := Itens.Qtd;
    if not Itens.Executa then
    begin
      Itens.NoFim;
      Exit;
    end;
    Venda.Tira(Itens.Id[Itens.Atual]);
    Itens.NoFim;
    MostraTotal;
  end;
end;

{ True = gravou }
function TTelaVenda.Encerrou: Boolean;
var
  N: LongInt;
  S: string[12];
begin
  Encerrou := False;
  if Venda.Qtd = 0 then
  begin
    Form.Mensagem('Nenhum item ainda');
    Exit;
  end;
  if not Form.Pergunta('Fecha a venda de R$ ' + Centavos(Venda.Total) + '?') then
    Exit;
  if not Reg^.Registra(Venda, N) then
  begin
    Form.Mensagem('NAO GRAVADA: ' + TextoErro(Reg^.Erro));
    Exit;
  end;
  Str(N, S);
  Aviso := 'Venda ' + S + ' gravada';
  if Reg^.Erro <> 0 then
    Aviso := Aviso + ', mas falta somar no dia (faca a Manutencao)';
  Encerrou := True;
end;

procedure TTelaVenda.UmaVenda;
var
  T: Word;
  K: string;
begin
  repeat
    Ajuda('Codigo  F2: busca pelo nome  F10: fecha  Cima: corrige itens  Esc: desiste');
    T := Form.PedeTecla(@Codigo);
    case T of
      TcEnter: if Codigo.Texto <> '' then Lanca;
      TcF2:
        begin
          BuscaPro^.Campo.Texto := '';
          if BuscaPro^.Escolhe(K) then Codigo.Texto := K else K := '';
          Redesenha;
          if K <> '' then Lanca;
        end;
      TcCima: Corrige;
      TcF10: if Encerrou then Exit;
      TcEsc:
        if Venda.Qtd = 0 then Exit
        else if Form.Pergunta('Desiste desta venda?') then Exit;
    end;
  until False;
end;

procedure TTelaVenda.Executa;
begin
  repeat
    Venda.Limpa;
    Cpf.Texto := '';
    Codigo.Texto := '';
    Qtd.Texto := '';
    Redesenha;
    if not PedeCliente then Exit;
    UmaVenda;
  until False;
end;

end.
