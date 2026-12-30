program T_Cadast;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Testes dos cadastros de clientes e produtos, digitando na tela. Cria e apaga
  arquivos em C:\T_CAD. }
{$I-}

uses Maquina, Crt, Testes, Roteiro, Collate, Tabela, Digitos, Config, Clientes,
  Produtos;

const
  Pasta = Raiz + 'T_CAD' + Barra;

var
  Rot: TRoteiro;
  Col: TCollate;
  Tab: TClientes;
  TabP: TProdutos;
  Cli: TCadClientes;
  Pro: TCadProdutos;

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
  MkDir(Raiz + 'T_CAD');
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
end;

procedure Encerra;
begin
  Confere('fecha', Tab.Fecha);
  Confere('fecha', TabP.Fecha);
  ApagaTudo;
  RmDir(Raiz + 'T_CAD');
  if IOResult <> 0 then;
end;

{ Os roteiros terminam com Enter no codigo vazio, que sai da tela }
procedure DigitaCli(S: string);
begin
  Rot.Digita(S);
  Cli.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
end;

procedure DigitaPro(S: string);
begin
  Rot.Digita(S);
  Pro.Executa;
  Confere('saiu com o roteiro', Rot.Certo);
end;

function NomeDe(Cpf: TCpf): string;
var
  C: TCliente;
begin
  if Tab.Acha(Cpf, C) then NomeDe := C.Nome else NomeDe := '';
end;

{$F+}
procedure Verificadores;
begin
  Confere('cpf certo', CpfValido('12345678909'));
  Confere('cpf com digito 0', CpfValido('11144477735'));
  Confere('cpf errado', not CpfValido('12345678908'));
  Confere('primeiro digito errado', not CpfValido('12345678919'));
  Confere('todos iguais', not CpfValido('11111111111'));
  Confere('ean certo', EanValido('7891000100103'));
  Confere('ean errado', not EanValido('7891000100104'));
  Confere('ean-8 com zeros', EanValido('0000096385074'));
end;

procedure InsereCliente;
var
  C: TCliente;
begin
  Abre;
  DigitaCli('12345678909{N}iAna{N}3333-4444{N}Rua A, 10{N}Fundos{N}38400000{N}'
    + 'Uberlandia{N}mg{N}s{N}');
  Confere('gravou', Tab.Acha('12345678909', C));
  ConfereTxt('nome', 'Ana', C.Nome);
  ConfereTxt('telefone', '3333-4444', C.Telefone);
  ConfereTxt('endereco com virgula', 'Rua A, 10', C.Endereco);
  ConfereTxt('complemento', 'Fundos', C.Complemento);
  ConfereTxt('cep', '38400000', C.Cep);
  ConfereTxt('cidade', 'Uberlandia', C.Cidade);
  ConfereTxt('uf', 'MG', C.Uf);
  Encerra;
end;

procedure EditaERemove;
begin
  Abre;
  DigitaCli('12345678909{N}iAna{G}{N}');
  DigitaCli('12345678909{N}e Maria{G}{N}');
  ConfereTxt('editou', 'Ana Maria', NomeDe('12345678909'));
  DigitaCli('12345678909{N}eX{S}s{N}');
  ConfereTxt('desistiu', 'Ana Maria', NomeDe('12345678909'));
  DigitaCli('12345678909{N}v{N}');
  DigitaCli('12345678909{N}rn{N}');
  ConfereTxt('nao confirmou', 'Ana Maria', NomeDe('12345678909'));
  DigitaCli('12345678909{N}rs{N}');
  ConfereTxt('removeu', '', NomeDe('12345678909'));
  DigitaCli('12345678909{N}iBia{G}{N}');
  ConfereTxt('cadastra de novo, em branco', 'Bia', NomeDe('12345678909'));
  Encerra;
end;

procedure SemInserir;
begin
  Abre;
  DigitaCli('12345678909{N}v{N}');
  DigitaCli('12345678909{N}iAna{S}s{N}');
  ConfereInt('nada gravado', 0, Tab.Dados.NumPaginas);
  DigitaCli('{S}');
  Encerra;
end;

{ Varios em seguida, sem voltar ao menu }
procedure VariosSeguidos;
begin
  Abre;
  DigitaCli('12345678909{N}iAna{G}11144477735{N}iBeto{G}191{N}iCaio{G}{N}');
  ConfereTxt('1', 'Ana', NomeDe('12345678909'));
  ConfereTxt('2', 'Beto', NomeDe('11144477735'));
  ConfereTxt('3: zeros a esquerda', 'Caio', NomeDe('00000000191'));
  Encerra;
end;

