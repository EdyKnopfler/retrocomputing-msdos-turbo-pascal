unit TelaRel;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Tela que pede o mes e gera um relatorio em arquivo }
{$R-,S-}

interface

uses Maquina, Teclado, Campos, Formular, Vendas, Relator;

type
  TTelaRelatorio = object
    Mes: TCampoDigitos;             { MMAAAA }
    Form: TFormulario;

    { interno }
    Rel: PRelatorio;
    Relogio: PRelogio;

    constructor Inicia(ATeclas: PTeclado; ARel: PRelatorio;
                       ARelogio: PRelogio);
    procedure Executa;
  end;

implementation

uses Crt, Config, Cadastro;

constructor TTelaRelatorio.Inicia(ATeclas: PTeclado; ARel: PRelatorio;
                                  ARelogio: PRelogio);
begin
  Rel := ARel;
  Relogio := ARelogio;
  Form.Inicia(ATeclas, LinhaMensagem);
  Mes.Inicia('Mes: ', 2, LinhaCodigo, 6, '99/9999');
end;

procedure TTelaRelatorio.Executa;
var
  D: TData;
  H: THora;
  Aviso: string[78];
  T: LongInt;
  S: string[12];
begin
  Relogio^.Le(D, H);
  Aviso := '';
  TelaNova('Relatorio: ' + Rel^.Titulo);
  repeat
    Ajuda('Mes e ano (102026), ou so Enter para o mes atual.  Esc: volta');
    Mes.Texto := '';
    Form.Mensagem(Aviso);
    if not Form.Pede(@Mes) then Exit;
    GotoXY(1, LinhaCodigo + 2);
    ClrEol;
    GotoXY(1, LinhaCodigo + 3);
    ClrEol;
    if Mes.Texto = '' then Mes.Texto := Copy(D, 5, 2) + Copy(D, 1, 4);
    T := Tiques;
    Form.Mensagem('Gerando...');
    if (Length(Mes.Texto) < 6) or (Copy(Mes.Texto, 1, 2) < '01')
      or (Copy(Mes.Texto, 1, 2) > '12') then
      Aviso := 'Mes invalido. Exemplo: 10/2026'
    else if Rel^.Gera(Copy(Mes.Texto, 3, 4) + Copy(Mes.Texto, 1, 2)) then
    begin
      Str(Rel^.Vendas, S);
      GotoXY(2, LinhaCodigo + 2);
      Write(Mes.Visivel, ': ', S, ' venda(s), ', Centavos(Rel^.Total));
      GotoXY(2, LinhaCodigo + 3);
      Write('Arquivo: ', Encurta(Rel^.Arquivo, 68));
      Str((Tiques - T) / 18.2065: 0: 1, S);
      Aviso := 'Relatorio gerado em ' + S + ' s';
    end
    else if Rel^.Erro = 0 then Aviso := 'Nenhuma venda nesse mes'
    else Aviso := TextoErro(Rel^.Erro);
  until False;
end;

end.
