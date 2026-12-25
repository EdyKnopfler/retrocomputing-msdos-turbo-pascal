program Inst;
type
  TCompara = function(Ctx: Pointer; var A, B): Integer;
  TEntrega = procedure(Ctx: Pointer; var R);
  TBytes = array[0..65520] of Byte;
  TOrdenacao = record
    TamReg, Qtd: Word;
    Buf: ^TBytes;
    Ctx: Pointer;
    Compara: TCompara;
    Entrega: TEntrega;
  end;
  TVenda = record Produto: Integer; Centavos: LongInt end;
  PRelatorio = ^TRelatorio;
  TRelatorio = record
    Titulo: string[20];
    Linhas: Integer;
    Total: LongInt;
    Ord: TOrdenacao;
  end;
procedure OrdInicia(var O: TOrdenacao; TamReg, Max: Word; Ctx: Pointer;
                    Compara: TCompara; Entrega: TEntrega);
begin
  O.TamReg := TamReg; O.Qtd := 0; O.Ctx := Ctx;
  O.Compara := Compara; O.Entrega := Entrega;
  GetMem(O.Buf, TamReg * (Max + 1))
end;
procedure OrdPoe(var O: TOrdenacao; var R);
begin Inc(O.Qtd); Move(R, O.Buf^[O.Qtd * O.TamReg], O.TamReg) end;
procedure OrdExecuta(var O: TOrdenacao);
var i, j, T: Word;
begin
  T := O.TamReg;
  for i := 2 to O.Qtd do begin
    Move(O.Buf^[i * T], O.Buf^[0], T); j := i;
    while (j > 1) and (O.Compara(O.Ctx, O.Buf^[(j-1) * T], O.Buf^[0]) > 0) do begin
      Move(O.Buf^[(j-1) * T], O.Buf^[j * T], T); Dec(j)
    end;
    Move(O.Buf^[0], O.Buf^[j * T], T)
  end;
  for i := 1 to O.Qtd do O.Entrega(O.Ctx, O.Buf^[i * T])
end;
{$F+}
function PorProduto(Ctx: Pointer; var A, B): Integer;
begin PorProduto := TVenda(A).Produto - TVenda(B).Produto end;
function PorValor(Ctx: Pointer; var A, B): Integer;
begin
  if TVenda(A).Centavos < TVenda(B).Centavos then PorValor := -1
  else PorValor := Ord(TVenda(A).Centavos > TVenda(B).Centavos)
end;
procedure Imprime(Ctx: Pointer; var R);
begin
  with PRelatorio(Ctx)^ do begin
    Inc(Linhas); Inc(Total, TVenda(R).Centavos);
    WriteLn(Titulo, ' ', Linhas, ': ', TVenda(R).Produto, ' ', TVenda(R).Centavos)
  end
end;
{$F-}
procedure RelInicia(var R: TRelatorio; Titulo: string; Compara: TCompara);
begin
  R.Titulo := Titulo; R.Linhas := 0; R.Total := 0;
  OrdInicia(R.Ord, SizeOf(TVenda), 10, @R, Compara, Imprime)
end;
var R1, R2: TRelatorio; V: TVenda; i: Integer;
begin
  RelInicia(R1, 'produto', PorProduto); RelInicia(R2, 'valor', PorValor);
  for i := 1 to 3 do begin
    V.Produto := (i * 2) mod 5; V.Centavos := i * 1000;
    OrdPoe(R1.Ord, V); if i < 3 then OrdPoe(R2.Ord, V)
  end;
  OrdExecuta(R1.Ord); OrdExecuta(R2.Ord);
  WriteLn('totais: ', R1.Total, ' ', R2.Total)
end.
