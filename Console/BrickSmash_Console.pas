program BrickSmash_Console;
uses crt, SysUtils, Windows;

const
  FieldWidth = 44;     // Lebar area permainan (1..44)
  FieldHeight = 20;    // Tinggi area permainan (1..20)
  PaddleWidth = 7;     // Lebar Paddle (<=====>)
  NumBricks = 5;       // 5 baris brick
  MaxBricksPerLayer = 9; // 9 brick per baris

var
  BallX, BallY: integer;
  BallDX, BallDY: integer;
  PaddleX: integer;
  Key: char;
  GameRunning: boolean;
  Score: integer;
  Lives: integer;
  BricksLeft: integer;
  LastBallMoveTime: Int64;
  BallSpeedDelay: integer;
  Bricks: array[1..NumBricks, 1..MaxBricksPerLayer] of boolean;

// Prosedur Menyembunyikan Kursor Terminal Windows
procedure HideCursor;
var
  CursorInfo: CONSOLE_CURSOR_INFO;
  hOut: HANDLE;
begin
  hOut := GetStdHandle(STD_OUTPUT_HANDLE);
  GetConsoleCursorInfo(hOut, CursorInfo);
  CursorInfo.bVisible := False;
  SetConsoleCursorInfo(hOut, CursorInfo);
end;

// Menggambar Bingkai Permainan & HUD Header Diturunkan ke Baris 2
procedure DrawBorders;
var
  i: integer;
begin
  GotoXY(1, 1);
  Write('                                            ');

  // Baris 2: HUD Score, Lives & Bricks
  GotoXY(1, 2);
  TextColor(Yellow);
  Write(' SCORE: ');
  TextColor(White);
  Write(Score:4);

  TextColor(LightRed);
  Write('  LIVES: ');
  TextColor(White);
  Write(Lives:1);

  TextColor(LightCyan);
  Write('   BRICKS: ');
  TextColor(White);
  Write(BricksLeft:2);
  Write('         ');

  // Baris 3: Border Atas Arena
  TextColor(LightGray);
  GotoXY(1, 3);
  Write('+');
  for i := 2 to FieldWidth - 1 do Write('-');
  Write('+');

  // Baris 4..FieldHeight-1: Border Samping Kiri & Kanan
  for i := 4 to FieldHeight - 1 do
  begin
    GotoXY(1, i);
    Write('|');
    GotoXY(FieldWidth, i);
    Write('|');
  end;

  // Baris FieldHeight: Border Bawah Arena
  GotoXY(1, FieldHeight);
  Write('+');
  for i := 2 to FieldWidth - 1 do Write('-');
  Write('+');
end;

procedure UpdateHUD;
begin
  GotoXY(9, 2);
  TextColor(White);
  Write(Score:4);
  
  GotoXY(22, 2);
  Write(Lives:1);

  GotoXY(34, 2);
  Write(BricksLeft:2);
end;

procedure DrawPaddle;
var
  i: integer;
begin
  TextColor(LightGreen);
  GotoXY(PaddleX, FieldHeight - 1);
  Write('<');
  for i := 1 to PaddleWidth - 2 do Write('=');
  Write('>');
end;

procedure ClearPaddle;
var
  i: integer;
begin
  GotoXY(PaddleX, FieldHeight - 1);
  for i := 1 to PaddleWidth do Write(' ');
end;

procedure DrawBall;
begin
  TextColor(LightMagenta);
  GotoXY(BallX, BallY);
  Write('O');
  
  GotoXY(FieldWidth + 2, FieldHeight);
end;

// Restorasi Karakter Bola: Mengembalikan Paddle/Border jika Bola Beranjak
procedure ClearBall;
begin
  // 1. Jika posisi bola sebelumnya tepat di garis bawah (FieldHeight), kembalikan garis border (-)
  if (BallY = FieldHeight) and (BallX >= 2) and (BallX <= FieldWidth - 1) then
  begin
    TextColor(LightGray);
    GotoXY(BallX, BallY);
    Write('-');
  end
  // 2. Jika posisi bola sebelumnya di baris paddle (FieldHeight - 1)
  else if (BallY = FieldHeight - 1) then
  begin
    GotoXY(BallX, BallY);
    // Jika koordinat X bola beririsan dengan Paddle, kembalikan bagian paddle (<,=,>) agar TIDAK BOLONG!
    if (BallX >= PaddleX) and (BallX <= PaddleX + PaddleWidth - 1) then
    begin
      TextColor(LightGreen);
      if BallX = PaddleX then Write('<')
      else if BallX = PaddleX + PaddleWidth - 1 then Write('>')
      else Write('=');
    end
    else
    begin
      Write(' ');
    end;
  end
  // 3. Untuk area lapangan biasa lainnya
  else if (BallY >= 3) and (BallY < FieldHeight) and (BallX >= 2) and (BallX <= FieldWidth - 1) then
  begin
    GotoXY(BallX, BallY);
    Write(' ');
  end;
