program BrickSmash_Main;

{ BRICK SMASH - Arcade Edition
  Game pemecah balok dengan Free Pascal + unit Graph.
  Proyek mata kuliah Algoritma dan Pemrograman. }

uses
  Windows, Graph, Crt,
  BrickTypes,
  BrickGUI,
  BrickSound,
  BrickFX, BrickBG,
  BrickGameLogic,
  BrickScreens;

const
  FrameMs = 16;   { target ~60 frame per detik }

var
  PlayAgain: Boolean;
  FrameStart: LongWord;
  DevScreen: String;

{ Pewaktu multimedia: teliti sampai 1 ms. GetTickCount hanya maju tiap ~16 ms,
  sehingga frame sering menunggu dua kali lipat dan permainan melambat ke ~40 FPS. }
function timeBeginPeriod(Ms: LongWord): LongWord; stdcall; external 'winmm.dll';
function timeEndPeriod(Ms: LongWord): LongWord; stdcall; external 'winmm.dll';
function timeGetTime: LongWord; stdcall; external 'winmm.dll';

{ Parameter pengembang untuk membuka satu layar langsung (dipakai untuk screenshot/QA):
  --screen howto | gameover | victory | game (mode demo) }
procedure ReadDevArgs;
begin
  DevScreen := '';
  if (ParamCount >= 2) and (ParamStr(1) = '--screen') then DevScreen := ParamStr(2);
  DemoMode := (DevScreen = 'game') or (DevScreen = 'miss');
  DemoMiss := DevScreen = 'miss';
end;

procedure RunDevScreen;
begin
  Score := 1230; Level := 2; Lives := 2; BricksLeft := 17;
  if DevScreen = 'howto' then ShowSettingsScreen
  else if DevScreen = 'gameover' then ShowGameOverScreen
  else if DevScreen = 'victory' then ShowVictoryScreen
  else if (DevScreen = 'pause') or (DevScreen = 'banner') or (DevScreen = 'level3') or (DevScreen = 'lose') then
  begin
    InitializeGame;
    if DevScreen = 'level3' then LoadLevel(3) else LoadLevel(2);
    Score := 1230;
    DrawGame;
    if DevScreen = 'pause' then ShowPause
    else if DevScreen = 'banner' then ShowLevelBanner(1, 2)
    else if DevScreen = 'lose' then
    begin
      Delay(1200);
      BallX := ScreenWidth div 2; BallY := AtmoY - BallRadius;
      LoseAnim;
      Delay(60000);
    end
    else Delay(60000);
  end
  else Exit;
  DoneSound;
  CloseGraph;
  Halt;
end;

begin
  timeBeginPeriod(1);
  Randomize;
  gd := Detect;
  InitGraph(gd, gm, '');
  InstallCloseHandler;
  FocusWindow;
  CalcDimensions;
  InitSound;
  LoadHighScore;
  ReadDevArgs;
  RunDevScreen;

  if not DemoMode then ShowOpeningScreen;

  repeat
    InitializeGame;
    ClearDevice;
    DrawGame;
    WaitKeysReleased;
    PlayMusic('battle');

    repeat
      FrameStart := timeGetTime;

      CheckWindowAlive;
      BeginFrame;   { satu frame utuh, anti kedip }
      UpdatePaddle;
      UpdateBall;
      UpdateEffects;
      DrawPaddle;
      DrawBall;
      DrawHUD;
      EndFrame;
      CheckLevelClear;
      CheckPauseKeys;
      MusicTick;

      { tunggu sisa waktu frame supaya kecepatan stabil di semua komputer }
      while timeGetTime - FrameStart < FrameMs do Delay(1);
    until (Lives <= 0) or GameWon or QuitToMenu;
    BgActive := False;   { layar menu/game over kembali memakai latar hitam }

    if Score > HighScore then
    begin
      HighScore := Score;
      NewRecord := True;
      SaveHighScore;
    end;

    if QuitToMenu then
    begin
      ShowOpeningScreen;
      PlayAgain := True;
    end
    else
    begin
      if GameWon then
        PlayAgain := ShowVictoryScreen
      else
        PlayAgain := ShowGameOverScreen;
      if PlayAgain then StopMusic
      else
      begin
        { KE BERANDA: kembali ke menu utama (keluar aplikasi lewat menu utama) }
        ShowOpeningScreen;
        PlayAgain := True;
      end;
    end;
  until not PlayAgain;

  DoneSound;
  timeEndPeriod(1);
  CloseGraph;
end.
