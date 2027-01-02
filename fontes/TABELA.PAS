unit Tabela;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Arquivo de registros (.DAT) integrado com o seu indice (.IDX). Classe
  abstrata: cada cadastro tem a sua subclasse, que sabe onde ficam a chave e
  a marca de excluido no registro dela, e faz os casts num lugar so.

    type
      TClientes = object(TTabela)
        constructor Inicia;
        procedure PegaChave(var R; var Chave); virtual;
        function Excluido(var R): Boolean; virtual;
        procedure MarcaExcluido(var R; Sim: Boolean); virtual;
        function Acha(Cpf: TCpf; var C: TCliente): Boolean;
        ...
      end;

    constructor TClientes.Inicia;
    begin
      TTabela.Inicia('CLIENTE', SizeOf(TCliente), SizeOf(TCpf), 32, 32);
    end;

    function TClientes.Acha(Cpf: TCpf; var C: TCliente): Boolean;
    begin
      Acha := TTabela.Acha(Cpf, C);
    end;

  Indices secundarios (busca por nome...) aceitam repeticao. O construtor
  da subclasse os declara, depois de TTabela.Inicia, e PegaSecundaria tira
  do registro a chave de cada um:

    const
      PorNome = 1;                          (na ordem dos Secundario)
    ...
      SemAcento.SemAcento850;               (campo TCollate da subclasse)
      Secundario(30, 16, @SemAcento);       (tamanho da chave, cache, collate)
      Secundario(8, 16, nil);               (codigo: caracteres exatos)
    ...
    procedure TClientes.PegaSecundaria(N: Integer; var R; var Chave);
    begin
      case N of
        PorNome: ChaveTexto(TCliente(R).Nome, Chave, 30);
      end;
    end;

  Os arquivos sao .IX1, .IX2... Declarar um novo numa tabela que ja tem
  dados so exige reindexar.

  Os tres primeiros virtuais sao obrigatorios. Se faltar algum, Abre para o programa
  com o erro 211.

  O .DAT tem so os registros, crus. O espaco dos excluidos so volta com
  Compacta, para rodar com o sistema fora de operacao; ela passa por um .NOV
  e um .ANT, que Abre arruma se uma queda os deixar. Dados vao para o disco
  antes do indice: se a luz cair entre os dois, Reindexa acerta. }
{$R-,S-,I-}

interface

uses Maquina, Cache, Collate, BPTree;

const
  ErMetodoAbstrato = 211;           { erros de execucao }
  ErMuitosIndices = 201;
  MaxSecundarios = 8;

