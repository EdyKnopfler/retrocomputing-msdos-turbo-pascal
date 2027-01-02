unit Testes;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Mini framework de testes. Uso:

    Inicio('T_XXX');
    Caso('nome do caso', Procedimento);   (compilado com F+)
    Fim;

  Resultado na tela e em T_XXX.LOG. Com um numero na linha de comando
  (T_XXX 3), roda so aquele caso. Sai com ERRORLEVEL 1 se algo falhar. }
{$S-}   { AoSair precisa funcionar mesmo depois de estouro de pilha }

interface

uses Maquina;

type
  TCaso = procedure;

procedure Inicio(Programa: string);
procedure Caso(Nome: string; P: TCaso);
procedure Confere(Descricao: string; Ok: Boolean);
procedure ConfereInt(Descricao: string; Esperado, Obtido: LongInt);
procedure ConfereTxt(Descricao, Esperado, Obtido: string);
procedure Nota(S: string);          { informacao, sem conferir nada }
{ Uma medicao de tempo. So no DOS: no Linux o relogio dos testes anda de
  55 em 55 ms, como o do PC, e quase tudo sairia 0 }
procedure NotaTempo(S: string);
procedure Fim;

implementation

const
  MaxFalhasPorCaso = 5;             { as demais so sao contadas }

var
  Log: Text;
  Aberto: Boolean;
  Atual: string;
  Numero, SoEste, Rodados, CasosRuins: Integer;
  Conferencias, Falhas: LongInt;
  SaidaAnterior: Pointer;

procedure Linha(S: string);
begin
  WriteLn(S);
  WriteLn(Log, S);
end;

{ Erro de execucao no meio de um caso: registra antes de sair }
{$F+}
procedure AoSair;
{$F-}
begin
  ExitProc := SaidaAnterior;
  if Aberto then
  begin
    if ErrorAddr <> nil then
    begin
      { sem concatenar: pode ter sobrado pouca pilha }
      WriteLn('*** ERRO DE EXECUCAO ', ExitCode, ' no caso ', Atual);
      WriteLn(Log, '*** ERRO DE EXECUCAO ', ExitCode, ' no caso ', Atual);
    end;
    Close(Log);
  end;
end;

procedure Inicio(Programa: string);
var
  Codigo: Integer;
begin
{$IFDEF FPC}
  LimiteMemoria := 450000;          { como no DOS }
{$ENDIF}
  Numero := 0;
  Rodados := 0;
  CasosRuins := 0;
  SoEste := 0;
  if ParamCount > 0 then Val(ParamStr(1), SoEste, Codigo);
  Assign(Log, Programa + '.LOG');
  Rewrite(Log);
  Aberto := True;
  SaidaAnterior := ExitProc;
  ExitProc := @AoSair;
  Linha('=== ' + Programa + ' ===');
end;

procedure Caso(Nome: string; P: TCaso);
var
  N, C, S: string[20];
  T: LongInt;
begin
  Inc(Numero);
  if (SoEste <> 0) and (SoEste <> Numero) then Exit;
  Str(Numero:2, N);
  Atual := N + '. ' + Nome;
  Conferencias := 0;
  Falhas := 0;
  Inc(Rodados);
  T := Tiques;               { relogio do BIOS, 18,2 por segundo }
  P;
  T := Tiques - T;
  Str(Conferencias, C);
  Str(T * 0.0549254:0:1, S);
  if Falhas = 0 then
    Linha('OK    ' + Atual + ' (' + C + ' conf., ' + S + ' s)')
  else
  begin
    Inc(CasosRuins);
    Str(Falhas, N);
    Linha('FALHA ' + Atual + ' (' + N + ' de ' + C + ')');
  end;
end;

procedure Falhou(S: string);
begin
  Inc(Falhas);
  if Falhas <= MaxFalhasPorCaso then Linha('  x ' + S);
end;

procedure Confere(Descricao: string; Ok: Boolean);
begin
  Inc(Conferencias);
  if not Ok then Falhou(Descricao);
end;

procedure ConfereInt(Descricao: string; Esperado, Obtido: LongInt);
var
  E, O: string[12];
begin
  Inc(Conferencias);
  if Esperado = Obtido then Exit;
  Str(Esperado, E);
  Str(Obtido, O);
  Falhou(Descricao + ': esperado ' + E + ', obtido ' + O);
end;

procedure ConfereTxt(Descricao, Esperado, Obtido: string);
begin
  Inc(Conferencias);
  if Esperado <> Obtido then
    Falhou(Descricao + ': esperado [' + Esperado + '], obtido [' + Obtido + ']');
end;

procedure Nota(S: string);
begin
  Linha('  . ' + S);
end;

procedure NotaTempo(S: string);
begin
{$IFNDEF FPC}
  Nota(S);
{$ENDIF}
end;

procedure Fim;
var
  R, F: string[10];
begin
  Str(Rodados, R);
  Str(CasosRuins, F);
  Linha('=== FIM: ' + R + ' casos, ' + F + ' com falha ===');
  if CasosRuins > 0 then Halt(1);
end;

begin
  Aberto := False;
end.
