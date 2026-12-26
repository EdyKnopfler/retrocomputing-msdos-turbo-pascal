unit Collate;
{ Forma canonica de um texto, para indices de busca textual: uma tabela diz por
  qual caractere cada um e trocado antes de ir para a chave. So a chave muda; o
  registro continua como foi digitado.

    C.SemAcento850;
    Indice.Collate := @C;           (Jose, JOSE e Jos + e agudo: iguais)

  Cada indice com repeticao tem o seu, ou nil para comparar os caracteres
  exatos. O indice aplica o collate ao gravar e ao procurar.

  Mudar o collate de um indice que ja existe exige reindexar. }
{$R-,S-}

interface

type
  PCollate = ^TCollate;
  TCollate = object
    Mapa: array[Char] of Char;

    { Ponto de partida: escolha um }
    procedure Exato;                { nao troca nada }
    procedure Maiusculas;           { so a..z }
    procedure SemAcento850;         { maiusculas sem acento nem cedilha, na
                                      pagina de codigo 850 }
    procedure SemAcento437;         { na 437, que nao tem a e o com til }

    { Ajuste: cada caractere de De passa a valer Para }
    procedure Troca(De: string; Para: Char);

    procedure Aplica(var K; Tam: Word);
  end;

implementation

procedure TCollate.Exato;
var
  C: Char;
begin
  for C := #0 to #255 do Mapa[C] := C;
end;

procedure TCollate.Maiusculas;
var
  C: Char;
begin
  Exato;
  for C := 'a' to 'z' do Mapa[C] := UpCase(C);
end;

procedure TCollate.SemAcento850;
begin
  Maiusculas;
  Troca(#131#132#133#134#142#143#160#181#182#183#198#199, 'A');
  Troca(#128#135, 'C');
  Troca(#130#136#137#138#144#210#211#212, 'E');
  Troca(#139#140#141#161#214#215#216#222, 'I');
  Troca(#164#165, 'N');
  Troca(#147#148#149#153#162#224#226#227#228#229, 'O');
  Troca(#129#150#151#154#163#233#234#235, 'U');
  Troca(#152#236#237, 'Y');
end;

procedure TCollate.SemAcento437;
begin
  Maiusculas;
  Troca(#131#132#133#134#142#143#160, 'A');
  Troca(#128#135, 'C');
  Troca(#130#136#137#138#144, 'E');
  Troca(#139#140#141#161, 'I');
  Troca(#164#165, 'N');
  Troca(#147#148#149#153#162, 'O');
  Troca(#129#150#151#154#163, 'U');
  Troca(#152, 'Y');
end;

procedure TCollate.Troca(De: string; Para: Char);
var
  i: Integer;
begin
  for i := 1 to Length(De) do Mapa[De[i]] := Para;
end;

procedure TCollate.Aplica(var K; Tam: Word);
var
  C: array[1..255] of Char absolute K;
  i: Word;
begin
  for i := 1 to Tam do C[i] := Mapa[C[i]];
end;

end.
