unit Formular;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Conjunto de campos na tela. Cada tecla vai primeiro para o campo ativo; o
  que ele nao quiser navega:

    cima, baixo, Tab   troca de campo (do ultimo volta ao primeiro)
    Enter              proximo campo; no ultimo, pergunta se confirma
    F10                confirma direto, de qualquer campo
    Esc                desiste; pergunta antes, se algo mudou

  So confirma se todos os campos estiverem validos; senao, vai para o que tem
  problema. Nada e gravado aqui: quem chamou le os campos se Executa der True.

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
    procedure Mostra;               { desenha, sem editar }
    procedure Limpa;                { esvazia os campos }
    function Executa: Boolean;
    { Edita um campo sozinho. True = Enter; False = Esc }
    function Pede(C: PCampo): Boolean;
    { O mesmo, saindo com qualquer tecla especial que nao seja do campo }
    function PedeTecla(C: PCampo): Word;

    { Validacao que envolve mais de um campo, ou consulta. Chamada depois que
      cada campo passou; devolve o campo com problema, ou 0 }
    function Confere(var Msg: string): Integer; virtual;

    { Na linha de mensagens }
    procedure Mensagem(S: string);
    function Pergunta(S: string): Boolean;    { S ou N; Esc = N }
    { Espera uma das letras (maiusculas), ou Esc, que devolve #27 }
    function Opcao(S, Letras: string): Char;

    { interno }
    procedure Vai(N: Integer);
    function Mudou: Boolean;
    function Valido: Boolean;
    function Desiste: Boolean;
  end;

implementation

{$IFDEF FPC}
uses Crt;                           { tem a sua FormaCursor }
{$ELSE}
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
{$ENDIF}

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

{ Enter nao responde: quem vem segurando Enter nao confirma sem querer }
function TFormulario.Pergunta(S: string): Boolean;
begin
  Pergunta := Opcao(S + ' (S/N)', 'SN') = 'S';
end;

function TFormulario.Opcao(S, Letras: string): Char;
var
  T: Word;
  C: Char;
begin
  Mensagem(S);
  GotoXY(Length(S) + 3, LinhaMsg);
  repeat
    T := Teclas^.Le;
    if T < 256 then C := UpCase(Chr(T)) else C := #0;
  until (C = #27) or (Pos(C, Letras) > 0);
  Opcao := C;
  Mensagem('');
end;

function TFormulario.Pede(C: PCampo): Boolean;
var
  T: Word;
begin
  repeat
    T := PedeTecla(C);
  until (T = TcEnter) or (T = TcEsc);
  Pede := T = TcEnter;
end;

function TFormulario.PedeTecla(C: PCampo): Word;
var
  T: Word;
  Troca: Boolean;
begin
  Troca := False;
  C^.Entra;
  repeat
    C^.Desenha(True);
    C^.PoeCursor;
    T := Teclas^.Le;
    Mensagem('');
  until not C^.Trata(T, Troca);
  C^.Desenha(False);
  PedeTecla := T;
end;

procedure TFormulario.Mostra;
var
  i: Integer;
begin
  for i := 1 to Qtd do Campo[i]^.Desenha(False);
end;

procedure TFormulario.Limpa;
var
  i: Integer;
begin
  for i := 1 to Qtd do Campo[i]^.Texto := '';
end;

function TFormulario.Desiste: Boolean;
begin
  Desiste := True;
  if Mudou then Desiste := Pergunta('Desistir das alteracoes?');
end;

function TFormulario.Executa: Boolean;
var
  i: Integer;
  T: Word;
  Fim, Confirmou: Boolean;
begin
  for i := 1 to Qtd do Original[i] := Campo[i]^.Texto;
  Mostra;
  Atual := 1;
  Campo[1]^.Entra;
  Mensagem('');
  Fim := False;
  Confirmou := True;
  repeat
    Campo[Atual]^.Desenha(True);
    FormaCursor(Sobrepoe);
    Campo[Atual]^.PoeCursor;
    T := Teclas^.Le;
    Mensagem('');
    if not Campo[Atual]^.Trata(T, Sobrepoe) then
      case T of
        TcCima, TcShiftTab: Vai(Atual - 1);
        TcBaixo, TcTab: Vai(Atual + 1);
        TcEnter:
          if Atual < Qtd then Vai(Atual + 1)
          else if Valido then
          begin
            Campo[Atual]^.Desenha(False);
            Fim := Pergunta('Confirma os dados?');
            if not Fim then Vai(1);           { para rever desde o comeco }
          end;
        TcF10: Fim := Valido;
        TcEsc:
          if Desiste then
          begin
            Confirmou := False;
            Fim := True;
          end;
      end;
  until Fim;
  Campo[Atual]^.Desenha(False);
  FormaCursor(False);
  Executa := Confirmou;
end;

end.
