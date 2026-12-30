unit RBTree;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Arvore red-black em memoria: mapa ordenado de chave para valor.

  Chave e valor sao blocos de bytes de tamanho fixo, definidos em Inicia.
  Regras mantidas (ver Verifica em T_RB.PAS):
    1. a raiz e preta;
    2. no vermelho nao tem filho vermelho;
    3. todo caminho da raiz ate um nil passa pelo mesmo numero de pretos.
  Com isso a altura nunca passa de 2*log2(n+1).

  Os nos saem de blocos de memoria da propria arvore. No removido volta para
  uma lista de livres; a memoria so volta ao sistema em Esvazia.

  O endereco do valor nao muda enquanto a chave existir, mesmo que outras
  sejam inseridas ou removidas.

  Nao copie uma instancia: as copias dividiriam os mesmos nos. }
{$R-,S-}

interface

uses Maquina;

type
  PNo = ^TNo;
  TNo = record
    Esq, Dir, Pai: PNo;
    Vermelho: Boolean;
    Folga: Byte;                    { chave em endereco par }
    Dados: array[0..0] of Byte;     { chave e, em seguida, valor }
  end;

  PBloco = ^TBloco;
  TBloco = record
    Prox: PBloco;
    Area: array[0..65000] of Byte;
  end;

  TArvore = object
    Raiz: PNo;
    Qtd: LongInt;                   { nos na arvore }
    MaxNos: LongInt;                { limite de nos; 0 = so a memoria }
    TamChave, TamValor: Word;

    { interno: reserva de nos }
    TamNo, NosPorBloco, Usados: Word;
    Blocos: PBloco;
    Livres: PNo;

    procedure Inicia(ATamChave, ATamValor: Word);
    procedure Esvazia;

    { Devolvem o endereco do valor, ou nil }
    function Acha(var Chave): Pointer;
    { Chave nova entra com o valor zerado e Criou = True. Se ja existia,
      devolve o valor atual. nil = nao ha espaco; a arvore nao muda. }
    function Insere(var Chave; var Criou: Boolean): Pointer;

    { False = a chave nao existia }
    function Remove(var Chave): Boolean;

    { Percurso em ordem de chave; nil = acabou }
    function Primeiro: PNo;
    function Proximo(N: PNo): PNo;
    function ChaveDe(N: PNo): Pointer;
    function ValorDe(N: PNo): Pointer;

    { interno }
    function AchaNo(var Chave): PNo;
    function NovoNo: PNo;
    procedure GiraEsq(X: PNo);
    procedure GiraDir(X: PNo);
    procedure Substitui(Velho, Novo: PNo);
    procedure AcertaInsercao(N: PNo);
    procedure AcertaRemocao(X, PX: PNo);
  end;

implementation

uses Chaves;

const
  TamCabecalho = SizeOf(TNo) - 1;   { TNo sem os Dados }
  TamBloco = 1024;

function EhVermelho(N: PNo): Boolean;
begin
  EhVermelho := (N <> nil) and N^.Vermelho;   { nil conta como preto }
end;

procedure TArvore.Inicia(ATamChave, ATamValor: Word);
begin
  TamChave := ATamChave;
  TamValor := ATamValor;
  TamNo := TamCabecalho + TamChave + TamValor;
  if Odd(TamNo) then Inc(TamNo);
  NosPorBloco := (TamBloco - SizeOf(Pointer)) div TamNo;
  if NosPorBloco = 0 then NosPorBloco := 1;
  MaxNos := 0;
  Blocos := nil;
  Esvazia;
end;

procedure TArvore.Esvazia;
var
  B: PBloco;
begin
  while Blocos <> nil do
  begin
    B := Blocos;
    Blocos := B^.Prox;
    FreeMem(B, SizeOf(Pointer) + NosPorBloco * TamNo);
  end;
  Raiz := nil;
  Livres := nil;
  Qtd := 0;
  Usados := NosPorBloco;            { obriga a pedir um bloco }
end;

function TArvore.NovoNo: PNo;
var
  B: PBloco;
  Tam: Word;
begin
  NovoNo := nil;
  if (MaxNos > 0) and (Qtd >= MaxNos) then Exit;
  if Livres <> nil then
  begin
    NovoNo := Livres;
    Livres := Livres^.Dir;
    Exit;
  end;
  if Usados = NosPorBloco then
  begin
    Tam := SizeOf(Pointer) + NosPorBloco * TamNo;
    if MaxAvail < Tam then Exit;
    GetMem(B, Tam);
    B^.Prox := Blocos;
    Blocos := B;
    Usados := 0;
  end;
  NovoNo := @Blocos^.Area[Usados * TamNo];
  Inc(Usados);
end;

