@echo off
rem Same start as run.ps1: maximized, above-normal priority so other apps cannot starve the game.
start "" /D "%~dp0" /abovenormal "%~dp0VolleyballMatch.exe" --maximized