end;

procedure InitializeBricks;
var
  i, j: integer;
begin
  BricksLeft := NumBricks * MaxBricksPerLayer;
  for i := 1 to NumBricks do
    for j := 1 to MaxBricksPerLayer do
      Bricks[i, j] := True;
end;

function GetBrickColor(Row: integer): integer;
begin
  case Row of
    1: GetBrickColor := LightRed;
    2: GetBrickColor := Yellow;
    3: GetBrickColor := LightGreen;
    4: GetBrickColor := LightCyan;
    5: GetBrickColor := LightBlue;
  else
    GetBrickColor := White;
  end;
end;

procedure DrawBricks;
var
  i, j: integer;
begin
  for i := 1 to NumBricks do
  begin
    TextColor(GetBrickColor(i));
    for j := 1 to MaxBricksPerLayer do
    begin
      if Bricks[i, j] then
      begin
        GotoXY((j - 1) * 4 + 5, i + 3);
        Write('[##]');
      end;
    end;
  end;
end;

procedure ClearBrick(Row, Col: integer);
begin
  GotoXY((Col - 1) * 4 + 5, Row + 3);
  Write('    ');
end;

procedure MovePaddle(DeltaX: integer);
var
  NewX: integer;
begin
  NewX := PaddleX + DeltaX;
  if (NewX >= 2) and (NewX + PaddleWidth - 1 <= FieldWidth - 1) then
  begin
    ClearPaddle;
    PaddleX := NewX;
    DrawPaddle;
  end;
end;

procedure ResetBallAndPaddle;
begin
  ClearBall;
  ClearPaddle;
  PaddleX := (FieldWidth div 2) - (PaddleWidth div 2);

  BallX := FieldWidth div 2;
  BallY := (FieldHeight div 2) + 1;

  if Random(2) = 0 then BallDX := -1 else BallDX := 1;
  if Random(2) = 0 then BallDY := -1 else BallDY := 1;

  DrawPaddle;
  DrawBall;
end;

procedure MoveBall;
var
  BrickRow, BrickCol: integer;
begin
  ClearBall;

  BallX := BallX + BallDX;
  BallY := BallY + BallDY;

  // Pantulan Dinding Kiri & Kanan
  if BallX <= 2 then
  begin
    BallX := 2;
    BallDX := -BallDX;
  end;

  if BallX >= FieldWidth - 1 then
  begin
    BallX := FieldWidth - 1;
    BallDX := -BallDX;
  end;

  // Pantulan Dinding Atas
  if BallY <= 4 then
  begin
    BallY := 4;
    BallDY := -BallDY;
  end;

  // Pantulan Paddle Dinamis
  if (BallY = FieldHeight - 1) and (BallX >= PaddleX) and (BallX <= PaddleX + PaddleWidth - 1) then
  begin
    BallDY := -1;
    BallY := FieldHeight - 2;

    if BallX < PaddleX + 2 then
      BallDX := -1 - Random(2)
    else if BallX > PaddleX + PaddleWidth - 3 then
      BallDX := 1 + Random(2)
    else
    begin
      case Random(3) of
        0: BallDX := -1;
        1: BallDX := 0;
        2: BallDX := 1;
      end;
    end;
  end;

  // Deteksi Tabrakan Balok
  if (BallY >= 4) and (BallY <= NumBricks + 3) then
  begin
    BrickRow := BallY - 3;
    BrickCol := ((BallX - 5) div 4) + 1;

    if (BrickCol >= 1) and (BrickCol <= MaxBricksPerLayer) and (BrickRow >= 1) and (BrickRow <= NumBricks) then
    begin
      if Bricks[BrickRow, BrickCol] then
      begin
        Bricks[BrickRow, BrickCol] := False;
        ClearBrick(BrickRow, BrickCol);
        BallDY := -BallDY;
        
        if Random(10) < 3 then
        begin
          if Random(2) = 0 then
            BallDX := -1
          else
            BallDX := 1;
        end;

        Dec(BricksLeft);
        Score := Score + (6 - BrickRow) * 10;
        UpdateHUD;

        if BricksLeft <= 0 then
        begin
          GameRunning := False;
          Exit;
        end;
      end;
    end;
  end;

  // Deteksi Bola Jatuh Tepat Menghantam Garis Bawah
  if BallY >= FieldHeight then
  begin
    BallY := FieldHeight;
    DrawBall;
    Dec(Lives);
    UpdateHUD;

    if Lives <= 0 then
    begin
      Delay(700);
      GameRunning := False;
      Exit;
    end
    else
    begin
      Delay(700);
      ResetBallAndPaddle;
      Exit;
    end;
  end;

  DrawBall;
