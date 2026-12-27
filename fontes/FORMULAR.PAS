unit Formular;
{ Conjunto de campos na tela. Cada tecla vai primeiro para o campo ativo; o
  que ele nao quiser navega:

    cima, baixo, Tab, Enter   troca de campo (do ultimo volta ao primeiro)
    F10                       confirma, se todos os campos estiverem validos
    Esc                       desiste; pergunta antes, se algo mudou

  Nada e gravado aqui: quem chamou le os campos se Executa der True.

    F.Inicia(@Teclas, 25);
    F.Inclui(@Nome);  F.Inclui(@Cpf);
    if F.Executa then ... Nome.Texto, Cpf.Texto ...

  Os campos continuam sendo de quem os criou. }
{$R-,S-}

interface

uses Teclado, Campos;

const
  MaxCampos = 20;
  ErMuitosCampos = 201;             { erro de execucao }

type
  TFormulario = object
    Atual: Integer;                 { campo ativo }

    { interno }
    Qtd: Integer;
    Campo: array[1..MaxCampos] of PCampo;
    Original: array[1..MaxCampos] of TTexto;
    Teclas: PTeclado;
    LinhaMsg: Byte;
    Sobrepoe: Boolean;

    { ALinhaMsg: linha da tela para mensagens }
    constructor Inicia(ATeclas: PTeclado; ALinhaMsg: Byte);
    procedure Inclui(C: PCampo);
    function Executa: Boolean;

    { Validacao que envolve mais de um campo, ou consulta. Chamada depois que
      cada campo passou; devolve o campo com problema, ou 0 }
    function Confere(var Msg: string): Integer; virtual;

    { interno }
    procedure Mensagem(S: string);
    procedure Vai(N: Integer);
    function Mudou: Boolean;
    function Valido: Boolean;
    function Desiste: Boolean;
  end;

implementation

uses Crt, Dos;

{ Cursor de bloco ao sobrepor, traco ao inserir }
procedure FormaCursor(Bloco: Boolean);
var
  R: Registers;
begin
  R.AH := 1;
  if Bloco then R.CX := $0007 else R.CX := $0607;
  Intr($10, R);
end;

constructor TFormulario.Inicia(ATeclas: PTeclado; ALinhaMsg: Byte);
begin
  Teclas := ATeclas;
  LinhaMsg := ALinhaMsg;
  Qtd := 0;
  Atual := 1;
  Sobrepoe := False;
end;

procedure TFormulario.Inclui(C: PCampo);
begin
  if Qtd = MaxCampos then RunError(ErMuitosCampos);
  Inc(Qtd);
  Campo[Qtd] := C;
end;

function TFormulario.Confere(var Msg: string): Integer;
begin
  Confere := 0;
end;

procedure TFormulario.Mensagem(S: string);
begin
  GotoXY(1, LinhaMsg);
  TextColor(Yellow);
  Write(' ', Copy(S, 1, 77));
  TextColor(LightGray);
  ClrEol;
end;

procedure TFormulario.Vai(N: Integer);
begin
  if N < 1 then N := Qtd;
  if N > Qtd then N := 1;
  Campo[Atual]^.Desenha(False);
  Atual := N;
  Campo[Atual]^.Entra;
end;

function TFormulario.Mudou: Boolean;
var
  i: Integer;
begin
  Mudou := True;
  for i := 1 to Qtd do
    if Campo[i]^.Texto <> Original[i] then Exit;
  Mudou := False;
end;

{ Vai para o primeiro campo com problema e diz qual e }
function TFormulario.Valido: Boolean;
var
  i: Integer;
  Msg: string;
begin
  Valido := False;
  for i := 1 to Qtd do
  begin
    Msg := Campo[i]^.Problema;
    if Msg <> '' then
    begin
      Vai(i);
      Mensagem(Msg);
      Exit;
    end;
  end;
  i := Confere(Msg);
  if i > 0 then
  begin
    Vai(i);
    Mensagem(Msg);
    Exit;
  end;
  Valido := True;
end;

function TFormulario.Desiste: Boolean;
var
  T: Word;
begin
  Desiste := True;
  if not Mudou then Exit;
  Mensagem('Desistir das alteracoes? (S/N)');
  repeat
    T := Teclas^.Le;
  until (T = Ord('S')) or (T = Ord('s')) or (T = Ord('N')) or (T = Ord('n'))
    or (T = TcEsc);
  Desiste := (T = Ord('S')) or (T = Ord('s'));
  Mensagem('');
end;

function TFormulario.Executa: Boolean;
var
  i: Integer;
  T: Word;
  Fim: Boolean;
begin
  for i := 1 to Qtd do
  begin
    Original[i] := Campo[i]^.Texto;
    Campo[i]^.Desenha(False);
  end;
  Atual := 1;
  Campo[1]^.Entra;
  Mensagem('');
  Fim := False;
  repeat
    Campo[Atual]^.Desenha(True);
    FormaCursor(Sobrepoe);
    Campo[Atual]^.PoeCursor;
    T := Teclas^.Le;
    Mensagem('');
    if not Campo[Atual]^.Trata(T, Sobrepoe) then
      case T of
        TcCima, TcShiftTab: Vai(Atual - 1);
        TcBaixo, TcTab, TcEnter: Vai(Atual + 1);
        TcF10:
          if Valido then
          begin
            Executa := True;
            Fim := True;
          end;
        TcEsc:
          if Desiste then
          begin
            Executa := False;
            Fim := True;
          end;
      end;
  until Fim;
  Campo[Atual]^.Desenha(False);
  FormaCursor(False);
end;

end.