procedure CpfErrado;
begin
  Abre;
  { recusa e deixa corrigir o ultimo digito }
  DigitaCli('12345678908{N}{A}9{N}iAna{G}{N}');
  ConfereTxt('corrigido', 'Ana', NomeDe('12345678909'));
  ConfereInt('so um', 1, Tab.Dados.NumPaginas);
  Encerra;
end;

procedure OQueAparece;
begin
  Abre;
  DigitaCli('12345678909{N}iAna{N}{N}{N}{N}38400000{G}{N}');
  { o roteiro acaba na pergunta; o Esc de emergencia volta e sai }
  Rot.Digita('12345678909{N}v{S}');
  Cli.Executa;
  ConfereTxt('titulo', 'Cadastro de clientes', NaTela(2, 2, 20));
  ConfereTxt('codigo limpo para o proximo', '   .   .   -  ', NaTela(16, 4, 14));
  ConfereTxt('campos limpos', '   ', NaTela(16, 6, 3));
  Encerra;
end;

procedure CadastraProduto;
var
  P: TProduto;
begin
  Abre;
  DigitaPro('7891000100103{N}iLeite{N}5,49{N}s{N}');
  Confere('gravou', TabP.Acha('7891000100103', P));
  ConfereTxt('descricao', 'Leite', P.Descricao);
  ConfereInt('centavos', 549, P.Preco);
  DigitaPro('7891000100103{N}e{B}{A}{A}5{G}{N}');
  Confere('acha', TabP.Acha('7891000100103', P));
  ConfereInt('preco novo', 550, P.Preco);
  { codigo da loja, sem verificador: avisa e aceita }
  DigitaPro('12{N}iPao{N}1{G}{N}');
  Confere('codigo da loja', TabP.Acha('0000000000012', P));
  { sem preco nao passa }
  DigitaPro('13{N}iBala{G}0,1{G}{N}');
  Confere('acha', TabP.Acha('0000000000013', P));
  ConfereInt('10 centavos', 10, P.Preco);
  Encerra;
end;

procedure LeConfig;
var
  F: Text;
  C: TConfig;
begin
  Assign(F, Raiz + 'T_CAD.CFG');
  Rewrite(F);
  WriteLn(F, '; comentario=1');
  WriteLn(F, 'Pagina = 850');
  WriteLn(F, 'Cache=2');
  WriteLn(F, 'Torto=abc');
  Close(F);
  C.Inicia(Raiz + 'T_CAD.CFG');
  ConfereInt('le', 850, C.Numero('PAGINA', 437, 0, 999));
  ConfereInt('minimo', 8, C.Numero('Cache', 32, 8, 100));
  ConfereInt('nao e numero', 32, C.Numero('Torto', 32, 8, 100));
  ConfereInt('falta', 5, C.Numero('Outro', 5, 0, 100));
  ConfereTxt('texto que falta', Raiz + 'X', C.Texto('Dados', Raiz + 'X'));
  Erase(F);
  ConfereInt('sem arquivo', 437, C.Numero('Pagina', 437, 0, 999));
end;

procedure Pastas;
var
  Antes, Depois: string;
begin
  ConfereTxt('poe barra', Raiz + 'A' + Barra, ComBarra(Raiz + 'A'));
  ConfereTxt('encurta', '...34567890', Encurta('/abc1234567890', 11));
  ConfereTxt('nem precisa', 'abc', Encurta('abc', 3));
  ConfereTxt('ja tinha', Raiz + 'A' + Barra, ComBarra(Raiz + 'A' + Barra));
  ConfereTxt('vazia', '', ComBarra(''));
  GetDir(0, Antes);
  Confere('raiz', PastaExiste(Raiz));
  Confere('nao existe', not PastaExiste(Raiz + 'NAOTEM'));
  MkDir(Raiz + 'T_CAD');
  Confere('existe', PastaExiste(Raiz + 'T_CAD'));
  Confere('com barra', PastaExiste(Raiz + 'T_CAD' + Barra));
  RmDir(Raiz + 'T_CAD');
  if IOResult <> 0 then;
  GetDir(0, Depois);
  ConfereTxt('volta para onde estava', Antes, Depois);
end;
{$F-}

begin
  Inicio('T_CADAST');
  Caso('digitos verificadores', Verificadores);
  Caso('insere cliente', InsereCliente);
  Caso('edita e remove', EditaERemove);
  Caso('desiste de inserir', SemInserir);
  Caso('varios em seguida', VariosSeguidos);
  Caso('CPF errado', CpfErrado);
  Caso('o que aparece na tela', OQueAparece);
  Caso('produtos', CadastraProduto);
  Caso('arquivo de configuracao', LeConfig);
  Caso('pastas', Pastas);
  ClrScr;                           { os detalhes ficam em T_CADAST.LOG }
  Fim;
end.