end;

procedure HandleInput;
var
  Ch: char;
begin
  while KeyPressed do
  begin
    Ch := ReadKey;
    if (Ch = 'a') or (Ch = 'A') then MovePaddle(-2)
    else if (Ch = 'd') or (Ch = 'D') then MovePaddle(2)
    else if Ch = #0 then
    begin
      Ch := ReadKey;
      if Ch = #75 then MovePaddle(-2)
      else if Ch = #77 then MovePaddle(2);
    end
    else if Ch = #27 then
    begin
      GameRunning := False;
    end;
  end;
end;

procedure DisplayExitScreen;
begin
  ClrScr;
  TextColor(Cyan);
  GotoXY(7, 6); Write('+==============================+');
  GotoXY(7, 7); Write('|                              |');

  GotoXY(7, 8); Write('|      ');
  TextColor(LightCyan);
  Write('Terima kasih sudah');
  TextColor(Cyan);
  Write('      |');

  GotoXY(7, 9); Write('|     bermain ');
  TextColor(Yellow);
  Write('BRICK SMASH!');
  TextColor(Cyan);
  Write('     |');

  GotoXY(7, 10); Write('|                              |');

  GotoXY(7, 11); Write('|         ');
  TextColor(LightGreen);
  Write('Sampai jumpa!');
  TextColor(Cyan);
  Write('        |');

  GotoXY(7, 12); Write('|                              |');
  GotoXY(7, 13); Write('+==============================+');

  GotoXY(FieldWidth + 2, FieldHeight);
  Delay(2500);
  ClrScr;
  Halt;
end;

procedure DisplayStartScreen;
var
  Blink: boolean;
  i: integer;
begin
  ClrScr;
  Blink := True;

  repeat
    TextColor(Cyan);
    GotoXY(1, 2); Write('+==========================================+');
    for i := 3 to 18 do
    begin
      GotoXY(1, i); Write('|');
      GotoXY(44, i); Write('|');
    end;
    GotoXY(1, 19); Write('+==========================================+');

    TextColor(Yellow);
    GotoXY(8, 4); Write(' ___   ___   ___   ___   ___ ');
    GotoXY(8, 5); Write('| _ ) | _ \ |_ _| / __| |  / ');
    GotoXY(8, 6); Write('| _ \ |   /  | |  | (__ | <  ');
    GotoXY(8, 7); Write('|___/ |_|_\ |___| \___| |__\ ');

    TextColor(LightRed);
    GotoXY(6, 9);  Write(' ___   __  __    _    ___   _  _ ');
    GotoXY(6, 10); Write('/ __| |  \/  |  / \  / __| | || |');
    GotoXY(6, 11); Write('\__ \ | |\/| | / _ \ \__ \ | __ |');
    GotoXY(6, 12); Write('|___/ |_|  |_|/_/ \_\|___/ |_||_|');

    TextColor(DarkGray);
    GotoXY(3, 13); Write('----------------------------------------');

    TextColor(LightCyan);
    GotoXY(5, 14); Write('[ KONTROL ]   A/D   atau   PANAH <- ->');

    if Blink then
    begin
      TextColor(Yellow);
      GotoXY(7, 16); Write('>> PRESS [ Y ] TO START GAME <<');
    end
    else
    begin
      TextColor(White);
      GotoXY(7, 16); Write('   PRESS [ Y ] TO START GAME   ');
    end;

    TextColor(LightGray);
    GotoXY(11, 17); Write('Tekan [ N ] untuk Keluar');

    GotoXY(FieldWidth + 2, FieldHeight);

    Delay(350);
    Blink := not Blink;

    if KeyPressed then
    begin
      Key := UpCase(ReadKey);
      if Key = 'N' then
      begin
        DisplayExitScreen;
      end;
      if Key = 'Y' then Exit;
    end;
  until False;
end;

function DisplayGameOverScreen: boolean;
var
  Blink: boolean;
  i: integer;
  Ch: char;
