@echo off
rem Compila a lojinha e instala em C:\LOJINHA. Os dados de la nao sao tocados.
c:\tp\tpc /m lojinha
if errorlevel 1 goto fim
if not exist c:\lojinha\nul md c:\lojinha
copy lojinha.exe c:\lojinha
if not exist c:\lojinha\lojinha.cfg copy lojinha.cfg c:\lojinha
echo Pronto. Para usar:  c:   cd \lojinha   lojinha
:fim
