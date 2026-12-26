unit Tabela;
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

  Os tres virtuais sao obrigatorios. Se faltar algum, Abre para o programa
  com o erro 211.

  O .DAT tem so os registros, crus. O espaco dos excluidos so volta com
  Compacta, para rodar com o sistema fora de operacao. Dados vao para o disco antes do indice: se a luz cair entre
  os dois, Reindexa acerta. }
{$R-,S-,I-}

interface

uses Cache, BPTree;

const
  ErMetodoAbstrato = 211;           { erro de execucao }

type
  TTabela = object
    Erro: Integer;                  { da ultima operacao; 0 = nenhum }
    PrecisaReindexar: Boolean;      { ate la, so Reindexa funciona }
    Repetidos: LongInt;             { que a ultima Reindexa marcou excluidos }
    Retirados: LongInt;             { registros que a ultima Compacta tirou }

    { interno }
    Nome: string[66];
    TamReg, TamChave, PagDados, PagIndice: Word;
    Dados: TCache;                  { uma pagina por registro }
    Indice: TIndice;
    Reg: PPagina;                   { um registro, para uso temporario }

    { Paginas: tamanho do cache de cada arquivo }
    constructor Inicia(ANome: string; ATamReg, ATamChave,
                       APagDados, APagIndice: Word);

    { cada subclasse define }
    procedure PegaChave(var R; var Chave); virtual;
    function Excluido(var R): Boolean; virtual;
    procedure MarcaExcluido(var R; Sim: Boolean); virtual;

    { Cria os arquivos se nao existirem }
    function Abre: Boolean;
    function Fecha: Boolean;
    function Reindexa: Boolean;
    function Compacta: Boolean;     { tira os excluidos e reindexa }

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

    { interno }
    function Pode: Boolean;
    function Onde(var Chave; var Pos: LongInt): Boolean;
    function LePos(Pos: LongInt; var R): Boolean;
    function GravaPos(Pos: LongInt; var R): Boolean;
    function Vale(var R): Boolean;
  end;

implementation

uses Chaves;

type
  TChave = array[0..MaxTamChave - 1] of Byte;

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

{ ---------------- abrir, fechar, reindexar ---------------- }

function TTabela.Abre: Boolean;
var
  F: file;
  K: TChave;
  TinhaIndice: Boolean;
begin
  Abre := False;
  if MaxAvail < TamReg then
  begin
    Erro := ErSemMemoria;
    Exit;
  end;
  GetMem(Reg, TamReg);

  { chama os tres ja: metodo esquecido aparece aqui, e nao no meio do uso }
  FillChar(Reg^, TamReg, 0);
  MarcaExcluido(Reg^, False);
  if Excluido(Reg^) then;
  PegaChave(Reg^, K);

  Assign(F, Nome + '.IDX');
  Reset(F, 1);
  TinhaIndice := IOResult = 0;
  if TinhaIndice then Close(F);

  if Dados.Abre(Nome + '.DAT', TamReg, PagDados) then
  begin
    if Indice.Abre(Nome + '.IDX', TamChave, 512, PagIndice) then
    begin
      Erro := 0;
      { indice sumiu e ha dados: fica marcado ate Reindexa }
      if not TinhaIndice and (Dados.NumPaginas > 0) then
      begin
        if Indice.ComecaLote(True) then;
        Erro := Indice.Erro;
        PrecisaReindexar := True;
      end
      else PrecisaReindexar := Indice.Danificado;
      Abre := True;
      Exit;
    end;
    Erro := Indice.Erro;
    if Dados.Fecha then;
  end
  else Erro := Dados.Erro;
  FreeMem(Reg, TamReg);
end;

function TTabela.Fecha: Boolean;
begin
  Erro := 0;
  if not Dados.Fecha then Erro := Dados.Erro;
  if not Indice.Fecha then Erro := Indice.Erro;
  FreeMem(Reg, TamReg);
  Fecha := Erro = 0;
end;

{ Do fim para o comeco: se houver chave repetida, vale o registro mais novo,
  e o outro e marcado excluido para nao voltar numa proxima vez }
function TTabela.Reindexa: Boolean;
var
  Pos: LongInt;
  K: TChave;
begin
  Reindexa := False;
  Repetidos := 0;
  PrecisaReindexar := True;
  if not Indice.ComecaLote(True) then
  begin
    Erro := Indice.Erro;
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
      if not Indice.Insere(K, Pos) then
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
  if Indice.TerminaLote then PrecisaReindexar := False;
  Erro := Indice.Erro;
  Reindexa := not PrecisaReindexar;
end;

{ No proprio arquivo: os que valem descem para ocupar os buracos, e o fim e
  cortado. Uma queda no meio deixa registros em dobro, nunca de menos, e o
  indice marcado; Reindexa tira os dobrados }
function TTabela.Compacta: Boolean;
var
  Pos, Destino: LongInt;
begin
  Compacta := False;
  Retirados := 0;
  PrecisaReindexar := True;
  if not Indice.ComecaLote(True) then
  begin
    Erro := Indice.Erro;
    Exit;
  end;
  Pos := 0;
  Destino := 0;
  Erro := 0;
  Dados.Sincrono := False;
  while (Pos < Dados.NumPaginas) and (Erro = 0) do
  begin
    if LePos(Pos, Reg^) then
      if Vale(Reg^) then
      begin
        if Destino < Pos then
          if GravaPos(Destino, Reg^) then;
        Inc(Destino);
      end;
    Inc(Pos);
  end;
  Dados.Sincrono := True;
  if Erro <> 0 then Exit;
  { so corta depois que as copias estao no disco }
  if not (Dados.Sincroniza and Dados.Trunca(Destino)) then
  begin
    Erro := Dados.Erro;
    Exit;
  end;
  Retirados := Pos - Destino;
  Compacta := Reindexa;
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
  if Indice.Insere(K, Pos) then Insere := True
  else
  begin
    { sem indice o registro nao existe: desfaz }
    Move(R, Reg^, TamReg);
    MarcaExcluido(Reg^, True);
    if GravaPos(Pos, Reg^) then;
    Erro := Indice.Erro;
  end;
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
  if Indice.Remove(Chave) then Exclui := True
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

end.