begin
  ClrScr;
  Blink := True;

  repeat
    TextColor(Cyan);
    GotoXY(1, 3); Write('+==========================================+');
    for i := 4 to 15 do
    begin
      GotoXY(1, i); Write('|');
      GotoXY(44, i); Write('|');
    end;
    GotoXY(1, 16); Write('+==========================================+');

    TextColor(LightRed);
    GotoXY(14, 5); Write('G A M E  O V E R !');

    TextColor(DarkGray);
    GotoXY(4, 6); Write('--------------------------------------');

    TextColor(Yellow);
    GotoXY(11, 8); Write('SKOR AKHIR    : ');
    TextColor(White);
    Write(Score:6);

    TextColor(LightCyan);
    GotoXY(11, 9); Write('BALOK TERSISA : ');
    TextColor(White);
    Write(BricksLeft:6);

    TextColor(DarkGray);
    GotoXY(4, 11); Write('--------------------------------------');

    if Blink then
    begin
      TextColor(Yellow);
      GotoXY(7, 13); Write('>> PRESS [ Y ] TO PLAY AGAIN <<');
    end
    else
    begin
      TextColor(White);
      GotoXY(7, 13); Write('   PRESS [ Y ] TO PLAY AGAIN   ');
    end;

    TextColor(LightGray);
    GotoXY(10, 14); Write('Tekan [ N ] untuk Keluar');

    GotoXY(FieldWidth + 2, FieldHeight);

    Delay(350);
    Blink := not Blink;

    if KeyPressed then
    begin
      Ch := UpCase(ReadKey);
      if Ch = 'Y' then
      begin
        DisplayGameOverScreen := True;
        Exit;
      end;
      if Ch = 'N' then
      begin
        DisplayGameOverScreen := False;
        Exit;
      end;
    end;
  until False;
end;

function DisplayVictoryScreen: boolean;
var
  Blink: boolean;
  i: integer;
  Ch: char;
begin
  ClrScr;
  Blink := True;

  repeat
    TextColor(Cyan);
    GotoXY(1, 3); Write('+==========================================+');
    for i := 4 to 15 do
    begin
      GotoXY(1, i); Write('|');
      GotoXY(44, i); Write('|');
    end;
    GotoXY(1, 16); Write('+==========================================+');

    TextColor(LightGreen);
    GotoXY(13, 5); Write('V I C T O R Y ! ! !');

    TextColor(DarkGray);
    GotoXY(4, 6); Write('--------------------------------------');

    TextColor(Yellow);
    GotoXY(11, 8); Write('SKOR AKHIR    : ');
    TextColor(White);
    Write(Score:6);

    TextColor(LightCyan);
    GotoXY(11, 9); Write('STATUS        : ');
    TextColor(LightGreen);
    Write('SEMUA BALOK HANCUR!');

    TextColor(DarkGray);
    GotoXY(4, 11); Write('--------------------------------------');

    if Blink then
    begin
      TextColor(Yellow);
      GotoXY(7, 13); Write('>> PRESS [ Y ] TO PLAY AGAIN <<');
    end
    else
    begin
      TextColor(White);
      GotoXY(7, 13); Write('   PRESS [ Y ] TO START GAME   ');
    end;

    TextColor(LightGray);
    GotoXY(10, 14); Write('Tekan [ N ] untuk Keluar');

    GotoXY(FieldWidth + 2, FieldHeight);

    Delay(350);
    Blink := not Blink;

    if KeyPressed then
    begin
      Ch := UpCase(ReadKey);
      if Ch = 'Y' then
      begin
        DisplayVictoryScreen := True;
        Exit;
      end;
      if Ch = 'N' then
      begin
        DisplayVictoryScreen := False;
        Exit;
      end;
    end;
  until False;
end;

// Main Program Loop
var
  PlayAgain: boolean;
begin
  HideCursor;
  DisplayStartScreen;

  repeat
    ClrScr;
    Randomize;

    Score := 0;
    Lives := 3;
    BallSpeedDelay := 170; // Kecepatan bola yang lebih santai & nyaman (170ms / ~5.8 langkah per detik)

    InitializeBricks;
    DrawBorders;
    
    PaddleX := (FieldWidth div 2) - (PaddleWidth div 2);

    BallX := FieldWidth div 2;
    BallY := (FieldHeight div 2) + 1;

    if Random(2) = 0 then BallDX := -1 else BallDX := 1;
    if Random(2) = 0 then BallDY := -1 else BallDY := 1;

    DrawPaddle;
    DrawBall;
    DrawBricks;

    GameRunning := True;
    LastBallMoveTime := GetTickCount64;

    while GameRunning do
    begin
      HandleInput;

      if GetTickCount64 - LastBallMoveTime >= BallSpeedDelay then
      begin
        MoveBall;
        LastBallMoveTime := GetTickCount64;
      end;

      Delay(15);
    end;

    if BricksLeft <= 0 then
      PlayAgain := DisplayVictoryScreen
    else
      PlayAgain := DisplayGameOverScreen;

  until not PlayAgain;

  DisplayExitScreen;
end.