function TArvore.ChaveDe(N: PNo): Pointer;
begin
  ChaveDe := @N^.Dados;
end;

function TArvore.ValorDe(N: PNo): Pointer;
begin
  ValorDe := @N^.Dados[TamChave];
end;

function TArvore.AchaNo(var Chave): PNo;
var
  N: PNo;
  C: Integer;
begin
  N := Raiz;
  C := 1;
  while (N <> nil) and (C <> 0) do
  begin
    C := ComparaBytes(Chave, N^.Dados, TamChave);
    if C < 0 then N := N^.Esq
    else if C > 0 then N := N^.Dir;
  end;
  AchaNo := N;
end;

function TArvore.Acha(var Chave): Pointer;
var
  N: PNo;
begin
  N := AchaNo(Chave);
  if N = nil then Acha := nil else Acha := ValorDe(N);
end;

function TArvore.Primeiro: PNo;
var
  N: PNo;
begin
  N := Raiz;
  if N <> nil then
    while N^.Esq <> nil do N := N^.Esq;
  Primeiro := N;
end;

function TArvore.Proximo(N: PNo): PNo;
var
  P: PNo;
begin
  if N^.Dir <> nil then
  begin
    N := N^.Dir;
    while N^.Esq <> nil do N := N^.Esq;
    Proximo := N;
  end
  else
  begin
    { sobe ate chegar a um pai pelo lado esquerdo }
    P := N^.Pai;
    while (P <> nil) and (N = P^.Dir) do
    begin
      N := P;
      P := P^.Pai;
    end;
    Proximo := P;
  end;
end;

{ Poe Novo (pode ser nil) no lugar de Velho, do ponto de vista do pai }
procedure TArvore.Substitui(Velho, Novo: PNo);
var
  P: PNo;
begin
  P := Velho^.Pai;
  if P = nil then Raiz := Novo
  else if P^.Esq = Velho then P^.Esq := Novo
  else P^.Dir := Novo;
  if Novo <> nil then Novo^.Pai := P;
end;

{     X            Y
     / \          / \
    a   Y   ->   X   c
       / \      / \
      b   c    a   b       }
procedure TArvore.GiraEsq(X: PNo);
var
  Y: PNo;
begin
  Y := X^.Dir;
  Substitui(X, Y);
  X^.Dir := Y^.Esq;
  if X^.Dir <> nil then X^.Dir^.Pai := X;
  Y^.Esq := X;
  X^.Pai := Y;
end;

{ O espelho de GiraEsq }
procedure TArvore.GiraDir(X: PNo);
var
  Y: PNo;
begin
  Y := X^.Esq;
  Substitui(X, Y);
  X^.Esq := Y^.Dir;
  if X^.Esq <> nil then X^.Esq^.Pai := X;
  Y^.Dir := X;
  X^.Pai := Y;
end;

function TArvore.Insere(var Chave; var Criou: Boolean): Pointer;
var
  N, P: PNo;
  C: Integer;
begin
  Criou := False;
  P := nil;
  N := Raiz;
  C := 0;
  while N <> nil do
  begin
    C := ComparaBytes(Chave, N^.Dados, TamChave);
    if C = 0 then
    begin
      Insere := ValorDe(N);
      Exit;
    end;
    P := N;
    if C < 0 then N := N^.Esq else N := N^.Dir;
  end;

  N := NovoNo;
  if N = nil then
  begin
    Insere := nil;
    Exit;
  end;
  FillChar(N^, TamNo, 0);
  Move(Chave, N^.Dados, TamChave);
  N^.Pai := P;
  N^.Vermelho := True;              { nao altera a contagem de pretos }
  if P = nil then Raiz := N
  else if C < 0 then P^.Esq := N
  else P^.Dir := N;
  Inc(Qtd);
  AcertaInsercao(N);
  Criou := True;
  Insere := ValorDe(N);
end;

{ N e vermelho. O unico defeito possivel e o pai tambem ser vermelho }
procedure TArvore.AcertaInsercao(N: PNo);
var
  P, Avo, Tio: PNo;
begin
  while (N <> Raiz) and N^.Pai^.Vermelho do
  begin
    P := N^.Pai;
    Avo := P^.Pai;                  { existe: P e vermelho, logo nao e raiz }
    if P = Avo^.Esq then
    begin
      Tio := Avo^.Dir;
      if EhVermelho(Tio) then
      begin
        { o avo cede o preto aos dois filhos; o defeito sobe }
        P^.Vermelho := False;
        Tio^.Vermelho := False;
        Avo^.Vermelho := True;
        N := Avo;
      end
      else
      begin
        if N = P^.Dir then
        begin
          { joelho: alinha antes de girar o avo }
          GiraEsq(P);
          N := P;
          P := N^.Pai;
        end;
        P^.Vermelho := False;
        Avo^.Vermelho := True;
        GiraDir(Avo);
      end;
    end
    else
    begin
      Tio := Avo^.Esq;
      if EhVermelho(Tio) then
      begin
        P^.Vermelho := False;
        Tio^.Vermelho := False;
        Avo^.Vermelho := True;
        N := Avo;
      end
      else
      begin
        if N = P^.Esq then
        begin
          GiraDir(P);
          N := P;
          P := N^.Pai;
        end;
        P^.Vermelho := False;
        Avo^.Vermelho := True;
        GiraEsq(Avo);
      end;
    end;
  end;
  Raiz^.Vermelho := False;
