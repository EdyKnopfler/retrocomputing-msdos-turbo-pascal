@echo off
c:\tp\tpc /m %1
if errorlevel 1 goto fim
%1 %2 %3
:fim