type
  PSecundario = ^TIndiceRepetido;

  PTabela = ^TTabela;
  TTabela = object
    Erro: Integer;                  { da ultima operacao; 0 = nenhum }
    PrecisaReindexar: Boolean;      { ate la, so Reindexa funciona }
    Repetidos: LongInt;             { que a ultima Reindexa marcou excluidos }
    Retirados: LongInt;             { registros que a ultima Compacta tirou }

    { interno }
    Nome: TNomeArq;
    TamReg, TamChave, PagDados, PagIndice: Word;
    Dados: TCache;                  { uma pagina por registro }
    Indice: TIndice;
    Reg: PPagina;                   { um registro, para uso temporario }
    QtdSec: Integer;
    Sec: array[1..MaxSecundarios] of PSecundario;
    TamSec, PagSec: array[1..MaxSecundarios] of Word;
    ColSec: array[1..MaxSecundarios] of PCollate;

    { Paginas: tamanho do cache de cada arquivo }
    constructor Inicia(ANome: string; ATamReg, ATamChave,
                       APagDados, APagIndice: Word);

    { cada subclasse define }
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;
    procedure PegaSecundaria(N: Integer; var R; var Chave); virtual;

    { Para o construtor da subclasse }
    procedure Secundario(ATamChave, APaginas: Word; ACollate: PCollate);

    { Cria os arquivos se nao existirem }
    function Abre: Boolean;
    function Fecha: Boolean;
    function Reindexa: Boolean;
    { Tira os excluidos, por um arquivo novo, e reindexa }
    function Compacta: Boolean;
    { Muitas alteracoes seguidas, sem esperar o disco a cada uma. Queda no
      meio obriga a reindexar. Chame TerminaLote mesmo depois de um erro }
    function ComecaLote: Boolean;
    function TerminaLote: Boolean;

    { As de baixo a subclasse redeclara com os seus tipos.
      False com Erro = 0: a chave nao existe }
    function Acha(var Chave, R): Boolean;
    function Insere(var R): Boolean;
    function Altera(var Chave, R): Boolean;   { R pode ter outra chave }
    function Exclui(var Chave): Boolean;

    { Leitura em ordem de chave: Inicio ou APartirDe, e Proximo ate False.
      Alterar a tabela no meio invalida o cursor }
    function Inicio(var C: TCursor): Boolean;
    function APartirDe(var C: TCursor; var Chave): Boolean;
    function Proximo(var C: TCursor; var R): Boolean;

    { O mesmo, pelo indice secundario N }
    function InicioPor(N: Integer; var C: TCursor): Boolean;
    function APartirDePor(N: Integer; var C: TCursor; var Chave): Boolean;
    function ProximoPor(N: Integer; var C: TCursor; var R): Boolean;

    { Para listas que andam nos dois sentidos, sem cursor: Pos identifica o
      registro (ate a proxima Compacta). O primeiro a partir de Chave, e o
      seguinte ou o anterior ao registro Pos }
    function PrimeiroPor(N: Integer; var Chave; var Pos: LongInt;
                         var R): Boolean;
    function VizinhoPor(N: Integer; Adiante: Boolean; var Pos: LongInt;
                        var R): Boolean;
    { O registro Pos. False com Erro = 0: esta excluido }
    function LeRegistro(Pos: LongInt; var R): Boolean;

    { interno }
    procedure LiberaTudo;
    function PoeSecundarias(var R; Pos: LongInt): Boolean;
    function TiraSecundarias(var R; Pos: LongInt; Ate: Integer): Boolean;
    function TrocaSecundarias(var Velho, Novo; Pos: LongInt): Boolean;
    function Pode: Boolean;
    function Onde(var Chave; var Pos: LongInt): Boolean;
    function LePos(Pos: LongInt; var R): Boolean;
    function GravaPos(Pos: LongInt; var R): Boolean;
    function Vale(var R): Boolean;
    function LePor(N: Integer; var C: TCursor; var Pos: LongInt;
                   var R): Boolean;
    function CopiaValidos(Novo: string; var Ficam: LongInt): Boolean;
    function Troca: Integer;
    function ArrumaTroca: Boolean;
  end;

implementation

uses Chaves, Disco;

type
  TChave = array[0..MaxTamChave - 1] of Byte;

function Existe(Nome: string): Boolean;
var
  F: file;
begin
  Assign(F, Nome);
  Reset(F, 1);
  Existe := IOResult = 0;
  Close(F);
  if IOResult <> 0 then;
end;

{ Devolvem 0 ou o codigo de erro }
function Renomeia(De, Para: string): Integer;
var
  F: file;
begin
  Assign(F, De);
  Rename(F, Para);
  Renomeia := IOResult;
end;

function ApagaArq(Nome: string): Integer;
var
  F: file;
begin
  Assign(F, Nome);
  Erase(F);
  ApagaArq := IOResult;
end;

constructor TTabela.Inicia(ANome: string; ATamReg, ATamChave,
                           APagDados, APagIndice: Word);
begin
  Nome := ANome;
  TamReg := ATamReg;
  TamChave := ATamChave;
  PagDados := APagDados;
  PagIndice := APagIndice;
  Erro := 0;
  Repetidos := 0;
  Retirados := 0;
  PrecisaReindexar := False;
  QtdSec := 0;
end;

procedure TTabela.Secundario(ATamChave, APaginas: Word; ACollate: PCollate);
begin
  if QtdSec = MaxSecundarios then RunError(ErMuitosIndices);
  Inc(QtdSec);
  TamSec[QtdSec] := ATamChave;
  PagSec[QtdSec] := APaginas;
  ColSec[QtdSec] := ACollate;
end;

{ ---------------- o que a subclasse tem que definir ---------------- }

procedure TTabela.PegaChave(var R; var Chave);
begin
  RunError(ErMetodoAbstrato);
end;

function TTabela.Excluido(var R): Boolean;
begin
  RunError(ErMetodoAbstrato);
end;

procedure TTabela.MarcaExcluido(var R; Sim: Boolean);
begin
  RunError(ErMetodoAbstrato);
end;

