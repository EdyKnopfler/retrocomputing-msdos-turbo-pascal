program T_Form;
{ Testes dos campos e do formulario. As teclas vem de um roteiro, e o que
  aparece e lido da memoria de video. }

uses Crt, Testes, Teclado, Campos, Formular;

type
  { Digita o roteiro. Entre chaves, tecla especial: E D C B = setas, H = Home,
    F = End, I = Ins, X = Del, A = Backspace, T = Tab, R = Shift-Tab,
    N = Enter, S = Esc, G = F10 }
  TRoteiro = object(TTeclado)
    Texto: string;
    Pos: Integer;
    Acabou: Boolean;                { faltou tecla: o formulario nao saiu }
    procedure Digita(S: string);
    function Le: Word; virtual;
  end;

  TForm = object(TFormulario)
    function Confere(var Msg: string): Integer; virtual;
  end;

var
  Rot: TRoteiro;
  F: TForm;
  Nome: TCampo;
  Cpf: TCampoDigitos;
  Preco: TCampoDinheiro;

procedure TRoteiro.Digita(S: string);
begin
  Texto := S;
  Pos := 0;
  Acabou := False;
end;

function TRoteiro.Le: Word;
begin
  if Pos >= Length(Texto) then
  begin
    { sai de qualquer jeito: Esc, S, Esc, S... }
    Acabou := True;
    Inc(Pos);
    if Odd(Pos - Length(Texto)) then Le := TcEsc else Le := Ord('S');
    Exit;
  end;
  Inc(Pos);
  if Texto[Pos] <> '{' then
  begin
    Le := Ord(Texto[Pos]);
    Exit;
  end;
  case Texto[Pos + 1] of
    'E': Le := TcEsq;
    'D': Le := TcDir;
    'C': Le := TcCima;
    'B': Le := TcBaixo;
    'H': Le := TcHome;
    'F': Le := TcEnd;
    'I': Le := TcIns;
    'X': Le := TcDel;
    'A': Le := TcBack;
    'T': Le := TcTab;
    'R': Le := TcShiftTab;
    'N': Le := TcEnter;
    'S': Le := TcEsc;
    'G': Le := TcF10;
  end;
  Inc(Pos, 2);
end;

function TForm.Confere(var Msg: string): Integer;
begin
  Confere := 0;
  if Nome.Texto = 'PROIBIDO' then
  begin
    Msg := 'nome proibido';
    Confere := 1;
  end;
end;

function NaTela(X, Y, N: Byte): string;
var
  S: string;
  i: Integer;
begin
  S := '';
  for i := 0 to N - 1 do
    S := S + Chr(Mem[$B800:((Y - 1) * 80 + X - 1 + i) * 2]);
  NaTela := S;
end;

procedure Monta;
begin
  ClrScr;
  Rot.Inicia;
  Nome.Inicia('Nome: ', 1, 3, 30, 10);
  Cpf.Inicia('CPF: ', 1, 4, 11, '999.999.999-99');
  Preco.Inicia('Preco: ', 1, 5);
  F.Inicia(@Rot, 25);
  F.Inclui(@Nome);
  F.Inclui(@Cpf);
  F.Inclui(@Preco);
end;

{ Roda o formulario com o roteiro }
function Roda(S: string): Boolean;
begin
  Rot.Digita(S);
  Roda := F.Executa;
  Confere('saiu com o roteiro', not Rot.Acabou);
end;

{$F+}
procedure Preenche;
begin
  Monta;
  Confere('confirma', Roda('Maria{B}12345678909{B}12,5{G}'));
  ConfereTxt('nome', 'Maria', Nome.Texto);
  ConfereTxt('cpf sem mascara', '12345678909', Cpf.Texto);
  ConfereInt('centavos', 1250, Preco.Centavos);
  ConfereTxt('tela: nome', 'Nome: Maria     ', NaTela(1, 3, 16));
  ConfereTxt('tela: cpf', 'CPF: 123.456.789-09', NaTela(1, 4, 19));
end;

procedure EditaComSetas;
begin
  Monta;
  Nome.Texto := 'Mria';
  Confere('insere no meio', Roda('{H}{D}a{G}'));
  ConfereTxt('nome', 'Maria', Nome.Texto);
  Confere('apaga dos dois lados', Roda('{E}{E}{A}{X}{G}'));
  ConfereTxt('nome', 'Maa', Nome.Texto);
  Confere('sobrepoe', Roda('{H}{I}Pi{I}x{G}'));
  ConfereTxt('nome', 'Pixa', Nome.Texto);
  Confere('nas pontas nao anda', Roda('{H}{E}{A}1{F}{D}{X}2{G}'));
  ConfereTxt('nome', '1Pixa2', Nome.Texto);
end;

procedure Navega;
begin
  Monta;
  Confere('para baixo e para cima', Roda('a{B}1{C}b{G}{A}{C}c{G}'));
  ConfereTxt('nome', 'abc', Nome.Texto);
  ConfereTxt('o CPF incompleto segurou, ate ser apagado', '', Cpf.Texto);
end;

