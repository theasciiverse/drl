{ The av start program for Windows, drl.exe at the top of the archive: what
  asciiverse/drl does on Linux and macOS. DRL reads its files from the
  current folder, so this changes into lib\ and runs the game there in its
  console mode without sound, with settings, saves, scores and morgue
  files in the player's own folder, %APPDATA%\drl. The console is switched
  to code page 437 for DRL's line drawing while the game runs, as
  upstream's drl_console.bat does.
    fpc -O2 -oasciiverse\drl.exe asciiverse\launcher.pas }
program launcher;

{$mode objfpc}{$H+}

uses SysUtils, Windows;

var
  Dir, Data : AnsiString;
  Params    : array of AnsiString;
  OldCP, i  : Integer;
begin
  Dir  := ExtractFilePath( ParamStr( 0 ) ) + 'lib';
  Data := SysUtils.GetEnvironmentVariable( 'APPDATA' ) + '\drl';
  ForceDirectories( Data );
  SetCurrentDir( Dir );

  SetLength( Params, 4 + ParamCount );
  Params[0] := '--console';
  Params[1] := '--no-sound';
  Params[2] := '--write-path=' + Data;
  Params[3] := '--score-path=' + Data;
  for i := 1 to ParamCount do
    Params[3 + i] := ParamStr( i );

  OldCP := GetConsoleOutputCP;
  SetConsoleOutputCP( 437 );
  try
    ExitCode := ExecuteProcess( Dir + '\drl.exe', Params, [] );
  except
    on E : Exception do
    begin
      WriteLn( StdErr, 'drl: ', E.Message );
      ExitCode := 1;
    end;
  end;
  SetConsoleOutputCP( OldCP );
end.