procedure TTabela.PegaSecundaria(N: Integer; var R; var Chave);
begin
  RunError(ErMetodoAbstrato);
end;

{ ---------------- abrir, fechar, reindexar ---------------- }

function TTabela.Abre: Boolean;
var
  K: TChave;
  N, Abertos: Integer;
  Falta: Boolean;                   { indice que sumiu, ou e novo }
  Ext: string[4];

  { Fecha o que ja abriu e devolve a memoria }
  procedure Desiste(Codigo: Integer);
  var
    i: Integer;
  begin
    if Abertos >= 0 then if Dados.Fecha then;
    if Abertos >= 1 then if Indice.Fecha then;
    for i := 2 to Abertos do if Sec[i - 1]^.Fecha then;
    LiberaTudo;
    Erro := Codigo;
  end;

begin
  Abre := False;
  PrecisaReindexar := False;
  Reg := nil;
  for N := 1 to MaxSecundarios do Sec[N] := nil;
  Abertos := -1;                    { 0 = dados, 1 = o principal, 2... }
  if MaxAvail < TamReg + LongInt(QtdSec) * SizeOf(TIndiceRepetido) then
  begin
    Erro := ErSemMemoria;
    Exit;
  end;
  GetMem(Reg, TamReg);
  for N := 1 to QtdSec do New(Sec[N]);

  { chama todos ja: metodo esquecido aparece aqui, e nao no meio do uso }
  FillChar(Reg^, TamReg, 0);
  MarcaExcluido(Reg^, False);
  if Excluido(Reg^) then;
  PegaChave(Reg^, K);
  for N := 1 to QtdSec do PegaSecundaria(N, Reg^, K);

  if not ArrumaTroca then
  begin
    Desiste(Erro);
    Exit;
  end;
  if not Dados.Abre(Nome + '.DAT', TamReg, PagDados) then
  begin
    Desiste(Dados.Erro);
    Exit;
  end;
  Abertos := 0;

  Falta := not Existe(Nome + '.IDX');
  if not Indice.Abre(Nome + '.IDX', TamChave, 512, PagIndice) then
  begin
    Desiste(Indice.Erro);
    Exit;
  end;
  Abertos := 1;
  PrecisaReindexar := Indice.Danificado;

  for N := 1 to QtdSec do
  begin
    Ext := '.IX' + Chr(Ord('0') + N);
    if not Existe(Nome + Ext) then Falta := True;
    if not Sec[N]^.Abre(Nome + Ext, TamSec[N], 512, PagSec[N]) then
    begin
      Desiste(Sec[N]^.Erro);
      Exit;
    end;
    Sec[N]^.Collate := ColSec[N];
    Inc(Abertos);
    if Sec[N]^.Danificado then PrecisaReindexar := True;
  end;

  Erro := 0;
  if Falta and (Dados.NumPaginas > 0) then
  begin
    { marca no principal, em disco: vale ate Reindexa }
    if Indice.ComecaLote(True) then;
    Erro := Indice.Erro;
    PrecisaReindexar := True;
  end;
  Abre := True;
end;

procedure TTabela.LiberaTudo;
var
  N: Integer;
begin
  for N := QtdSec downto 1 do
    if Sec[N] <> nil then Dispose(Sec[N]);
  if Reg <> nil then FreeMem(Reg, TamReg);
end;

function TTabela.Fecha: Boolean;
var
  N: Integer;
begin
  Erro := 0;
  if not Dados.Fecha then Erro := Dados.Erro;
  if not Indice.Fecha then Erro := Indice.Erro;
  for N := 1 to QtdSec do
    if not Sec[N]^.Fecha then Erro := Sec[N]^.Erro;
  LiberaTudo;
  Fecha := Erro = 0;
end;

{ Do fim para o comeco: se houver chave repetida, vale o registro mais novo,
  e o outro e marcado excluido para nao voltar numa proxima vez }
function TTabela.Reindexa: Boolean;
var
  Pos: LongInt;
  K: TChave;
  N: Integer;
