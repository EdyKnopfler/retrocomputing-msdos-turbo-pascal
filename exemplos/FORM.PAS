program Form;
{$IFDEF FPC}{$MODE TP}{$PACKRECORDS 1}{$MINFPCONSTPREC 64}{$ENDIF}
{ Formulario de cliente, para experimentar a digitacao. Nao grava nada. }

uses Crt, Teclado, Campos, Formular;

var
  Teclas: TTeclado;
  F: TFormulario;
  Cpf, Cep: TCampoDigitos;
  Nome, Telefone, Endereco, Complemento, Cidade, Uf: TCampo;
  Limite: TCampoDinheiro;
  Ok: Boolean;
begin
  ClrScr;
  TextColor(White);
  Write(' Cliente (so para experimentar)');
  Teclas.Inicia;
  Cpf.Inicia('CPF.........: ', 2, 4, 11, '999.999.999-99');
  Nome.Inicia('Nome........: ', 2, 6, 50, 51);
  Telefone.Inicia('Telefone....: ', 2, 8, 16, 17);
  Endereco.Inicia('Endereco....: ', 2, 10, 60, 61);
  Complemento.Inicia('Complemento.: ', 2, 12, 40, 21);
  Cep.Inicia('CEP.........: ', 2, 14, 8, '99999-999');
  Cidade.Inicia('Cidade......: ', 2, 16, 30, 31);
  Uf.Inicia('UF: ', 50, 16, 2, 3);
  Limite.Inicia('Limite R$...: ', 2, 18);
  Cpf.Obrigatorio := True;
  Nome.Obrigatorio := True;
  GotoXY(2, 23);
  TextColor(LightGray);
  Write('Cima/Baixo campo  Esq/Dir texto  Ins sobrepoe  F10 confirma  Esc desiste');

  F.Inicia(@Teclas, 25);
  F.Inclui(@Cpf);
  F.Inclui(@Nome);
  F.Inclui(@Telefone);
  F.Inclui(@Endereco);
  F.Inclui(@Complemento);
  F.Inclui(@Cep);
  F.Inclui(@Cidade);
  F.Inclui(@Uf);
  F.Inclui(@Limite);
  Ok := F.Executa;

  ClrScr;
  if Ok then
    WriteLn('Confirmado: ', Nome.Texto, ', CPF ', Cpf.Visivel, ', limite de ',
      Limite.Centavos, ' centavos')
  else WriteLn('Desistiu.');
end.
