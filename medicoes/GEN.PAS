program Gen;
type
  TBytes = array[0..65520] of Byte;
  PBytes = ^TBytes;
  TOrdenador = object
    Tam, Qtd: Word;
    Buf: PBytes;
    constructor Init(TamReg, MaxRegs: Word);
    procedure Poe(var R);
    procedure Ordena;
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;
  TVenda = record Produto: array[1..13] of Char; Centavos: LongInt end;
  TCliente = record Nome: string[20] end;
  TPorValor = object(TOrdenador)
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;
  TPorNome = object(TOrdenador)
    function Compara(var A, B): Integer; virtual;
    procedure Entrega(var R); virtual;
  end;
constructor TOrdenador.Init(TamReg, MaxRegs: Word);
begin Tam := TamReg; Qtd := 0; GetMem(Buf, TamReg * (MaxRegs + 1)) end;
procedure TOrdenador.Poe(var R);
begin Inc(Qtd); Move(R, Buf^[Qtd * Tam], Tam) end;
function TOrdenador.Compara(var A, B): Integer; begin Compara := 0 end;
procedure TOrdenador.Entrega(var R); begin end;
procedure TOrdenador.Ordena;
var i, j: Word;
begin
  for i := 2 to Qtd do begin
    Move(Buf^[i * Tam], Buf^[0], Tam); j := i;
    while (j > 1) and (Compara(Buf^[(j-1) * Tam], Buf^[0]) > 0) do begin
      Move(Buf^[(j-1) * Tam], Buf^[j * Tam], Tam); Dec(j)
    end;
    Move(Buf^[0], Buf^[j * Tam], Tam)
  end;
  for i := 1 to Qtd do Entrega(Buf^[i * Tam])
end;
function TPorValor.Compara(var A, B): Integer;
begin
  if TVenda(A).Centavos < TVenda(B).Centavos then Compara := -1
  else Compara := Ord(TVenda(A).Centavos > TVenda(B).Centavos)
end;
procedure TPorValor.Entrega(var R);
begin WriteLn(TVenda(R).Produto, ' ', TVenda(R).Centavos) end;
function TPorNome.Compara(var A, B): Integer;
begin
  if TCliente(A).Nome < TCliente(B).Nome then Compara := -1
  else Compara := Ord(TCliente(A).Nome > TCliente(B).Nome)
end;
procedure TPorNome.Entrega(var R); begin WriteLn(TCliente(R).Nome) end;
var V: TVenda; C: TCliente; PV: TPorValor; PN: TPorNome;
begin
  PV.Init(SizeOf(TVenda), 10); PN.Init(SizeOf(TCliente), 10);
  V.Produto := '7891000000003'; V.Centavos := 79711; PV.Poe(V);
  V.Produto := '7891000000001'; V.Centavos := 53510; PV.Poe(V);
  V.Produto := '7891000000002'; V.Centavos := 70520; PV.Poe(V);
  C.Nome := 'Simone'; PN.Poe(C); C.Nome := 'Hugo'; PN.Poe(C); C.Nome := 'Lucas'; PN.Poe(C);
  PV.Ordena; PN.Ordena
end.