procedure DaAVolta;
begin
  Monta;
  Confere('do primeiro para o ultimo', Roda('{C}7{B}x{T}{T}{R}{R}y{B}{B}{B}z{G}'));
  ConfereTxt('nome', 'xyz', Nome.Texto);
  ConfereInt('preco', 700, Preco.Centavos);
end;

procedure EnterAteOFim;
begin
  Monta;
  Confere('confirma sem F10', Roda('Ana{N}12345678909{N}5{N}S'));
  ConfereTxt('nome', 'Ana', Nome.Texto);
  ConfereInt('preco', 500, Preco.Centavos);
  Confere('Enter nao responde; N volta ao comeco',
    Roda('{N}{N}{N}{N}{N}n Maria{N}{N}{N}s'));
  ConfereTxt('nome', 'Ana Maria', Nome.Texto);
  { com problema, em vez de perguntar vai para o campo }
  Cpf.Texto := '123';
  Confere('campo invalido', Roda('{N}{N}{N}45678909{N}{N}S'));
  ConfereTxt('cpf', '12345678909', Cpf.Texto);
  Confere('Esc na pergunta tambem volta', not Roda('{N}{N}{N}{S}{S}'));
end;

procedure SoOQuePode;
begin
  Monta;
  Confere('filtra', Roda('{B}1a2.3 45678909999{B}1.234,5{G}'));
  ConfereTxt('so digitos, ate 11', '12345678909', Cpf.Texto);
  ConfereTxt('uma virgula, duas casas', '1,23', Preco.Texto);
  Preco.PoeCentavos(5);
  ConfereTxt('5 centavos', '0,05', Preco.Texto);
  ConfereInt('ida e volta', 5, Preco.Centavos);
  Preco.PoeCentavos(123456789);
  ConfereInt('maior', 123456789, Preco.Centavos);
  Preco.Texto := '';
  ConfereInt('vazio', 0, Preco.Centavos);
  Nome.Texto := '123456789012345678901234567890';
  Confere('cheio', Roda('x{G}'));
  ConfereInt('nao passa do tamanho', 30, Length(Nome.Texto));
end;

procedure TextoDesliza;
begin
  Monta;
  { sai pelo Esc sem mudar nada; a tela e lida pelo campo ativo }
  Nome.Texto := 'ABCDEFGHIJKLMNO';
  Nome.Entra;
  Nome.Desenha(True);
  ConfereTxt('mostra o fim', 'GHIJKLMNO ', NaTela(7, 3, 10));
  Nome.PoeCursor;
  ConfereInt('cursor depois do ultimo', 16, WhereX);
  Nome.Cursor := 0;
  Nome.Desenha(True);
  ConfereTxt('mostra o comeco', 'ABCDEFGHIJ', NaTela(7, 3, 10));
  Nome.Desenha(False);
  ConfereTxt('inativo: o comeco', 'ABCDEFGHIJ', NaTela(7, 3, 10));
  Cpf.Texto := '123';
  Cpf.Entra;
  Cpf.PoeCursor;
  ConfereInt('cursor pula o ponto', 10, WhereX);
end;

procedure Valida;
begin
  Monta;
  Nome.Obrigatorio := True;
  Preco.Obrigatorio := True;
  { F10 com o nome vazio leva a ele; com o CPF pela metade, ao CPF... }
  Confere('corrige e passa',
    Roda('{B}123{G}Ana{G}45678909{G}9{G}'));
  ConfereTxt('nome', 'Ana', Nome.Texto);
  ConfereTxt('cpf', '12345678909', Cpf.Texto);
  ConfereInt('preco', 900, Preco.Centavos);
  Confere('regra do formulario',
    Roda('{A}{A}{A}PROIBIDO{G}{A}{G}'));
  ConfereTxt('nome', 'PROIBID', Nome.Texto);
end;

procedure MostraMensagem;
begin
  Monta;
  Nome.Obrigatorio := True;
  Rot.Digita('{G}');
  Confere('nao passou', not F.Executa);
  Confere('valida', not F.Valido);
  ConfereTxt('mensagem', ' preencha este campo ', NaTela(1, 25, 21));
end;

procedure DesisteOuNao;
begin
  Monta;
  Confere('sem mudar, sai direto', not Roda('{S}'));
  Confere('mudou: nao, sim', not Roda('a{S}Nb{S}S'));
  ConfereTxt('continuou depois do nao', 'ab', Nome.Texto);
  Confere('mudou e desfez: sai direto', not Roda('c{A}{S}'));
end;
{$F-}

begin
  Inicio('T_FORM');
  Caso('preenche e confirma', Preenche);
  Caso('edita com as setas', EditaComSetas);
  Caso('cima e baixo', Navega);
  Caso('da a volta', DaAVolta);
  Caso('Enter ate o fim', EnterAteOFim);
  Caso('so aceita o que pode', SoOQuePode);
  Caso('texto maior que o campo', TextoDesliza);
  Caso('validacao', Valida);
  Caso('mensagem de erro', MostraMensagem);
  Caso('desistir', DesisteOuNao);
  ClrScr;                           { os detalhes ficam em T_FORM.LOG }
  Fim;
end.