begin
  Reindexa := False;
  Repetidos := 0;
  PrecisaReindexar := True;
  if not Indice.ComecaLote(True) then
  begin
    Erro := Indice.Erro;
    Exit;
  end;
  for N := 1 to QtdSec do
    if not Sec[N]^.ComecaLote(True) then
    begin
      Erro := Sec[N]^.Erro;
      Exit;
    end;
  Pos := Dados.NumPaginas;
  while Pos > 0 do
  begin
    Dec(Pos);
    if not LePos(Pos, Reg^) then Exit;
    if Vale(Reg^) then
    begin
      PegaChave(Reg^, K);
      if Indice.Insere(K, Pos) then
      begin
        if not PoeSecundarias(Reg^, Pos) then Exit;
      end
      else
        if Indice.Erro = ErChaveRepetida then
        begin
          Inc(Repetidos);
          MarcaExcluido(Reg^, True);
          if not GravaPos(Pos, Reg^) then Exit;
        end
        else
        begin
          Erro := Indice.Erro;
          Exit;
        end;
    end;
  end;
  for N := 1 to QtdSec do
    if not Sec[N]^.TerminaLote then
    begin
      Erro := Sec[N]^.Erro;
      Exit;
    end;
  if Indice.TerminaLote then PrecisaReindexar := False;
  Erro := Indice.Erro;
  Reindexa := not PrecisaReindexar;
end;

function TTabela.ComecaLote: Boolean;
var
  N: Integer;
begin
  ComecaLote := False;
  if not Pode then Exit;
  if not Indice.ComecaLote(False) then Erro := Indice.Erro;
  for N := 1 to QtdSec do
    if Erro = 0 then
      if not Sec[N]^.ComecaLote(False) then Erro := Sec[N]^.Erro;
  if Erro = 0 then Dados.Sincrono := False;
  ComecaLote := Erro = 0;
end;

{ Os dados antes dos indices, como em cada gravacao }
function TTabela.TerminaLote: Boolean;
var
  N: Integer;
begin
  Erro := 0;
  Dados.Sincrono := True;
  if not Dados.Sincroniza then Erro := Dados.Erro;
  for N := 1 to QtdSec do
    if not Sec[N]^.TerminaLote then Erro := Sec[N]^.Erro;
  if not Indice.TerminaLote then Erro := Indice.Erro;
  if Erro <> 0 then PrecisaReindexar := True;
  TerminaLote := Erro = 0;
end;

{ Os que valem vao, em sequencia, para um arquivo novo (.NOV). So com ele
  inteiro no disco, e com o indice ja marcado, os nomes sao trocados. Ate a
  troca terminar, o original fica intacto: numa queda, ArrumaTroca volta a ele
  na proxima abertura, e basta compactar de novo. Disco cheio so custa o .NOV.
  Precisa de espaco livre para os registros que valem }
function TTabela.Compacta: Boolean;
var
  Total, Ficam: LongInt;
  Codigo: Integer;
begin
  Compacta := False;
  Retirados := 0;
  if not ArrumaTroca then Exit;
  Total := Dados.NumPaginas;
  if not CopiaValidos(Nome + '.NOV', Ficam) then
  begin
    Codigo := Erro;
    if ApagaArq(Nome + '.NOV') <> 0 then;
    Erro := Codigo;
    Exit;
  end;

  { os dados vao mudar: o indice fica marcado, em disco, ate Reindexa }
  PrecisaReindexar := True;
  if not Indice.ComecaLote(True) then Codigo := Indice.Erro
  else
  begin
    if Dados.Suspende then Codigo := Troca else Codigo := Dados.Erro;
    if Codigo <> 0 then
      if ArrumaTroca then;          { volta ao original }
    if not Dados.Retoma(Nome + '.DAT') then
      if Codigo = 0 then Codigo := Dados.Erro;
  end;
  if Codigo <> 0 then
  begin
    if ApagaArq(Nome + '.NOV') <> 0 then;
    Erro := Codigo;
    Exit;
  end;
  Retirados := Total - Ficam;
  Compacta := Reindexa;
end;

{ Os registros que valem, em sequencia, no arquivo Novo, que vai inteiro para
  o disco antes de fechar }
function TTabela.CopiaValidos(Novo: string; var Ficam: LongInt): Boolean;
var
  F: file;
  Pos: LongInt;
  Escritos: Word;
