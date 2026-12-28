@echo off
rem Monitor do Paciente - abre a janela CERTA para amarrar o toque na tela do paciente
rem Depois: Configurar > Entrada por toque
rem Tela branca no monitor do atendente: aperta ENTER (nao toca)
rem Tela branca no monitor do paciente: toca nela com o dedo
start "" control.exe /name Microsoft.TabletPCSettings
