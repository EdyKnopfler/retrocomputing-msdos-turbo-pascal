unit Busca;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Busca por texto: digita o comeco, aparece a lista dos que combinam, e a
  escolha abre no cadastro. }
{$R-,S-}

interface

uses Teclado, Campos, Lista, Tabela, Cadastro;

type
  { Lista dos registros de uma tabela cuja chave secundaria comeca com um
    texto. A subclasse tem o registro num campo seu (R), chama Prepara no
    construtor e diz como ele aparece }
  PListaTabela = ^TListaTabela;
  TListaTabela = object(TLista)
    Tab: PTabela;

    { interno }
    N: Integer;
    Reg: Pointer;
    Prefixo: string;

    { ASec: qual indice secundario. ARegistro: o registro da subclasse }
    constructor Prepara(ATeclas: PTeclado; ATab: PTabela; ASec: Integer;
                        ARegistro: Pointer);

    { cada subclasse define: a linha da lista para o registro }
    function TextoLinha: string; virtual;

    { False: nenhum, ou erro em Tab^.Erro }
    function Procura(ATexto: string): Boolean;
    { Chave primaria do escolhido; '' se deu erro }
    function ChaveEscolhida: string;

    { interno }
    function Primeiro(var AId: LongInt; var S: string): Boolean; virtual;
    function Vizinho(Adiante: Boolean; var AId: LongInt;
                     var S: string): Boolean; virtual;
    function Combina: Boolean;
  end;

  PBusca = ^TBusca;
  TBusca = object
    Campo: TCampo;
    Aviso: string[78];              { a aparecer da proxima vez }

    { interno }
    Lista: PListaTabela;
    Cad: PCadastro;
    Titulo: string[60];

    { O rotulo do campo e o proprio titulo }
    constructor Inicia(ALista: PListaTabela; ACad: PCadastro;
                       ATitulo: string);
    { Escolhe e abre no cadastro, ate Esc }
    procedure Executa;
    { So escolhe. False = Esc no campo }
    function Escolhe(var AChave: string): Boolean;
  end;

implementation

uses Chaves;

const
  LinhaLista = 6;

{ ---------------- lista de uma tabela ---------------- }

constructor TListaTabela.Prepara(ATeclas: PTeclado; ATab: PTabela;
  ASec: Integer; ARegistro: Pointer);
begin
  TLista.Inicia(ATeclas, 2, LinhaLista, 78, LinhaAjuda - 1 - LinhaLista);
  Tab := ATab;
  N := ASec;
  Reg := ARegistro;
  Prefixo := '';
end;

function TListaTabela.TextoLinha: string;
begin
  RunError(ErMetodoAbstrato);
end;

{ O registro em Reg^ comeca com Prefixo, na forma canonica do indice? }
function TListaTabela.Combina: Boolean;
var
  K: string;
begin
  Tab^.PegaSecundaria(N, Reg^, K[1]);
  Tab^.Sec[N]^.Canoniza(K[1]);
  Combina := ComparaBytes(K[1], Prefixo[1], Length(Prefixo)) = 0;
end;

function TListaTabela.Primeiro(var AId: LongInt; var S: string): Boolean;
var
  K: string;
begin
  Primeiro := False;
  ChaveTexto(Prefixo, K[1], Tab^.TamSec[N]);
  if not Tab^.PrimeiroPor(N, K[1], AId, Reg^) then Exit;
  if not Combina then Exit;
  S := TextoLinha;
  Primeiro := True;
end;

function TListaTabela.Vizinho(Adiante: Boolean; var AId: LongInt;
                              var S: string): Boolean;
begin
  Vizinho := False;
  if not Tab^.VizinhoPor(N, Adiante, AId, Reg^) then Exit;
  if not Combina then Exit;
  S := TextoLinha;
  Vizinho := True;
end;

function TListaTabela.Procura(ATexto: string): Boolean;
begin
  Prefixo := Copy(ATexto, 1, Tab^.TamSec[N]);
  if Tab^.ColSec[N] <> nil then
    Tab^.ColSec[N]^.Aplica(Prefixo[1], Length(Prefixo));
  Procura := Carrega;
end;

function TListaTabela.ChaveEscolhida: string;
var
  S: string;
begin
  S := '';
  if Tab^.LeRegistro(Id[Atual], Reg^) then
  begin
    Tab^.PegaChave(Reg^, S[1]);
    S[0] := Chr(Tab^.TamChave);
  end;
  ChaveEscolhida := S;
end;

{ ---------------- tela de busca ---------------- }

constructor TBusca.Inicia(ALista: PListaTabela; ACad: PCadastro;
                          ATitulo: string);
var
  T: Byte;
begin
  Lista := ALista;
  Cad := ACad;
  Titulo := ATitulo;
  T := Lista^.Tab^.TamSec[Lista^.N];
  Aviso := '';
  Campo.Inicia(ATitulo + ': ', 2, LinhaCodigo, T, T + 1);
end;

function TBusca.Escolhe(var AChave: string): Boolean;
begin
  Escolhe := False;
  repeat
    TelaNova(Titulo);
    Ajuda('Digite o comeco e tecle Enter.  Esc: volta');
    Cad^.Form.Mensagem(Aviso);
    Aviso := '';
    if not Cad^.Form.Pede(@Campo) then Exit;
    while Copy(Campo.Texto, 1, 1) = ' ' do Delete(Campo.Texto, 1, 1);
    while Copy(Campo.Texto, Length(Campo.Texto), 1) = ' ' do
      Dec(Campo.Texto[0]);
    if Campo.Texto = '' then Aviso := 'Digite pelo menos uma letra'
    else if not Lista^.Procura(Campo.Texto) then
      Aviso := 'Nenhum encontrado'
    else
    begin
      Campo.Desenha(False);
      Ajuda('Cima/Baixo, PgUp/PgDn, Home  Enter: escolhe  Esc: outra busca');
      if Lista^.Executa then
      begin
        AChave := Lista^.ChaveEscolhida;
        if AChave <> '' then
        begin
          Escolhe := True;
          Exit;
        end;
      end;
    end;
    if Lista^.Tab^.Erro <> 0 then Aviso := TextoErro(Lista^.Tab^.Erro);
  until False;
end;

procedure TBusca.Executa;
var
  K: string;
begin
  Campo.Texto := '';
  while Escolhe(K) do
  begin
    Cad^.AbreChave(K);
    Aviso := Cad^.Aviso;
  end;
end;

end.