begin
  Ficam := 0;
  Assign(F, Novo);
  Rewrite(F, TamReg);
  Erro := IOResult;
  Pos := 0;
  while (Erro = 0) and (Pos < Dados.NumPaginas) do
  begin
    if LePos(Pos, Reg^) then
      if Vale(Reg^) then
      begin
        BlockWrite(F, Reg^, 1, Escritos);
        Erro := IOResult;
        if (Erro = 0) and (Escritos <> 1) then Erro := ErIncompleto;
        Inc(Ficam);
      end;
    Inc(Pos);
  end;
  if Erro = 0 then Erro := ForcaDisco(F);
  if Erro = 0 then
  begin
    Close(F);
    Erro := IOResult;
  end
  else
  begin
    Close(F);
    if IOResult <> 0 then;
  end;
  CopiaValidos := Erro = 0;
end;

{ .DAT vira .ANT, .NOV vira .DAT, e o .ANT sai. Cada passo vai para o disco
  antes do seguinte. Devolve 0 ou o codigo de erro }
function TTabela.Troca: Integer;
var
  E: Integer;
begin
  E := Renomeia(Nome + '.DAT', Nome + '.ANT');
  EsvaziaBuffers;
  if E = 0 then
  begin
    E := Renomeia(Nome + '.NOV', Nome + '.DAT');
    EsvaziaBuffers;
  end;
  if E = 0 then
  begin
    E := ApagaArq(Nome + '.ANT');
    EsvaziaBuffers;
  end;
  Troca := E;
end;

{ O que sobra de uma compactacao interrompida. Nada e aproveitado do meio:
  sem o .DAT, o original volta do .ANT; com ele, a troca tinha terminado e o
  .ANT sai. O .NOV e sempre descartado }
function TTabela.ArrumaTroca: Boolean;
var
  E: Integer;
begin
  E := 0;
  if Existe(Nome + '.ANT') then
  begin
    if Existe(Nome + '.DAT') then E := ApagaArq(Nome + '.ANT')
    else E := Renomeia(Nome + '.ANT', Nome + '.DAT');
    EsvaziaBuffers;
  end;
  if (E = 0) and Existe(Nome + '.NOV') then
  begin
    E := ApagaArq(Nome + '.NOV');
    EsvaziaBuffers;
  end;
  Erro := E;
  ArrumaTroca := E = 0;
end;

{ ---------------- interno ---------------- }

function TTabela.Pode: Boolean;
begin
  if PrecisaReindexar or Indice.Danificado then
  begin
    PrecisaReindexar := True;
    Erro := ErPrecisaReindexar;
  end
  else Erro := 0;
  Pode := Erro = 0;
end;

function TTabela.LePos(Pos: LongInt; var R): Boolean;
var
  P: PPagina;
begin
  P := Dados.Pega(Pos);
  Erro := Dados.Erro;
  if P <> nil then
  begin
    Move(P^, R, TamReg);
    Dados.Solta(P);
  end;
  LePos := P <> nil;
end;

{ Pos = -1 acrescenta no fim }
function TTabela.GravaPos(Pos: LongInt; var R): Boolean;
var
  P: PPagina;
begin
  GravaPos := False;
  if Pos < 0 then P := Dados.Nova(Pos) else P := Dados.Pega(Pos);
  Erro := Dados.Erro;
  if P = nil then Exit;
  Move(R, P^, TamReg);
  GravaPos := Dados.Grava(P);
  Erro := Dados.Erro;
  Dados.Solta(P);
end;

{ Excluido nao vale, nem o zerado que sobra de uma queda ao acrescentar }
function TTabela.Vale(var R): Boolean;
var
  i: Word;
begin
  i := 0;
  while (i < TamReg) and (TPagina(R)[i] = 0) do Inc(i);
  Vale := (i < TamReg) and not Excluido(R);
end;

{ Posicao da chave, com o registro em Reg^. Confere se o indice e os dados
  estao de acordo }
function TTabela.Onde(var Chave; var Pos: LongInt): Boolean;
var
  K: TChave;
begin
  Onde := False;
  if not Pode then Exit;
  if not Indice.Acha(Chave, Pos) then
  begin
    Erro := Indice.Erro;
    Exit;
  end;
  if not LePos(Pos, Reg^) then Exit;
  PegaChave(Reg^, K);
  if not Vale(Reg^) or (ComparaBytes(K, Chave, TamChave) <> 0) then
  begin
    PrecisaReindexar := True;
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  Onde := True;
end;

{ Se um falhar, tira dos que ja receberam }
function TTabela.PoeSecundarias(var R; Pos: LongInt): Boolean;
var
  N, Codigo: Integer;
  K: TChave;
