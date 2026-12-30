unit Cadastro;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Tela de cadastro acessada pela chave. Classe abstrata: o fluxo esta aqui, e
  cada cadastro diz quais sao os campos.

    codigo vazio ou Esc .. sai
    achou ................ mostra; [E]ditar, [R]emover, [V]oltar
    nao achou ............ [I]nserir, [V]oltar

  Ao terminar, volta para o codigo. A chave e um numero, completado com zeros
  a esquerda.

  A subclasse: no construtor, chama Prepara, cria os campos e os inclui em
  Form; tem o registro num campo seu (R) e define os virtuais. }
{$R-,S-}

interface

uses Teclado, Campos, Formular, Tabela;

const
  LinhaCodigo = 4;                  { os campos da subclasse vem abaixo }
  LinhaAjuda = 23;
  LinhaMensagem = 25;

type
  PCadastro = ^TCadastro;
  TCadastro = object
    Codigo: TCampoDigitos;
    Form: TFormulario;
    AceitaInvalido: Boolean;        { deixa inserir com verificador errado }

    { interno }
    Tab: PTabela;
    Teclas: PTeclado;
    Reg: Pointer;
    Titulo: string[60];
    Aviso: string[78];              { resultado da ultima operacao }

    { ARegistro: o registro da subclasse }
    constructor Prepara(ATeclas: PTeclado; ATab: PTabela; ARegistro: Pointer;
                        ATitulo, ARotulo, AMascara: string);

    { cada subclasse define }
    procedure ParaCampos; virtual;  { do registro para os campos }
    procedure DosCampos; virtual;   { do codigo e dos campos para o registro }
    function CodigoValido: Boolean; virtual;

    procedure Executa;
    { So esse registro, e volta. O resultado fica em Aviso }
    procedure AbreChave(AChave: string);

    { interno }
    function PedeCodigo: Boolean;
    procedure Achou(var Chave);
    procedure NaoAchou;
    procedure Resultado(Ok: Boolean; S: string);
  end;

{ Mensagem para um codigo de erro da tabela }
function TextoErro(Erro: Integer): string;

{ Limpa a tela e poe o titulo; e a linha de ajuda }
procedure TelaNova(ATitulo: string);
procedure Ajuda(S: string);

implementation

uses Crt, Cache, BPTree;

function TextoErro(Erro: Integer): string;
var
  S: string[10];
begin
  Str(Erro, S);
  case Erro of
    ErPrecisaReindexar:
      TextoErro := 'Este cadastro precisa ser reindexado: use a Manutencao do menu';
    ErIncompleto, 101: TextoErro := 'Disco cheio';
    ErChaveRepetida: TextoErro := 'Ja existe um registro com este codigo';
  else
    TextoErro := 'Erro ' + S + ' ao acessar o cadastro';
  end;
end;

constructor TCadastro.Prepara(ATeclas: PTeclado; ATab: PTabela;
  ARegistro: Pointer; ATitulo, ARotulo, AMascara: string);
begin
  Teclas := ATeclas;
  Tab := ATab;
  Reg := ARegistro;
  Titulo := ATitulo;
  Aviso := '';
  AceitaInvalido := False;
  Codigo.Inicia(ARotulo, 2, LinhaCodigo, Tab^.TamChave, AMascara);
  Form.Inicia(ATeclas, LinhaMensagem);
end;

procedure TCadastro.ParaCampos;
begin
  RunError(ErMetodoAbstrato);
end;

procedure TCadastro.DosCampos;
begin
  RunError(ErMetodoAbstrato);
end;

function TCadastro.CodigoValido: Boolean;
begin
  CodigoValido := True;
end;

procedure TelaNova(ATitulo: string);
begin
  TextColor(LightGray);
  TextBackground(Black);
  ClrScr;
  GotoXY(2, 2);
  TextColor(White);
  Write(ATitulo);
  TextColor(LightGray);
end;

procedure Ajuda(S: string);
begin
  GotoXY(2, LinhaAjuda);
  TextColor(LightGray);
  Write(S);
  ClrEol;
end;

{ False = quer sair }
function TCadastro.PedeCodigo: Boolean;
begin
  Ajuda('Digite o codigo e tecle Enter.  Vazio ou Esc: volta ao menu');
  Form.Mensagem(Aviso);
  Aviso := '';
  PedeCodigo := Form.Pede(@Codigo) and (Codigo.Texto <> '');
  if Codigo.Texto <> '' then
    while Length(Codigo.Texto) < Codigo.Tam do
      Codigo.Texto := '0' + Codigo.Texto;
  Codigo.Desenha(False);
end;

procedure TCadastro.Resultado(Ok: Boolean; S: string);
begin
  if Ok then Aviso := S else Aviso := TextoErro(Tab^.Erro);
end;

const
  AjudaForm =
    'Cima/Baixo campo  Esq/Dir texto  Ins sobrepoe  F10 confirma  Esc desiste';

procedure TCadastro.Achou(var Chave);
begin
  ParaCampos;
  Form.Mostra;
  Ajuda('');
  case Form.Opcao('[E]ditar  [R]emover  [V]oltar', 'ERV') of
    'E':
      begin
        Ajuda(AjudaForm);
        if Form.Executa then
        begin
          DosCampos;
          Resultado(Tab^.Altera(Chave, Reg^), 'Alterado');
        end;
      end;
    'R':
      if Form.Pergunta('Confirma a remocao?') then
        Resultado(Tab^.Exclui(Chave), 'Removido');
  end;
  Codigo.Texto := '';
end;

procedure TCadastro.NaoAchou;
var
  S: string[78];
begin
  S := 'Nao encontrado.';
  if not CodigoValido then
  begin
    if not AceitaInvalido then
    begin
      Aviso := 'Digito verificador nao confere: corrija o codigo';
      Exit;                         { com o codigo na tela, para corrigir }
    end;
    S := S + ' Digito verificador nao confere!';
  end;
  Ajuda('');
  if Form.Opcao(S + '  [I]nserir  [V]oltar', 'IV') = 'I' then
  begin
    Ajuda(AjudaForm);
    if Form.Executa then
    begin
      FillChar(Reg^, Tab^.TamReg, 0);
      DosCampos;
      Resultado(Tab^.Insere(Reg^), 'Inserido');
    end;
  end;
  Codigo.Texto := '';
end;

procedure TCadastro.Executa;
var
  Chave: string;
begin
  Aviso := '';
  Codigo.Texto := '';
  TelaNova(Titulo);
  repeat
    Form.Limpa;
    Form.Mostra;
    if not PedeCodigo then Exit;
    Chave := Codigo.Texto;
    if Tab^.Acha(Chave[1], Reg^) then Achou(Chave[1])
    else if Tab^.Erro = 0 then NaoAchou
    else Resultado(False, '');
  until False;
end;

procedure TCadastro.AbreChave(AChave: string);
begin
  Aviso := '';
  TelaNova(Titulo);
  Codigo.Texto := AChave;
  Codigo.Desenha(False);
  if Tab^.Acha(AChave[1], Reg^) then Achou(AChave[1])
  else if Tab^.Erro = 0 then Aviso := 'Nao encontrado'
  else Resultado(False, '');
end;

end.
