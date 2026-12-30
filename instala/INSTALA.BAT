@echo off
rem Compila a lojinha e instala em C:\LOJINHA. Nao mexe nos cadastros.
c:\tp\tpc /m lojinha
if errorlevel 1 goto fim
c:\tp\tpc /m semeia
if errorlevel 1 goto fim
if not exist c:\lojinha\nul md c:\lojinha
copy lojinha.exe c:\lojinha
copy semeia.exe c:\lojinha
if not exist c:\lojinha\lojinha.cfg copy lojinha.cfg c:\lojinha
rem A primeira versao guardava os cadastros junto do programa: copia para a
rem pasta nova, se la ainda nao houver nada
if not exist c:\lojinha\cliente.dat goto pronto
if exist c:\lojdados\cliente.dat goto pronto
if not exist c:\lojdados\nul md c:\lojdados
copy c:\lojinha\cliente.* c:\lojdados
copy c:\lojinha\produto.* c:\lojdados
:pronto
echo Pronto. Para usar:  c:\lojinha\lojinha
:fim