begin
  PoeSecundarias := False;
  for N := 1 to QtdSec do
  begin
    PegaSecundaria(N, R, K);
    if not Sec[N]^.Insere(K, Pos) then
    begin
      Codigo := Sec[N]^.Erro;
      if Sec[N]^.Danificado or not TiraSecundarias(R, Pos, N - 1) then
        PrecisaReindexar := True;
      Erro := Codigo;
      Exit;
    end;
  end;
  PoeSecundarias := True;
end;

{ Dos indices 1 a Ate }
function TTabela.TiraSecundarias(var R; Pos: LongInt; Ate: Integer): Boolean;
var
  N: Integer;
  K: TChave;
begin
  TiraSecundarias := True;
  for N := 1 to Ate do
  begin
    PegaSecundaria(N, R, K);
    if not Sec[N]^.Remove(K, Pos) then
    begin
      Erro := Sec[N]^.Erro;
      if Erro = 0 then Erro := ErPrecisaReindexar;    { deveria estar la }
      PrecisaReindexar := True;
      TiraSecundarias := False;
    end;
  end;
end;

{ So mexe nos indices em que a chave mudou }
function TTabela.TrocaSecundarias(var Velho, Novo; Pos: LongInt): Boolean;
var
  N: Integer;
  KV, KN, CV, CN: TChave;           { C.. = na forma canonica }
begin
  TrocaSecundarias := False;
  for N := 1 to QtdSec do
  begin
    PegaSecundaria(N, Velho, KV);
    PegaSecundaria(N, Novo, KN);
    CV := KV;
    CN := KN;
    Sec[N]^.Canoniza(CV);
    Sec[N]^.Canoniza(CN);
    if ComparaBytes(CV, CN, TamSec[N]) <> 0 then
      if not (Sec[N]^.Insere(KN, Pos) and Sec[N]^.Remove(KV, Pos)) then
      begin
        Erro := Sec[N]^.Erro;
        if Erro = 0 then Erro := ErPrecisaReindexar;
        PrecisaReindexar := True;
        Exit;
      end;
  end;
  TrocaSecundarias := True;
end;

{ ---------------- uso ---------------- }

function TTabela.Acha(var Chave, R): Boolean;
var
  Pos: LongInt;
begin
  Acha := False;
  if not Onde(Chave, Pos) then Exit;
  Move(Reg^, R, TamReg);
  Acha := True;
end;

function TTabela.Insere(var R): Boolean;
var
  Codigo: Integer;
  Pos: LongInt;
  K: TChave;
begin
  Insere := False;
  PegaChave(R, K);
  if Onde(K, Pos) then Erro := ErChaveRepetida;
  if Erro <> 0 then Exit;

  MarcaExcluido(R, False);
  Pos := Dados.NumPaginas;
  if not GravaPos(-1, R) then Exit;
  { o principal por ultimo: quem esta nele esta em todos }
  Codigo := 0;
  if not PoeSecundarias(R, Pos) then Codigo := Erro
  else if not Indice.Insere(K, Pos) then
  begin
    Codigo := Indice.Erro;
    if not TiraSecundarias(R, Pos, QtdSec) then PrecisaReindexar := True;
  end;
  if Codigo <> 0 then
  begin
    { sem indice o registro nao existe: desfaz }
    Move(R, Reg^, TamReg);
    MarcaExcluido(Reg^, True);
    if not GravaPos(Pos, Reg^) then PrecisaReindexar := True;
  end;
  Erro := Codigo;
  Insere := Codigo = 0;
end;

function TTabela.Altera(var Chave, R): Boolean;
var
  Pos, Outra: LongInt;
  K: TChave;
  Mudou: Boolean;
begin
  Altera := False;
  PegaChave(R, K);
  Mudou := ComparaBytes(K, Chave, TamChave) <> 0;
  if Mudou then
  begin
    if Onde(K, Outra) then Erro := ErChaveRepetida;
    if Erro <> 0 then Exit;
  end;
  if not Onde(Chave, Pos) then Exit;
  MarcaExcluido(R, False);
  if not GravaPos(Pos, R) then Exit;
  if Mudou then
    if not (Indice.Insere(K, Pos) and Indice.Remove(Chave)) then
    begin
      Erro := Indice.Erro;
      PrecisaReindexar := True;     { os dados ja tem a chave nova }
      Exit;
    end;
  if not TrocaSecundarias(Reg^, R, Pos) then Exit;    { Reg^ = como era }
  Altera := True;