end;

function TArvore.Remove(var Chave): Boolean;
var
  N, S, X, PX: PNo;
  PerdeuPreto: Boolean;
begin
  N := AchaNo(Chave);
  Remove := N <> nil;
  if N = nil then Exit;

  { X ocupa o lugar que ficou vago; PX e o pai dele (X pode ser nil) }
  PerdeuPreto := not N^.Vermelho;
  PX := N^.Pai;
  if N^.Esq = nil then
  begin
    X := N^.Dir;
    Substitui(N, X);
  end
  else if N^.Dir = nil then
  begin
    X := N^.Esq;
    Substitui(N, X);
  end
  else
  begin
    { dois filhos: o sucessor S sai de onde esta e assume o lugar e a cor
      de N. Religa ponteiros em vez de copiar dados, para nao invalidar o
      endereco do valor de S }
    S := N^.Dir;
    while S^.Esq <> nil do S := S^.Esq;
    PerdeuPreto := not S^.Vermelho;
    X := S^.Dir;
    if S^.Pai = N then PX := S
    else
    begin
      PX := S^.Pai;
      Substitui(S, X);
      S^.Dir := N^.Dir;
      S^.Dir^.Pai := S;
    end;
    Substitui(N, S);
    S^.Esq := N^.Esq;
    S^.Esq^.Pai := S;
    S^.Vermelho := N^.Vermelho;
  end;
  if PerdeuPreto then AcertaRemocao(X, PX);

  N^.Dir := Livres;
  Livres := N;
  Dec(Qtd);
end;

{ Os caminhos que passam por X tem um preto a menos que os outros }
procedure TArvore.AcertaRemocao(X, PX: PNo);
var
  Irmao: PNo;
begin
  while (X <> Raiz) and not EhVermelho(X) do
  begin
    { o irmao existe: o lado dele tem pelo menos um preto a mais }
    if X = PX^.Esq then
    begin
      Irmao := PX^.Dir;
      if Irmao^.Vermelho then
      begin
        { passa a ter um irmao preto }
        Irmao^.Vermelho := False;
        PX^.Vermelho := True;
        GiraEsq(PX);
        Irmao := PX^.Dir;
      end;
      if not EhVermelho(Irmao^.Esq) and not EhVermelho(Irmao^.Dir) then
      begin
        { tira um preto do outro lado tambem; a falta sobe }
        Irmao^.Vermelho := True;
        X := PX;
        PX := X^.Pai;
      end
      else
      begin
        if not EhVermelho(Irmao^.Dir) then
        begin
          { leva o sobrinho vermelho para o lado de fora }
          Irmao^.Esq^.Vermelho := False;
          Irmao^.Vermelho := True;
          GiraDir(Irmao);
          Irmao := PX^.Dir;
        end;
        { o giro traz um preto para o lado de X: resolvido }
        Irmao^.Vermelho := PX^.Vermelho;
        PX^.Vermelho := False;
        Irmao^.Dir^.Vermelho := False;
        GiraEsq(PX);
        X := Raiz;
      end;
    end
    else
    begin
      Irmao := PX^.Esq;
      if Irmao^.Vermelho then
      begin
        Irmao^.Vermelho := False;
        PX^.Vermelho := True;
        GiraDir(PX);
        Irmao := PX^.Esq;
      end;
      if not EhVermelho(Irmao^.Esq) and not EhVermelho(Irmao^.Dir) then
      begin
        Irmao^.Vermelho := True;
        X := PX;
        PX := X^.Pai;
      end
      else
      begin
        if not EhVermelho(Irmao^.Esq) then
        begin
          Irmao^.Dir^.Vermelho := False;
          Irmao^.Vermelho := True;
          GiraEsq(Irmao);
          Irmao := PX^.Esq;
        end;
        Irmao^.Vermelho := PX^.Vermelho;
        PX^.Vermelho := False;
        Irmao^.Esq^.Vermelho := False;
        GiraDir(PX);
        X := Raiz;
      end;
    end;
  end;
  if X <> nil then X^.Vermelho := False;
end;

end.
