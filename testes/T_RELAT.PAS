program T_Relat;
{ Testes dos relatorios em arquivo e da tela deles. Cria e apaga arquivos em
  C:\T_REL. }
{$I-}

uses Crt, Testes, Roteiro, Tabela, Vendas, Relator, TelaRel;

const
  Pasta = 'C:\T_REL\';

type
  TRelogioFixo = object(TRelogio)
    procedure Le(var D: TData; var H: THora); virtual;
  end;

var
  Rot: TRoteiro;
  Rel: TRelogioFixo;
  Dias: TDias;
  PorDia: TVendasPorDia;
  Tela: TTelaRelatorio;

procedure TRelogioFixo.Le(var D: TData; var H: THora);
begin
  D := '20261228';
  H := '1015';
end;

procedure Apaga(Nome: string);
var
  F: file;
begin
  Assign(F, Pasta + Nome);
  Erase(F);
  if IOResult <> 0 then;
end;

procedure ApagaTudo;
begin
  Apaga('DIAS.DAT');
  Apaga('DIAS.IDX');
  Apaga('VD202610.TXT');
  Apaga('VD202611.TXT');
  Apaga('VD202612.TXT');
end;

procedure Dia(Data: TData; Vendas, Total: LongInt);
var
  D: TDia;
begin
  FillChar(D, SizeOf(D), 0);
  D.Data := Data;
  D.Vendas := Vendas;
  D.Total := Total;
  Confere('insere', Dias.Insere(D));
end;

{ Fora de ordem, e com os meses vizinhos }
procedure Abre;
begin
  MkDir('C:\T_REL');
  if IOResult <> 0 then;
  ApagaTudo;
  Dias.Inicia(Pasta, 8);
  Confere('abre', Dias.Abre);
  Dia('20261130', 7, 77777);
  Dia('20261031', 1, 5);
  Dia('20261002', 286, 14650012);
  Dia('20260930', 9, 99999);
  Dia('20261015', 12, 123456);
  PorDia.Inicia(Pasta, @Dias);
  Rot.Inicia;
  Rel.Inicia;
  Tela.Inicia(@Rot, @PorDia, @Rel);
end;

procedure Encerra;
begin
  Confere('fecha', Dias.Fecha);
  ApagaTudo;
  RmDir('C:\T_REL');
  if IOResult <> 0 then;
end;

{$F+}
procedure Conteudo;
const
  Certo: array[1..8] of string[36] = (
    'Vendas por dia - 10/2026',
    '',
    '       Dia    Vendas           Total',
    '02/10/2026       286       146500,12',
    '15/10/2026        12         1234,56',
    '31/10/2026         1            0,05',
    '',
    '     TOTAL       299       147734,73');
var
  F: Text;
  S: string;
  i: Integer;
begin
  Abre;
  Confere('gera', PorDia.Gera('202610'));
  ConfereTxt('nome', Pasta + 'VD202610.TXT', PorDia.Arquivo);
  ConfereInt('dias', 3, PorDia.Linhas);
  Confere('gera por cima', PorDia.Gera('202610'));
  Assign(F, PorDia.Arquivo);
  Reset(F);
  for i := 1 to 8 do
  begin
    ReadLn(F, S);
    ConfereTxt('linha', Certo[i], S);
  end;
  Confere('acabou', Eof(F));
  Close(F);
  ConfereInt('leu', 0, IOResult);
  Encerra;
end;

procedure SemVendas;
var
  F: file;
begin
  Abre;
  Confere('nao gera', not PorDia.Gera('202612'));
  ConfereInt('nem e erro', 0, PorDia.Erro);
  Assign(F, Pasta + 'VD202612.TXT');
  Reset(F);
  ConfereInt('nao deixa arquivo', 2, IOResult);
  PorDia.Inicia('C:\NAOTEM\', @Dias);
  Confere('pasta que nao existe', not PorDia.Gera('202610'));
  ConfereInt('motivo', 3, PorDia.Erro);
  Encerra;
end;

{ Vazio = mes atual }
procedure NaTelaDele;
begin
  Abre;
  Dia('20261228', 1, 100);
  Rot.Digita('{N}{S}');
  Tela.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
  ConfereTxt('mes atual', '12/2026: 1 venda(s), 1,00', NaTela(2, 6, 25));
  Rot.Digita('132026{N}{S}');
  Tela.Executa;
  ConfereTxt('mes 13: nada gerado', '       ', NaTela(2, 6, 7));
  Rot.Digita('102026{N}{S}');
  Tela.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
  ConfereTxt('total', '10/2026: 299 venda(s), 147734,73', NaTela(2, 6, 32));
  ConfereTxt('arquivo', 'Arquivo: C:\T_REL\VD202610.TXT', NaTela(2, 7, 30));
  ClrScr;
  Encerra;
end;
{$F-}

begin
  Inicio('T_RELAT');
  Caso('conteudo', Conteudo);
  Caso('mes sem vendas e erro', SemVendas);
  Caso('na tela', NaTelaDele);
  Fim;
end.