end;

function TTabela.Exclui(var Chave): Boolean;
var
  Pos: LongInt;
begin
  Exclui := False;
  if not Onde(Chave, Pos) then Exit;
  MarcaExcluido(Reg^, True);
  if not GravaPos(Pos, Reg^) then Exit;
  if Indice.Remove(Chave) then
    Exclui := TiraSecundarias(Reg^, Pos, QtdSec)
  else
  begin
    Erro := Indice.Erro;
    PrecisaReindexar := True;
  end;
end;

function TTabela.Inicio(var C: TCursor): Boolean;
begin
  Inicio := False;
  if not Pode then Exit;
  Inicio := Indice.Inicio(C);
  Erro := Indice.Erro;
end;

function TTabela.APartirDe(var C: TCursor; var Chave): Boolean;
begin
  APartirDe := False;
  if not Pode then Exit;
  APartirDe := Indice.APartirDe(C, Chave);
  Erro := Indice.Erro;
end;

function TTabela.Proximo(var C: TCursor; var R): Boolean;
var
  K: TChave;
  Pos: LongInt;
begin
  Proximo := False;
  if not Pode then Exit;
  if Indice.Proximo(C, K, Pos) then Proximo := LePos(Pos, R)
  else Erro := Indice.Erro;
end;

{ ---------------- pelos secundarios ---------------- }

function TTabela.InicioPor(N: Integer; var C: TCursor): Boolean;
begin
  InicioPor := False;
  if not Pode then Exit;
  InicioPor := Sec[N]^.Inicio(C);
  Erro := Sec[N]^.Erro;
end;

function TTabela.APartirDePor(N: Integer; var C: TCursor;
                              var Chave): Boolean;
begin
  APartirDePor := False;
  if not Pode then Exit;
  APartirDePor := Sec[N]^.APartirDe(C, Chave);
  Erro := Sec[N]^.Erro;
end;

{ Confere o registro com o indice: uma queda no meio de uma alteracao pode
  ter deixado os dois em desacordo }
function TTabela.LePor(N: Integer; var C: TCursor; var Pos: LongInt;
                       var R): Boolean;
var
  K, KR: TChave;
begin
  LePor := False;
  if not Pode then Exit;
  if not Sec[N]^.Proximo(C, K, Pos) then
  begin
    Erro := Sec[N]^.Erro;
    Exit;
  end;
  if not LePos(Pos, Reg^) then Exit;
  PegaSecundaria(N, Reg^, KR);
  Sec[N]^.Canoniza(KR);
  if not Vale(Reg^) or (ComparaBytes(K, KR, TamSec[N]) <> 0) then
  begin
    PrecisaReindexar := True;
    Erro := ErPrecisaReindexar;
    Exit;
  end;
  Move(Reg^, R, TamReg);
  LePor := True;
end;

function TTabela.ProximoPor(N: Integer; var C: TCursor; var R): Boolean;
var
  Pos: LongInt;
begin
  ProximoPor := LePor(N, C, Pos, R);
end;

function TTabela.PrimeiroPor(N: Integer; var Chave; var Pos: LongInt;
                             var R): Boolean;
var
  C: TCursor;
begin
  PrimeiroPor := False;
  if APartirDePor(N, C, Chave) then PrimeiroPor := LePor(N, C, Pos, R);
end;

function TTabela.VizinhoPor(N: Integer; Adiante: Boolean; var Pos: LongInt;
                            var R): Boolean;
var
  C: TCursor;
  K: TChave;
  Ok: Boolean;
begin
  VizinhoPor := False;
  if not Pode then Exit;
  if not LePos(Pos, Reg^) then Exit;
  PegaSecundaria(N, Reg^, K);
  if Adiante then Ok := Sec[N]^.APartirDoPar(C, K, Pos + 1)
  else Ok := Sec[N]^.AntesDoPar(C, K, Pos);
  Erro := Sec[N]^.Erro;
  if Ok then VizinhoPor := LePor(N, C, Pos, R);
end;

function TTabela.LeRegistro(Pos: LongInt; var R): Boolean;
begin
  LeRegistro := False;
  if not Pode then Exit;
  if LePos(Pos, R) then LeRegistro := Vale(R);
end;

end.
