@echo off
chcp 65001 >nul
echo ⭐ ルーシーの Gleam 道場 (Lucy's Gleam Dojo) をビルド＆起動しています...
"%~dp0.tools\gleam\gleam.exe" run -m gleam_dojo/server
