unit BrickGameLogic;

{ Logika permainan: level, fisika bola, tabrakan, paddle, dan penggambaran arena. }

interface

uses Windows, Graph, Crt, SysUtils, BrickTypes, BrickGUI, BrickSound, BrickFX, BrickBG;

var
  GameWon: Boolean;
  NewRecord: Boolean;

procedure InitializeGame;
procedure LoadLevel(N: Integer);
procedure ResetBall;
procedure DrawBricks;
procedure DrawPaddle;
procedure DrawBall;
procedure DrawHUD;
procedure UpdateBall;
procedure UpdatePaddle;
procedure DrawGame;
procedure CheckPauseKeys;
procedure CheckLevelClear;
procedure UpdatePowerups;
procedure UpdateEffects;
procedure DrawBrickAt(Bx, By, Bw, Bh, Kind, Row: Integer);
procedure DrawCapsuleAt(X, Y, Kind: Integer);
procedure LoseAnim;
procedure ShowPause;
procedure ShowLevelBanner(Done, Next: Integer);

implementation

const
  MaxCaps = 4;
  PwWide = 1;
  PwLife = 2;
  PwSlow = 3;
  PwMulti = 4;

type
  TCapsule = record
    X, Y, OldY, OldX, Kind, T, BaseX: Integer;
    Active: Boolean;
  end;

var
  DemoLaunchAt: QWord = 0;
  HintFull: Boolean = True;   { panel lengkap hanya untuk peluncuran pertama tiap permainan }
  DemoSplit: Boolean = False;
  FX, FY, VX, VY, Spd: Double;
  Rally, PadVel, PrevPaddleX: Integer;
  LastMouseX: Integer;
  Combo: Integer;
  BasePaddleW: Integer;
  WideUntil, SlowUntil: QWord;
  Caps: array[1..MaxCaps] of TCapsule;


function ComboMult: Integer;
begin
  ComboMult := 1 + Combo div 3;
  if ComboMult > 5 then ComboMult := 5;
end;

{ ---------- Level ---------- }

const
  { formasi balok: '.' kosong, '1' biasa, '2' keras, '3' baja }
  LevelMap: array[1..3, 1..BrickRows] of String[BrickCols] = (
    ('..111111..',      { 1: planet }
     '.11111111.',
     '1111111111',
     '1111111111',
     '.11111111.',
     '..111111..'),
    ('..1....1..',      { 2: alien invader }
     '...1..1...',
     '..222222..',
     '.21122112.',
     '1111111111',
     '1.1....1.1'),
    ('2222222222',      { 3: benteng }
     '2111111112',
     '2133..3312',
     '2111111112',
     '1111111111',
     '3.111111.3'));

procedure LoadLevel(N: Integer);
var
  i, j: Integer;
begin
  InitBackground;   { latar baru: kawah level sebelumnya hilang }
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      Bricks[i, j] := Ord(LevelMap[N, i][j]) - Ord('0');
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      if Bricks[i, j] < 0 then Bricks[i, j] := 0;

  BricksLeft := 0;
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      if (Bricks[i, j] = 1) or (Bricks[i, j] = 2) then Inc(BricksLeft);

  Level := N;
  BallSpeed := 4 + N;
  Combo := 0;
  WideUntil := 0;
  SlowUntil := 0;
  PaddleWidth := BasePaddleW;
  for i := 1 to MaxCaps do Caps[i].Active := False;
  if DemoMode then
  begin
    DemoLaunchAt := GetTickCount64 + 3000;
    WideUntil := GetTickCount64 + 12000;
    SlowUntil := GetTickCount64 + 6000;
    PaddleWidth := BasePaddleW * 3 div 2;
  end;
  ClearParticles;
  ResetBall;
  HudDirty := True;
end;

procedure InitializeGame;
begin
  CalcDimensions;
  PaddleX := (ScreenWidth div 2) - (PaddleWidth div 2);
  InitBackground;
  HintFull := True;
  PaddleY := ScreenHeight - 100;
  OldPaddleX := PaddleX;
  LastMouseX := -1;
  BasePaddleW := PaddleWidth;
  ParticleMinY := HudH + 2;
  ParticleMaxY := ScreenHeight - 2;
  ParticleRespectBricks := True;

  Lives := MaxLives;
  Score := 0;
  GameWon := False;
  NewRecord := False;
  QuitToMenu := False;
  LoadLevel(1);
end;

{ Bola kembali menempel di tengah paddle, menunggu diluncurkan. }
procedure ClearExtras; forward;

procedure ResetBall;
begin
  BallLaunched := False;
  BallX := PaddleX + PaddleWidth div 2;
  BallY := PaddleY - BallRadius - 2;
  OldBallX := BallX;
  OldBallY := BallY;
  BallDX := 0;
  BallDY := 0;
  Spd := 0; VX := 0; VY := -1;
  FX := BallX; FY := BallY;
  ClearExtras;
end;

{ ---------- Gambar ---------- }

{ dither 50% cepat: garis putus-putus selang-seling (pola papan catur) }
procedure DitherBar(L, T, R, B, Col: Integer);
var
  y: Integer;
begin
  SetColor(Col);
  for y := T to B do
  begin
    if Odd(y) then SetLineStyle(UserBitLn, $5555, NormWidth)
    else SetLineStyle(UserBitLn, $AAAA, NormWidth);
    Line(L, y, R, y);
  end;
  SetLineStyle(SolidLn, 0, NormWidth);
end;

procedure BrickRect(i, j: Integer; var Bx, By, Bw, Bh: Integer);
begin
  Bw := BrickWidth - 6;
  Bh := BrickHeight - 6;
  Bx := BrickLeftX + (j - 1) * BrickWidth + 3;
  By := (i - 1) * BrickHeight + BrickTopY;
end;

{ Gambar satu balok di posisi bebas. Kind: 1 biasa, 2 keras, 3 baja. Row = baris warna. }
procedure DrawBrickAt(Bx, By, Bw, Bh, Kind, Row: Integer);
var
  i: Integer;
begin
  i := Row;
  RestoreBG(Bx, By, Bx + Bw, By + Bh);

  case Kind of
    1, 2:
      begin
        { kaca energi: isian gelap ber-dither, tepi neon, kilau atas }
        SetFillStyle(SolidFill, GetBrickDark(i));
        Bar(Bx, By, Bx + Bw, By + Bh);
        DitherBar(Bx + 2, By + Bh div 2, Bx + Bw - 2, By + Bh - 2, GetBrickColor(i));
        SetColor(GetBrickColor(i));
        Rectangle(Bx, By, Bx + Bw, By + Bh);
        SetColor(White);
        Line(Bx + 3, By + 2, Bx + Bw - 3, By + 2);
        PutPixel(Bx + 1, By + 1, White);
        if Kind = 2 then
        begin
          { balok keras: inti berlapis dengan bingkai putih }
          SetColor(White);
          Rectangle(Bx + 2, By + 2, Bx + Bw - 2, By + Bh - 2);
          SetFillStyle(SolidFill, GetBrickColor(i));
          Bar(Bx + Bw div 2 - 10, By + Bh div 2 - 3, Bx + Bw div 2 + 10, By + Bh div 2 + 3);
          SetColor(White);
          Line(Bx + Bw div 2 - 10, By + Bh div 2 - 3, Bx + Bw div 2 + 10, By + Bh div 2 - 3);
        end;
      end;
    3:
      begin
        { balok baja: abu-abu dengan paku keling }
        SetFillStyle(SolidFill, LightGray);
        Bar(Bx, By, Bx + Bw, By + Bh);
        SetColor(White);
        Line(Bx, By, Bx + Bw, By);
        Line(Bx, By, Bx, By + Bh);
        SetColor(DarkGray);
        Line(Bx + 1, By + Bh, Bx + Bw, By + Bh);
        Line(Bx + Bw, By + 1, Bx + Bw, By + Bh);
        PutPixel(Bx + 4, By + 4, DarkGray);
        PutPixel(Bx + Bw - 4, By + 4, DarkGray);
        PutPixel(Bx + 4, By + Bh - 4, DarkGray);
        PutPixel(Bx + Bw - 4, By + Bh - 4, DarkGray);
      end;
  end;
end;

procedure DrawOneBrick(i, j: Integer);
var
  Bx, By, Bw, Bh: Integer;
begin
  BrickRect(i, j, Bx, By, Bw, Bh);
  DrawBrickAt(Bx, By, Bw, Bh, Bricks[i, j], i);
end;

procedure DrawBricks;
var
  i, j: Integer;
begin
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      if Bricks[i, j] > 0 then DrawOneBrick(i, j);
end;

{ Gambar ulang balok yang terkena lingkaran penghapus bola. }
procedure RepairBricksNear(Cx, Cy, R: Integer);
var
  i, j, Bx, By, Bw, Bh: Integer;
begin
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      if Bricks[i, j] > 0 then
      begin
        BrickRect(i, j, Bx, By, Bw, Bh);
        if (Cx + R >= Bx) and (Cx - R <= Bx + Bw) and
           (Cy + R >= By) and (Cy - R <= By + Bh) then
          DrawOneBrick(i, j);
      end;
end;

{ Paddle bergaya kapal: lambung abu-abu, inti energi cyan, api pendorong berkedip. }
procedure DrawPaddle;
var
  x, y, w, h, r, k, fx, fl: Integer;
  Tri: array[1..3] of PointType;
begin
  x := PaddleX; y := PaddleY; w := PaddleWidth; h := PaddleHeight; r := h div 2;
  { bersihkan jalur paddle (latar dipulihkan, bukan dicat hitam) }
  if OldPaddleX <> PaddleX then
  begin
    RestoreBG(0, y - 4, ScreenWidth - 1, y + h + 12);
    OldPaddleX := PaddleX;
  end
  else
    RestoreBG(x - 2, y + h + 1, x + w + 2, y + h + 12);   { area api saja }

  { lambung }
  SetFillStyle(SolidFill, DarkGray);
  SetColor(DarkGray);
  FillEllipse(x + r, y + r, r, r);
  FillEllipse(x + w - r, y + r, r, r);
  Bar(x + r, y, x + w - r, y + h);
  { pelat atas }
  SetFillStyle(SolidFill, LightGray);
  Bar(x + r, y + 1, x + w - r, y + h div 3);
  SetColor(White);
  Line(x + r, y, x + w - r, y);
  { inti energi }
  SetFillStyle(SolidFill, LightCyan);
  Bar(x + w div 5, y + h * 45 div 100, x + w - w div 5, y + h * 72 div 100);
  SetColor(White);
  Line(x + w div 5 + 4, y + h * 55 div 100, x + w - w div 5 - 4, y + h * 55 div 100);
  { lampu ujung }
  SetFillStyle(SolidFill, LightBlue);
  SetColor(LightBlue);
  FillEllipse(x + r, y + r, r div 2, r div 2);
  FillEllipse(x + w - r, y + r, r div 2, r div 2);

  { api pendorong }
  fl := 5 + (GetTickCount64 div 60) mod 2 * 4;
  for k := 1 to 3 do
  begin
    fx := x + w * k div 4;
    Tri[1].x := fx - 5; Tri[1].y := y + h + 1;
    Tri[2].x := fx + 5; Tri[2].y := y + h + 1;
    Tri[3].x := fx;     Tri[3].y := y + h + 1 + fl;
    SetFillStyle(SolidFill, LightCyan);
    SetColor(LightCyan);
    FillPoly(3, Tri);
    PutPixel(fx, y + h + 2, White);
  end;
end;

procedure RedrawCapsNear(L, T, R, B: Integer); forward;

var
  TrailX, TrailY: array[1..3] of Integer;

type
  TBallState = record
    FX, FY, VX, VY: Double;
    BX, BY, OX, OY: Integer;
    TX, TY: array[1..3] of Integer;
    Active: Boolean;
  end;

const
  MaxExtra = 2;

var
  Extra: array[1..MaxExtra] of TBallState;

{ tukar status bola aktif (variabel global) dengan salinan }
procedure StoreBall(var B: TBallState);
begin
  B.FX := FX; B.FY := FY; B.VX := VX; B.VY := VY;
  B.BX := BallX; B.BY := BallY; B.OX := OldBallX; B.OY := OldBallY;
  B.TX := TrailX; B.TY := TrailY;
end;

procedure LoadBall(const B: TBallState);
begin
  FX := B.FX; FY := B.FY; VX := B.VX; VY := B.VY;
  BallX := B.BX; BallY := B.BY; OldBallX := B.OX; OldBallY := B.OY;
  TrailX := B.TX; TrailY := B.TY;
end;

function ExtraCount: Integer;
var
  k, n: Integer;
begin
  n := 0;
  for k := 1 to MaxExtra do if Extra[k].Active then Inc(n);
  ExtraCount := n;
end;

procedure ClearExtras;
var
  k: Integer;
begin
  for k := 1 to MaxExtra do Extra[k].Active := False;
end;

{ belah bola aktif menjadi 3: dua bola baru dengan arah diputar +-28 derajat }
procedure SplitBall;
var
  Main: TBallState;
  k, n: Integer;
  a, c, sn: Double;
begin
  if not BallLaunched then Exit;
  StoreBall(Main);
  n := 0;
  for k := 1 to MaxExtra do
    if not Extra[k].Active then
    begin
      Inc(n);
      if n = 1 then a := 28 * Pi / 180 else a := -28 * Pi / 180;
      c := Cos(a); sn := Sin(a);
      Extra[k] := Main;
      Extra[k].VX := Main.VX * c - Main.VY * sn;
      Extra[k].VY := Main.VX * sn + Main.VY * c;
      if Abs(Extra[k].VY) < 0.34 then
        if Extra[k].VY < 0 then Extra[k].VY := -0.5 else Extra[k].VY := 0.5;
      Extra[k].Active := True;
    end;
  SpawnBurst(BallX, BallY, Yellow, 16, 3);
  HudDirty := True;
end;

{ hapus bola & jejak lama: pulihkan latar lalu tambal balok/paddle/kapsul di sekitarnya }
procedure EraseBallGfx;
var
  L, T, R, B, k, rr: Integer;
begin
  rr := BallRadius + 3;
  L := OldBallX; R := OldBallX; T := OldBallY; B := OldBallY;
  for k := 1 to 3 do
  begin
    if TrailX[k] < L then L := TrailX[k];
    if TrailX[k] > R then R := TrailX[k];
    if TrailY[k] < T then T := TrailY[k];
    if TrailY[k] > B then B := TrailY[k];
  end;
  if T - rr <= HudH then T := HudH + 1 + rr;
  RestoreBG(L - rr, T - rr, R + rr, B + rr);
  RepairBricksNear((L + R) div 2, (T + B) div 2, (R - L) div 2 + (B - T) div 2 + rr);
  if B + rr >= PaddleY - 4 then
  begin
    OldPaddleX := -1;
    DrawPaddle;
  end;
  RedrawCapsNear(L - rr, T - rr, R + rr, B + rr);
end;

{ gambar orb + jejak pada posisi sekarang (bola aktif di variabel global) }
procedure PaintBallGfx;
var
  k: Integer;
begin
  for k := 3 downto 2 do
  begin
    TrailX[k] := TrailX[k - 1];
    TrailY[k] := TrailY[k - 1];
  end;
  TrailX[1] := OldBallX; TrailY[1] := OldBallY;

  if BallLaunched then
  begin
    SetFillStyle(SolidFill, Blue);
    SetColor(Blue);
    FillEllipse(TrailX[3], TrailY[3], BallRadius div 3, BallRadius div 3);
    SetFillStyle(SolidFill, Cyan);
    SetColor(Cyan);
    FillEllipse(TrailX[2], TrailY[2], BallRadius div 2, BallRadius div 2);
    FillEllipse(TrailX[1], TrailY[1], BallRadius * 2 div 3, BallRadius * 2 div 3);
  end;

  SetFillStyle(SolidFill, LightCyan);
  SetColor(LightCyan);
  FillEllipse(BallX, BallY, BallRadius, BallRadius);
  SetFillStyle(SolidFill, White);
  SetColor(White);
  FillEllipse(BallX - 1, BallY - 1, BallRadius * 2 div 3, BallRadius * 2 div 3);
  SetColor(Cyan);
  Circle(BallX, BallY, BallRadius);

  OldBallX := BallX;
  OldBallY := BallY;
end;

{ Semua bola: hapus semuanya dulu, baru gambar semuanya (bola tidak saling menghapus). }
procedure DrawBall;
var
  Main: TBallState;
  k: Integer;
begin
  EraseBallGfx;
  StoreBall(Main);
  for k := 1 to MaxExtra do
    if Extra[k].Active then
    begin
      LoadBall(Extra[k]); EraseBallGfx; StoreBall(Extra[k]);
    end;
  LoadBall(Main);
  PaintBallGfx;
  StoreBall(Main);
  for k := 1 to MaxExtra do
    if Extra[k].Active then
    begin
      LoadBall(Extra[k]); PaintBallGfx; StoreBall(Extra[k]);
    end;
  LoadBall(Main);
end;

var
  HintShown: Boolean = False;
  HintPulse: QWord = 0;
  HintOn: Boolean = False;
  SkillTick: QWord = 0;
  DryRun: Boolean = False;   { True = hanya mengukur lebar, tidak menggambar }

{ keycap kecil: kotak bertepi dengan label }
function Cap(x, y: Integer; Lbl: String; Col: Integer): Integer;
var
  w: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, 1);
  w := TextWidth(Lbl) + 14;
  Cap := w;
  if DryRun then Exit;
  SetFillStyle(SolidFill, Black);
  Bar(x, y, x + w, y + 18);
  SetColor(Col);
  Rectangle(x, y, x + w, y + 18);
  Line(x + 1, y + 19, x + w + 1, y + 19);
  Line(x + w + 1, y + 1, x + w + 1, y + 19);
  SetColor(White);
  OutTextXY(x + 7, y + 6, Lbl);
  Cap := w;
end;

function Lbl(x, y: Integer; T: String): Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, 1);
  Lbl := TextWidth(T);
  if DryRun then Exit;
  SetColor(LightGray);
  OutTextXY(x, y + 6, T);
end;

{ lebar baris panel (diukur tanpa menggambar) agar bisa ditengahkan presisi }
function RowW(Row, c: Integer): Integer;
var
  x: Integer;
begin
  DryRun := True;
  x := 0;
  if Row = 1 then
  begin
    x := x + Cap(x, 0, 'SPASI', c) + 10;
    x := x + Lbl(x, 0, 'atau') + 10;
    x := x + Cap(x, 0, 'KLIK', c) + 10;
    x := x + Lbl(x, 0, 'untuk meluncurkan bola');
  end
  else
  begin
    x := x + Cap(x, 0, 'A', c) + 4;
    x := x + Cap(x, 0, 'D', c) + 8;
    x := x + Lbl(x, 0, 'gerak') + 22;
    x := x + Cap(x, 0, 'P', c) + 8;
    x := x + Lbl(x, 0, 'jeda') + 22;
    x := x + Cap(x, 0, 'M', c) + 8;
    x := x + Lbl(x, 0, 'suara') + 22;
    x := x + Cap(x, 0, 'ESC', c) + 8;
    x := x + Lbl(x, 0, 'menu');
  end;
  DryRun := False;
  RowW := x;
end;

{ Panel peluncuran di tengah arena; keycap utama berdenyut. }
procedure DrawHint;
var
  y, L, R, x, c, pw: Integer;
begin
  pw := 520;
  L := (ScreenWidth - pw) div 2; R := L + pw;
  y := PaddleY - 170;
  if not BallLaunched then
  begin
    if HintShown and (GetTickCount64 < HintPulse) then Exit;
    HintPulse := GetTickCount64 + 450;
    HintOn := not HintOn;
    HintShown := True;
    if not HintFull then
    begin
      { versi ringkas: satu baris berkedip }
      RestoreBG(L, y + 30, R, y + 54);
      if HintOn then CenterText(y + 36, 'SPASI  /  KLIK   untuk meluncur', LightCyan, 1)
      else CenterText(y + 36, 'SPASI  /  KLIK   untuk meluncur', Cyan, 1);
      Exit;
    end;
    SetFillStyle(SolidFill, Black);
    Bar(L, y, R, y + 96);
    SetColor(DarkGray);
    Rectangle(L, y, R, y + 96);
    SetColor(Cyan);
    Line(L, y, L + 18, y); Line(L, y, L, y + 18);
    Line(R, y, R - 18, y); Line(R, y, R, y + 18);
    Line(L, y + 96, L + 18, y + 96); Line(L, y + 96, L, y + 78);
    Line(R, y + 96, R - 18, y + 96); Line(R, y + 96, R, y + 78);
    CenterText(y + 12, 'SIAP MELUNCUR', Cyan, 1);
    { baris utama }
    if HintOn then c := LightCyan else c := Cyan;
    x := ScreenWidth div 2 - RowW(1, c) div 2;
    x := x + Cap(x, y + 32, 'SPASI', c) + 10;
    x := x + Lbl(x, y + 32, 'atau') + 10;
    x := x + Cap(x, y + 32, 'KLIK', c) + 10;
    Lbl(x, y + 32, 'untuk meluncurkan bola');
    { baris kontrol }
    x := ScreenWidth div 2 - RowW(2, c) div 2;
    x := x + Cap(x, y + 64, 'A', DarkGray) + 4;
    x := x + Cap(x, y + 64, 'D', DarkGray) + 8;
    x := x + Lbl(x, y + 64, 'gerak') + 22;
    x := x + Cap(x, y + 64, 'P', DarkGray) + 8;
    x := x + Lbl(x, y + 64, 'jeda') + 22;
    x := x + Cap(x, y + 64, 'M', DarkGray) + 8;
    x := x + Lbl(x, y + 64, 'suara') + 22;
    x := x + Cap(x, y + 64, 'ESC', DarkGray) + 8;
    Lbl(x, y + 64, 'menu');
  end
  else if HintShown then
  begin
    RestoreBG(L, y, R + 2, y + 98);
    HintShown := False;
    HintFull := False;
  end;
end;

{ Lencana skill aktif di HUD: nama, sisa detik, bar waktu yang menyusut. }
procedure DrawSkillBadge(x, y: Integer; Name: String; Col, Dk: Integer; Until_: QWord; Total: Integer);
var
  left, w, bw: Integer;
  ms: Int64;
begin
  w := 180;
  ms := Int64(Until_) - Int64(GetTickCount64);
  if ms < 0 then ms := 0;
  SetFillStyle(SolidFill, Black);
  Bar(x, y, x + w, y + 24);
  SetColor(Dk);
  Rectangle(x, y, x + w, y + 24);
  { ikon kapsul mini }
  SetFillStyle(SolidFill, Col);
  SetColor(Col);
  FillEllipse(x + 12, y + 9, 4, 4);
  FillEllipse(x + 22, y + 9, 4, 4);
  Bar(x + 12, y + 5, x + 22, y + 13);
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(White);
  OutTextXY(x + 34, y + 6, Name);
  { detik, berkedip merah saat < 3 detik }
  if (ms < 3000) and ((ms div 250) mod 2 = 0) then SetColor(LightRed) else SetColor(Col);
  OutTextXY(x + w - 10 - TextWidth(IntToStr(ms div 1000 + 1) + 's'), y + 6, IntToStr(ms div 1000 + 1) + 's');
  { bar waktu }
  bw := Round((w - 12) * ms / Total);
  SetFillStyle(SolidFill, DarkGray);
  Bar(x + 6, y + 18, x + w - 6, y + 20);
  if bw > 0 then
  begin
    SetFillStyle(SolidFill, Col);
    Bar(x + 6, y + 18, x + 6 + bw, y + 20);
  end;
end;

procedure DrawSkills(Force: Boolean);
var
  x, y, n: Integer;
begin
  if (not Force) and (GetTickCount64 < SkillTick) then Exit;
  SkillTick := GetTickCount64 + 100;
  x := ScreenWidth * 2 div 3 + 30;
  y := (HudH - 54) div 2;
  SetFillStyle(SolidFill, Black);
  Bar(x, y, x + 182, y + 54);
  n := 0;
  if WideUntil <> 0 then
  begin
    DrawSkillBadge(x, y, 'PADDLE LEBAR', LightCyan, Cyan, WideUntil, 12000);
    Inc(n);
  end;
  if SlowUntil <> 0 then
    DrawSkillBadge(x, y + n * 30, 'BOLA LAMBAT', LightBlue, Blue, SlowUntil, 10000);
end;

{ HUD bergaya panel kokpit. }
procedure DrawHUD;
var
  TStr, St: String;
  i, bx, by, cx, lw: Integer;
begin
  DrawHint;
  if not HudDirty then
  begin
    DrawSkills(False);
    Exit;
  end;
  HudDirty := False;

  SetFillStyle(SolidFill, Black);
  Bar(0, 0, ScreenWidth, HudH);
  SetColor(DarkGray);
  Line(0, HudH - 2, ScreenWidth, HudH - 2);
  SetColor(Cyan);
  Line(0, HudH, ScreenWidth, HudH);
  SetColor(LightCyan);
  Line(ScreenWidth div 2 - 120, HudH, ScreenWidth div 2 + 120, HudH);
  { sekat tipis }
  SetColor(DarkGray);
  Line(ScreenWidth div 3, 14, ScreenWidth div 3, HudH - 14);
  Line(ScreenWidth * 2 div 3, 14, ScreenWidth * 2 div 3, HudH - 14);

  { kiri: skor }
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(Cyan);
  OutTextXY(32, 14, 'SKOR');
  SetTextStyle(DefaultFont, HorizDir, 3);
  SetColor(White);
  OutTextXY(32, 30, IntToStr(Score));
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(DarkGray);
  OutTextXY(32, HudH - 18, 'REKOR ' + IntToStr(HighScore));

  { tengah: level + nyawa (ikon paddle mini) }
  cx := ScreenWidth div 2;
  CenterText(14, 'LEVEL ' + IntToStr(Level) + ' / ' + IntToStr(MaxLevel), LightCyan, 2);
  lw := 40;
  by := HudH - 34;
  for i := 1 to MaxLives do
  begin
    bx := cx - (MaxLives * (lw + 14) - 14) div 2 + (i - 1) * (lw + 14);
    if i <= Lives then
    begin
      SetFillStyle(SolidFill, LightCyan);
      Bar(bx, by, bx + lw, by + 9);
      SetColor(White);
      Line(bx, by, bx + lw, by);
      SetFillStyle(SolidFill, Cyan);
      Bar(bx + 4, by + 10, bx + lw - 4, by + 12);
    end
    else
    begin
      SetColor(DarkGray);
      Rectangle(bx, by, bx + lw, by + 9);
    end;
  end;

  { kanan: sisa balok + status }
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(Cyan);
  TStr := 'BALOK';
  OutTextXY(ScreenWidth - 32 - TextWidth(TStr), 14, TStr);
  SetTextStyle(DefaultFont, HorizDir, 3);
  SetColor(White);
  TStr := IntToStr(BricksLeft);
  OutTextXY(ScreenWidth - 32 - TextWidth(TStr), 30, TStr);

  St := '';
  if ComboMult > 1 then St := 'COMBO x' + IntToStr(ComboMult);
  if ExtraCount > 0 then St := St + '  MULTI-BALL x' + IntToStr(ExtraCount + 1);
  if SoundMuted then St := St + '  MUTE';
  SetTextStyle(DefaultFont, HorizDir, 1);
  if ComboMult > 1 then SetColor(Yellow) else SetColor(LightCyan);
  OutTextXY(ScreenWidth - 32 - TextWidth(St), HudH - 18, St);

  { sudut kokpit }
  SetColor(Cyan);
  Line(6, 6, 26, 6); Line(6, 6, 6, 26);
  Line(ScreenWidth - 7, 6, ScreenWidth - 27, 6); Line(ScreenWidth - 7, 6, ScreenWidth - 7, 26);
  DrawSkills(True);
end;

procedure DrawGame;
var
  k: Integer;
begin
  DrawBackground;
  HudDirty := True;
  HintShown := False;
  OldPaddleX := -1;
  for k := 1 to 3 do
  begin
    TrailX[k] := BallX; TrailY[k] := BallY;
  end;
  DrawHUD;
  DrawBricks;
  DrawPaddle;
  DrawBall;
end;

{ ---------- Efek ---------- }

{ Bingkai berkedip saat kehilangan nyawa. }
procedure FlashBorder(Col: Integer);
var
  k: Integer;
begin
  for k := 1 to 3 do
  begin
    SetColor(Col);
    Rectangle(0, HudH + 1, ScreenWidth - 1, ScreenHeight - 1);
    Rectangle(1, HudH + 2, ScreenWidth - 2, ScreenHeight - 2);
    Rectangle(2, HudH + 3, ScreenWidth - 3, ScreenHeight - 3);
    UpdateParticles;
    Delay(110);
    RestoreBG(0, HudH + 1, ScreenWidth - 1, HudH + 3);
    RestoreBG(0, ScreenHeight - 3, ScreenWidth - 1, ScreenHeight - 1);
    RestoreBG(0, HudH + 1, 2, ScreenHeight - 1);
    RestoreBG(ScreenWidth - 3, HudH + 1, ScreenWidth - 1, ScreenHeight - 1);
    UpdateParticles;
    Delay(90);
  end;
end;

procedure SpawnCapsule(X, Y: Integer);
var
  k: Integer;
begin
  for k := 1 to MaxCaps do
    if not Caps[k].Active then
    begin
      Caps[k].Active := True;
      Caps[k].X := X; Caps[k].BaseX := X; Caps[k].OldX := X;
      Caps[k].Y := Y;
      Caps[k].OldY := Y;
      Caps[k].T := 0;
      case Random(100) of
        0..29: Caps[k].Kind := PwWide;
        30..49: Caps[k].Kind := PwLife;
        50..77: Caps[k].Kind := PwSlow;
      else
        Caps[k].Kind := PwMulti;
      end;
      Exit;
    end;
end;

function CapColor(Kind: Integer): Integer;
begin
  case Kind of
    PwWide: CapColor := LightCyan;
    PwLife: CapColor := LightMagenta;
    PwMulti: CapColor := Yellow;
  else
    CapColor := LightBlue;
  end;
end;

function CapDark(Kind: Integer): Integer;
begin
  case Kind of
    PwWide: CapDark := Cyan;
    PwLife: CapDark := Magenta;
    PwMulti: CapDark := Brown;
  else
    CapDark := Blue;
  end;
end;

{ hapus kapsul + jejaknya (area di atas kapsul) }
procedure EraseCapsule(const C: TCapsule);
begin
  RestoreBG(C.OldX - 24, C.OldY - 34, C.OldX + 24, C.OldY + 11);
  RepairBricksNear(C.OldX, C.OldY - 12, 36);
end;

procedure DrawCapsule(const C: TCapsule);
var
  Col, Dk, k, sx: Integer;
  Lbl: String;
begin
  Col := CapColor(C.Kind);
  Dk := CapDark(C.Kind);
  case C.Kind of
    PwWide: Lbl := 'W';
    PwLife: Lbl := '+';
    PwMulti: Lbl := 'x3';
  else
    Lbl := 'S';
  end;
  { jejak cahaya: titik-titik makin redup ke atas }
  if C.T > 2 then
    for k := 1 to 4 do
    begin
      PutPixel(C.X - 6 + (k mod 2) * 12, C.Y - 10 - k * 5, Dk);
      if k <= 2 then PutPixel(C.X, C.Y - 10 - k * 6, Col);
    end;
  { badan kapsul }
  SetFillStyle(SolidFill, Dk);
  SetColor(Dk);
  FillEllipse(C.X - 13, C.Y, 8, 8);
  FillEllipse(C.X + 13, C.Y, 8, 8);
  Bar(C.X - 13, C.Y - 8, C.X + 13, C.Y + 8);
  SetFillStyle(SolidFill, Col);
  SetColor(Col);
  FillEllipse(C.X - 13, C.Y, 6, 6);
  FillEllipse(C.X + 13, C.Y, 6, 6);
  Bar(C.X - 13, C.Y - 6, C.X + 13, C.Y + 6);
  { kilau berputar: pita putih bergeser di permukaan }
  sx := C.X - 16 + (C.T * 2) mod 32;
  SetColor(White);
  Line(sx, C.Y - 5, sx + 3, C.Y - 5);
  Line(sx + 1, C.Y - 4, sx + 2, C.Y - 4);
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(Black);
  OutTextXY(C.X - TextWidth(Lbl) div 2, C.Y - 3, Lbl);
end;

{ gambar ulang kapsul yang terkena penghapus objek lain (mis. bola) }
procedure RedrawCapsNear(L, T, R, B: Integer);
var
  k: Integer;
begin
  for k := 1 to MaxCaps do
    if Caps[k].Active and (Caps[k].X + 24 >= L) and (Caps[k].X - 24 <= R) and
       (Caps[k].Y + 11 >= T) and (Caps[k].Y - 34 <= B) then
      DrawCapsule(Caps[k]);
end;

procedure DrawCapsuleAt(X, Y, Kind: Integer);
var
  C: TCapsule;
begin
  C.X := X; C.Y := Y; C.OldY := Y; C.Kind := Kind; C.Active := True;
  DrawCapsule(C);
end;

procedure ApplyPowerup(Kind: Integer);
begin
  PlaySfx('powerup');
  case Kind of
    PwWide:
      begin
        WideUntil := GetTickCount64 + 12000;
        { melebar dari tengah; bila sudah lebar, posisinya tidak bergeser }
        PaddleX := PaddleX - (BasePaddleW * 3 div 2 - PaddleWidth) div 2;
        PaddleWidth := BasePaddleW * 3 div 2;
        OldPaddleX := -1;
      end;
    PwLife:
      if Lives < MaxLives then Inc(Lives) else Score := Score + 250;
    PwSlow:
      SlowUntil := GetTickCount64 + 10000;
    PwMulti:
      SplitBall;
  end;
  SpawnBurst(PaddleX + PaddleWidth div 2, PaddleY, Yellow, 20, 3);
  HudDirty := True;
end;

procedure UpdatePowerups;
var
  k: Integer;
begin
  for k := 1 to MaxCaps do
    if Caps[k].Active then
    begin
      EraseCapsule(Caps[k]);
      Inc(Caps[k].T);
      { jatuh makin cepat (maks 6 px/frame) dengan goyangan halus }
      if Caps[k].T < 30 then Caps[k].Y := Caps[k].Y + 2 + Caps[k].T div 10
      else Caps[k].Y := Caps[k].Y + 5;
      Caps[k].X := Caps[k].BaseX + Round(4 * Sin(Caps[k].T * 0.18));
      Caps[k].OldY := Caps[k].Y;
      Caps[k].OldX := Caps[k].X;
      if (Caps[k].Y + 7 >= PaddleY) and (Caps[k].Y - 7 <= PaddleY + PaddleHeight) and
         (Caps[k].X + 19 >= PaddleX) and (Caps[k].X - 19 <= PaddleX + PaddleWidth) then
      begin
        Caps[k].Active := False;
        EraseCapsule(Caps[k]);
        OldPaddleX := -1;
        ApplyPowerup(Caps[k].Kind);
      end
      else if Caps[k].Y > AtmoY - 10 then
      begin
        Caps[k].Active := False;
        EraseCapsule(Caps[k]);
      end
      else
        DrawCapsule(Caps[k]);
    end;

  { masa berlaku power-up habis }
  if (WideUntil <> 0) and (GetTickCount64 >= WideUntil) then
  begin
    WideUntil := 0;
    PaddleX := PaddleX + (PaddleWidth - BasePaddleW) div 2;
    PaddleWidth := BasePaddleW;
    OldPaddleX := -1;
    HudDirty := True;
  end;
  if (SlowUntil <> 0) and (GetTickCount64 >= SlowUntil) then
  begin
    SlowUntil := 0;
    HudDirty := True;
  end;
end;

procedure UpdateEffects;
begin
  UpdateCraters;
  UpdateParticles;
  UpdatePowerups;
end;

{ ---------- Fisika ----------
  Bola memakai posisi pecahan (FX, FY), arah vektor satuan (VX, VY) dan laju Spd.
  Laju selalu bergerak halus menuju laju target, sehingga dorongan peluncuran,
  pantulan paddle, dan power-up lambat terasa natural (tidak meloncat). }

function TargetSpeed: Double;
var
  t: Double;
begin
  { laju dasar naik tiap sektor, ditambah sedikit selama reli (maksimum +3) }
  t := Rally * 0.15;
  if t > 3 then t := 3;
  t := t + ScreenHeight / 140 + Level;
  if GetTickCount64 < SlowUntil then t := t * 0.65;
  TargetSpeed := t;
end;

{ normalisasi arah + jaga agar tidak terlalu datar (min. ~20 derajat dari horizontal) }
procedure FixDir;
var
  len: Double;
begin
  len := Sqrt(VX * VX + VY * VY);
  if len < 0.001 then begin VX := 0; VY := -1; Exit; end;
  VX := VX / len; VY := VY / len;
  if Abs(VY) < 0.34 then
  begin
    if VY < 0 then VY := -0.34 else VY := 0.34;
    if VX < 0 then VX := -Sqrt(1 - VY * VY) else VX := Sqrt(1 - VY * VY);
  end;
end;

procedure LaunchBall;
var
  a: Double;
begin
  BallLaunched := True;
  Rally := 0;
  a := (Random(41) - 20) * Pi / 180;      { sedikit acak: -20..20 derajat dari vertikal }
  VX := Sin(a); VY := -Cos(a);
  FX := BallX; FY := BallY;
  Spd := TargetSpeed * 1.8;               { lontaran awal, lalu melambat ke normal }
  HudDirty := True;
  PlaySfx('paddle');
  SpawnBurst(BallX, BallY + BallRadius, LightCyan, 14, 3);
end;

function BallHitsBricks: Boolean;
var
  i, j, Bx, By, Bw, Bh: Integer;
  OverX, OverY: Double;
begin
  BallHitsBricks := False;
  for i := 1 to BrickRows do
    for j := 1 to BrickCols do
      if Bricks[i, j] > 0 then
      begin
        BrickRect(i, j, Bx, By, Bw, Bh);
        if (FX + BallRadius > Bx) and (FX - BallRadius < Bx + Bw) and
           (FY + BallRadius > By) and (FY - BallRadius < By + Bh) then
        begin
          if VX > 0 then OverX := FX + BallRadius - Bx else OverX := Bx + Bw - (FX - BallRadius);
          if VY > 0 then OverY := FY + BallRadius - By else OverY := By + Bh - (FY - BallRadius);
          if OverX < OverY then
          begin
            VX := -VX;
            if VX > 0 then FX := Bx + Bw + BallRadius else FX := Bx - BallRadius;
          end
          else
          begin
            VY := -VY;
            if VY > 0 then FY := By + Bh + BallRadius else FY := By - BallRadius;
          end;
          case Bricks[i, j] of
            1: begin
                 Bricks[i, j] := 0;
                 Dec(BricksLeft);
                 Inc(Combo);
                 Score := Score + (7 - i) * 10 * Level * ComboMult;
                 SpawnBurst(Bx + Bw div 2, By + Bh div 2, GetBrickColor(i), 16, 3);
                 PlaySfx('brick');
                 if Random(100) < 14 then SpawnCapsule(Bx + Bw div 2, By + Bh);
               end;
            2: begin
                 Bricks[i, j] := 1;
                 Score := Score + 5;
                 SpawnBurst(Bx + Bw div 2, By + Bh div 2, LightGray, 5, 2);
                 PlaySfx('hard');
               end;
            3: PlaySfx('steel');
          end;
          DrawOneBrick(i, j);
          HudDirty := True;
          BallHitsBricks := True;
          Exit;
        end;
      end;
end;

{ Animasi bola jatuh: masuk atmosfer sambil terbakar, menghantam planet,
  gelombang kejut melebar di cakrawala, lalu teks "-1 NYAWA" melayang naik. }
procedure LoseAnim;
var
  f, k, x, y, rx, ry, oy, ty: Integer;
  ox, orx, ory: Integer;
  sp, fx2, fy2: Double;
begin
  x := BallX; y := BallY;
  RestoreBG(x - BallRadius - 6, y - BallRadius - 30, x + BallRadius + 6, y + BallRadius + 6);
  { 1. menghantam langsung: bola meneruskan laju & arahnya sampai permukaan planet }
  sp := Spd;
  if sp < 7 then sp := 7;
  fx2 := x; fy2 := y;
  while fy2 < SurfaceY(Round(fx2)) + 2 do
  begin
    BeginFrame;
    RestoreBG(Round(fx2) - 26, Round(fy2) - 26, Round(fx2) + 26, Round(fy2) + 14);
    fx2 := fx2 + VX * sp;
    fy2 := fy2 + Abs(VY) * sp;
    if fx2 < 4 then fx2 := 4;
    if fx2 > ScreenWidth - 5 then fx2 := ScreenWidth - 5;
    { ekor api di belakang arah gerak }
    for k := 3 downto 1 do
    begin
      if k = 3 then SetColor(Red) else if k = 2 then SetColor(LightRed) else SetColor(Yellow);
      SetFillStyle(SolidFill, GetColor);
      FillEllipse(Round(fx2 - VX * k * 6), Round(fy2 - Abs(VY) * k * 6), BallRadius - k + 1, BallRadius - k + 1);
    end;
    SetColor(White); SetFillStyle(SolidFill, White);
    FillEllipse(Round(fx2), Round(fy2), BallRadius - 1, BallRadius - 1);
    OldPaddleX := -1;
    DrawPaddle;
    EndFrame;
    Delay(16);
  end;
  BeginFrame;
  RestoreBG(Round(fx2) - 26, Round(fy2) - 26, Round(fx2) + 26, Round(fy2) + 14);
  x := Round(fx2);
  y := SurfaceY(x);

  { 2. hantaman: kawah permanen di permukaan planet }
  PlaySfx('lose');
  AddCrater(x);
  SpawnBurst(x, y - 4, Yellow, 22, 5);
  SpawnBurst(x, y - 4, LightRed, 22, 4);
  SpawnBurst(x, y - 4, White, 10, 3);
  SetColor(White); SetFillStyle(SolidFill, White);
  FillEllipse(x, y, 26, 8);
  EndFrame;
  Delay(30);

  { 3. gelombang kejut + teks melayang }
  ox := x; oy := y; orx := 26; ory := 8;
  ty := y - 70;
  SetTextStyle(DefaultFont, HorizDir, 2);
  for f := 1 to 26 do
  begin
    BeginFrame;
    RestoreBG(ox - orx - 2, oy - ory - 2, ox + orx + 2, oy + ory + 2);
    RestoreBG(x - 80, ty - 2, x + 80, ty + 20);
    rx := 26 + f * 16; ry := 6 + f div 2;
    if f < 6 then SetColor(White)
    else if f < 12 then SetColor(LightCyan)
    else if f < 19 then SetColor(Cyan)
    else SetColor(Blue);
    Ellipse(x, y, 0, 360, rx, ry);
    if f < 18 then Ellipse(x, y, 0, 360, rx * 6 div 10, ry * 6 div 10);
    orx := rx; ory := ry;
    ty := y - 70 - f * 2;
    if (f < 22) or Odd(f) then
    begin
      SetTextStyle(DefaultFont, HorizDir, 2);
      SetColor(LightRed);
      OutTextXY(x - TextWidth('-1 NYAWA') div 2, ty, '-1 NYAWA');
    end;
    OldPaddleX := -1;
    DrawPaddle;
    UpdateParticles;
    EndFrame;
    Delay(18);
  end;
  BeginFrame;
  RestoreBG(ox - orx - 2, oy - ory - 2, ox + orx + 2, oy + ory + 2);
  RestoreBG(x - 80, ty - 2, x + 80, ty + 20);
  EndFrame;
  for f := 1 to 20 do
  begin
    BeginFrame;
    OldPaddleX := -1;
    DrawPaddle;
    UpdateParticles;
    EndFrame;
    Delay(16);
  end;
end;

{ satu langkah fisika (dengan sub-langkah) untuk bola yang sedang aktif di variabel global }
procedure StepBall(Steps: Integer);
var
  s: Integer;
  Off, Ang: Double;
begin
  for s := 1 to Steps do
  begin
    FX := FX + VX * Spd / Steps;
    FY := FY + VY * Spd / Steps;

    { dinding }
    if FX - BallRadius <= 2 then
    begin
      FX := 2 + BallRadius; VX := Abs(VX); PlaySfx('wall');
    end
    else if FX + BallRadius >= ScreenWidth - 2 then
    begin
      FX := ScreenWidth - 2 - BallRadius; VX := -Abs(VX); PlaySfx('wall');
    end;
    if FY - BallRadius <= HudH + 3 then
    begin
      FY := HudH + 3 + BallRadius; VY := Abs(VY); PlaySfx('wall');
    end;

    { paddle: sudut pantul sampai 60 derajat menurut titik kena + sedikit efek gerak paddle }
    if (VY > 0) and (FY + BallRadius >= PaddleY) and (FY - BallRadius <= PaddleY + PaddleHeight) and
       (FX + BallRadius >= PaddleX) and (FX - BallRadius <= PaddleX + PaddleWidth) then
    begin
      FY := PaddleY - BallRadius - 1;
      Off := (FX - (PaddleX + PaddleWidth / 2)) / (PaddleWidth / 2);
      if Off > 1 then Off := 1;
      if Off < -1 then Off := -1;
      Ang := Off * 60 * Pi / 180;
      VX := Sin(Ang) + PadVel * 0.02;
      VY := -Cos(Ang);
      FixDir;
      Inc(Rally);
      Spd := Spd * 1.12;                   { hentakan kecil, lalu kembali halus }
      if Combo > 0 then HudDirty := True;
      Combo := 0;
      PlaySfx('paddle');
      SpawnBurst(Round(FX), PaddleY, Cyan, 6, 2);
    end;

    if BallHitsBricks then FixDir;
    if FY + BallRadius >= AtmoY then Break;
  end;
end;

procedure UpdateBall;
var
  WasFrame: Boolean;
  i, k, Steps: Integer;
  Main: TBallState;
begin
  PadVel := PaddleX - PrevPaddleX;
  PrevPaddleX := PaddleX;
  if not BallLaunched then
  begin
    BallX := PaddleX + PaddleWidth div 2;
    BallY := PaddleY - BallRadius - 2;
    if (DemoMode and (GetTickCount64 > DemoLaunchAt)) or WinKeyDown(VK_SPACE) or WinKeyDown(VK_UP) or
       WinKeyDown(Ord('W')) or WinKeyDown(VK_LBUTTON) then
      LaunchBall;
    Exit;
  end;

  { mode demo: uji multi-ball sesaat setelah peluncuran }
  if DemoMode and (not DemoSplit) and (GetTickCount64 > DemoLaunchAt + 700) then
  begin
    DemoSplit := True;
    SplitBall;
  end;

  { laju mendekati target secara halus }
  Spd := Spd + (TargetSpeed - Spd) * 0.06;

  { sub-langkah: tiap langkah maks. ~setengah jari-jari agar tidak menembus balok }
  Steps := Trunc(Spd / (BallRadius * 0.5)) + 1;
  StepBall(Steps);
  BallX := Round(FX);
  BallY := Round(FY);

  { bola tambahan (multi-ball): fisika yang sama, bergiliran memakai variabel global }
  StoreBall(Main);
  for k := 1 to MaxExtra do
    if Extra[k].Active then
    begin
      LoadBall(Extra[k]);
      StepBall(Steps);
      BallX := Round(FX); BallY := Round(FY);
      if BallY + BallRadius >= AtmoY then
      begin
        { bola tambahan jatuh: hilang dengan percikan, tanpa kehilangan nyawa }
        EraseBallGfx;
        RestoreBG(BallX - BallRadius - 3, BallY - BallRadius - 3, BallX + BallRadius + 3, BallY + BallRadius + 3);
        SpawnBurst(BallX, AtmoY - 2, LightCyan, 10, 2);
        Extra[k].Active := False;
        HudDirty := True;
      end
      else
        StoreBall(Extra[k]);
    end;
  LoadBall(Main);

  { bola utama jatuh tapi masih ada bola lain: ambil alih bola lain, nyawa aman }
  if (BallY + BallRadius >= AtmoY) and (ExtraCount > 0) then
  begin
    EraseBallGfx;
    RestoreBG(BallX - BallRadius - 3, BallY - BallRadius - 3, BallX + BallRadius + 3, BallY + BallRadius + 3);
    SpawnBurst(BallX, AtmoY - 2, LightCyan, 10, 2);
    for k := 1 to MaxExtra do
      if Extra[k].Active then
      begin
        LoadBall(Extra[k]);
        Extra[k].Active := False;
        Break;
      end;
    HudDirty := True;
  end;

  { jatuh ke atmosfer planet }
  if BallY + BallRadius >= AtmoY then
  begin
    BallY := AtmoY - BallRadius;
    WasFrame := SuspendFrame;   { animasi harus langsung terlihat }
    LoseAnim;
    Dec(Lives);
    Combo := 0;
    HudDirty := True;
    DrawHUD;
    if Lives > 0 then
    begin
      ResetBall;
      for i := 1 to MaxCaps do Caps[i].Active := False;
      WideUntil := 0;
      SlowUntil := 0;
      PaddleX := PaddleX + (PaddleWidth - BasePaddleW) div 2;
      PaddleWidth := BasePaddleW;
      ClearParticles;
      BeginFrame;            { gambar ulang arena tanpa kedip }
      ClearDevice;
      DrawGame;
      EndFrame;
    end;
    ResumeFrame(WasFrame);
  end;
end;

procedure ClampPaddle;
begin
  if PaddleX < 5 then PaddleX := 5;
  if PaddleX + PaddleWidth > ScreenWidth - 5 then PaddleX := ScreenWidth - 5 - PaddleWidth;
end;

var
  DemoX, DemoV, DemoAim, DemoTuju: Double;
  DemoRally: Integer = -1;

{ Mode demo: paddle bergerak seperti pemain. Titik jatuh bola terdekat diperkirakan
  (termasuk pantulan dinding), lalu paddle digeser halus dengan pegas teredam. }
procedure DemoPaddle;
var
  k: Integer;
  T, BestT, Tujuan: Double;

  procedure Pilih(X, Y, DX, DY: Double);
  var
    Kiri, Kanan: Double;
  begin
    if DY <= 0 then Exit;
    T := (PaddleY - Y) / DY;
    if (T < 0) or (T >= BestT) then Exit;
    BestT := T;
    Kiri := BallRadius + 2; Kanan := ScreenWidth - 2 - BallRadius;
    X := X + DX * T;
    while (X < Kiri) or (X > Kanan) do
      if X < Kiri then X := 2 * Kiri - X else X := 2 * Kanan - X;
    Tujuan := X + DemoAim;
  end;

begin
  if Abs(DemoX - PaddleX) > 2 then DemoX := PaddleX;
  if not BallLaunched then
  begin
    DemoTuju := PaddleX + PaddleWidth / 2;
    DemoV := 0;
    Exit;
  end;

  { titik kena yang dituju berganti setiap pantulan, supaya arah bola bervariasi }
  if Rally <> DemoRally then
  begin
    DemoRally := Rally;
    DemoAim := (Random - 0.5) * PaddleWidth * 0.7;
    { mode uji: nyaris menangkap, tapi selalu meleset }
    if DemoMiss then DemoAim := PaddleWidth * 0.5 + BallRadius * 5;
  end;

  BestT := 1E9;
  Tujuan := ScreenWidth / 2 + (FX - ScreenWidth / 2) * 0.75;  { bola masih naik: ikuti dari jauh }
  Pilih(FX, FY, VX, VY);
  for k := 1 to MaxExtra do
    if Extra[k].Active then Pilih(Extra[k].FX, Extra[k].FY, Extra[k].VX, Extra[k].VY);

  { tujuan ikut dihaluskan, jadi paddle mulai dan berhenti bergerak perlahan }
  DemoTuju := DemoTuju + (Tujuan - DemoTuju) * 0.09;
  DemoV := DemoV + (DemoTuju - PaddleWidth / 2 - DemoX) * 0.022 - DemoV * 0.28;
  if DemoV > ScreenWidth / 70 then DemoV := ScreenWidth / 70;    { secepat pemain, tidak lebih }
  if DemoV < -ScreenWidth / 70 then DemoV := -ScreenWidth / 70;
  DemoX := DemoX + DemoV;
  PaddleX := Round(DemoX);
  ClampPaddle;
end;

procedure UpdatePaddle;
var
  Step: Integer;
  Pt: POINT;
  hWin: HWND;
begin
  if DemoMode then
  begin
    DemoPaddle;
    Exit;
  end;

  Step := ScreenWidth div 70;
  if Step < 9 then Step := 9;

  if WinKeyDown(Ord('A')) or WinKeyDown(VK_LEFT) then Dec(PaddleX, Step);
  if WinKeyDown(Ord('D')) or WinKeyDown(VK_RIGHT) then Inc(PaddleX, Step);

  { mouse: paddle mengikuti kursor hanya kalau kursor digerakkan }
  hWin := FindWindow(nil, 'Graph window application');
  if hWin <> 0 then
  begin
    GetCursorPos(Pt);
    ScreenToClient(hWin, Pt);
    if (Pt.x <> LastMouseX) and (Pt.x >= 0) and (Pt.x < ScreenWidth) and
       (Pt.y >= 0) and (Pt.y < ScreenHeight) then
    begin
      if LastMouseX >= 0 then PaddleX := Pt.x - PaddleWidth div 2;
      LastMouseX := Pt.x;
    end;
  end;

  ClampPaddle;
end;

{ ---------- Jeda & level ---------- }

{ ---------- Layar jeda & banner level ---------- }

const
  SectorName: array[1..3] of String = ('PLANET', 'ALIEN INVADER', 'BENTENG');

{ redupkan arena: setengah piksel dicat hitam (dither) }
procedure DimArena;
var
  y: Integer;
begin
  { scanline: setiap baris kedua dicat hitam (cepat, efek monitor CRT) }
  SetLineStyle(SolidLn, 0, NormWidth);
  SetColor(Black);
  y := HudH + 2;
  while y < ScreenHeight do
  begin
    Line(0, y, ScreenWidth - 1, y);
    Inc(y, 2);
  end;
end;

{ bingkai panel bergaya HUD: isi hitam, tepi abu, sudut berwarna }
procedure HudFrame(L, T, R, B, Accent: Integer);
begin
  SetFillStyle(SolidFill, Black);
  Bar(L, T, R, B);
  SetColor(DarkGray);
  Rectangle(L, T, R, B);
  SetColor(Accent);
  Line(L, T, L + 22, T); Line(L, T, L, T + 22);
  Line(R, T, R - 22, T); Line(R, T, R, T + 22);
  Line(L, B, L + 22, B); Line(L, B, L, B - 22);
  Line(R, B, R - 22, B); Line(R, B, R, B - 22);
end;

procedure PauseButton(L, T, R, B: Integer; const Txt: String; Sel: Boolean; Col: Integer);
begin
  if Sel then
  begin
    SetFillStyle(SolidFill, Blue);
    Bar(L, T, R, B);
    SetColor(Col);
    Rectangle(L, T, R, B);
    Rectangle(L - 2, T - 2, R + 2, B + 2);
  end
  else
  begin
    SetFillStyle(SolidFill, Black);
    Bar(L - 2, T - 2, R + 2, B + 2);
    SetColor(DarkGray);
    Rectangle(L, T, R, B);
  end;
  SetTextStyle(DefaultFont, HorizDir, 2);
  if Sel then SetColor(White) else SetColor(LightGray);
  OutTextXY((L + R - TextWidth(Txt)) div 2, (T + B - TextHeight(Txt)) div 2 + 1, Txt);
end;

procedure ShowPause;
var
  L, T, R, B, Sel, OldSel, bw, bx, y1, y2, mx, my, k: Integer;
  Done: Boolean;
  P: TPoint;
begin
  WaitKeysReleased;
  DimArena;
  L := ScreenWidth div 2 - 260; R := ScreenWidth div 2 + 260;
  T := ScreenHeight div 2 - 170; B := ScreenHeight div 2 + 170;
  HudFrame(L, T, R, B, LightCyan);
  CenterText(T + 26, 'J E D A', LightCyan, 4);
  CenterText(T + 72, 'misi ditahan sementara', DarkGray, 1);
  SetColor(DarkGray);
  Line(L + 30, T + 92, R - 30, T + 92);

  { ringkasan misi: tiga kolom rata tengah }
  for k := 0 to 2 do
  begin
    mx := L + (R - L) * (2 * k + 1) div 6;
    SetTextStyle(DefaultFont, HorizDir, 1);
    SetColor(Cyan);
    case k of
      0: OutTextXY(mx - TextWidth('SKOR') div 2, T + 108, 'SKOR');
      1: OutTextXY(mx - TextWidth('SEKTOR') div 2, T + 108, 'SEKTOR');
      2: OutTextXY(mx - TextWidth('NYAWA') div 2, T + 108, 'NYAWA');
    end;
    SetTextStyle(DefaultFont, HorizDir, 2);
    SetColor(White);
    case k of
      0: OutTextXY(mx - TextWidth(IntToStr(Score)) div 2, T + 126, IntToStr(Score));
      1: OutTextXY(mx - TextWidth(IntToStr(Level) + '/' + IntToStr(MaxLevel)) div 2, T + 126,
                   IntToStr(Level) + '/' + IntToStr(MaxLevel));
      2: OutTextXY(mx - TextWidth(IntToStr(Lives) + '/' + IntToStr(MaxLives)) div 2, T + 126,
                   IntToStr(Lives) + '/' + IntToStr(MaxLives));
    end;
  end;

  bw := 300; bx := ScreenWidth div 2 - bw div 2;
  y1 := T + 182; y2 := y1 + 56;
  CenterText(B - 30, 'P = lanjut    ESC = menu    M = suara', DarkGray, 1);

  Sel := 0; OldSel := -1;
  Done := False;
  repeat
    if Sel <> OldSel then
    begin
      PauseButton(bx, y1, bx + bw, y1 + 42, 'LANJUTKAN', Sel = 0, LightCyan);
      PauseButton(bx, y2, bx + bw, y2 + 42, 'MENU UTAMA', Sel = 1, LightRed);
      OldSel := Sel;
    end;
    if WinKeyDown(VK_UP) or WinKeyDown(Ord('W')) then begin Sel := 0; PlaySfx('menu'); WaitKeysReleased; end;
    if WinKeyDown(VK_DOWN) or WinKeyDown(Ord('S')) then begin Sel := 1; PlaySfx('menu'); WaitKeysReleased; end;
    if WinKeyDown(Ord('M')) then begin ToggleMute; HudDirty := True; WaitKeysReleased; end;
    { mouse: arahkan & klik }
    if GetCursorPos(P) and ScreenToClient(FindWindow(nil, 'Graph window application'), P) then
    begin
      if (P.x >= bx) and (P.x <= bx + bw) and (P.y >= y1) and (P.y <= y1 + 42) then Sel := 0;
      if (P.x >= bx) and (P.x <= bx + bw) and (P.y >= y2) and (P.y <= y2 + 42) then Sel := 1;
      if WinKeyDown(VK_LBUTTON) and (P.x >= bx) and (P.x <= bx + bw) and
         (((P.y >= y1) and (P.y <= y1 + 42)) or ((P.y >= y2) and (P.y <= y2 + 42))) then Done := True;
    end;
    if WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) then Done := True;
    if WinKeyDown(Ord('P')) then begin Sel := 0; Done := True; end;
    if WinKeyDown(VK_ESCAPE) then begin Sel := 1; Done := True; end;
    MusicTick;
    CheckWindowAlive;
    Delay(16);
  until Done;
  PlaySfx('select');
  WaitKeysReleased;

  if Sel = 1 then QuitToMenu := True
  else
  begin
    ClearDevice;
    DrawGame;
  end;
end;

procedure CheckPauseKeys;
begin
  if WinKeyDown(Ord('M')) then
  begin
    ToggleMute;
    HudDirty := True;
    while WinKeyDown(Ord('M')) do Delay(10);
  end;
  if WinKeyDown(Ord('P')) or WinKeyDown(VK_ESCAPE) then
  begin
    PlaySfx('select');
    ShowPause;
  end;
end;

{ Banner naik level: pita melebar dari garis tengah, isi, hitung mundur, lalu menutup. }
procedure ShowLevelBanner(Done, Next: Integer);
var
  cy, h, f, H2, bw: Integer;
  t0: QWord;
begin
  cy := ScreenHeight div 2;
  H2 := 110;
  DimArena;
  { buka }
  for f := 1 to 14 do
  begin
    h := H2 * f div 14;
    SetFillStyle(SolidFill, Black);
    Bar(0, cy - h, ScreenWidth - 1, cy + h);
    SetColor(LightCyan);
    Line(0, cy - h, ScreenWidth - 1, cy - h);
    Line(0, cy + h, ScreenWidth - 1, cy + h);
    Delay(14);
  end;
  SetColor(Cyan);
  Line(0, cy - H2 + 4, ScreenWidth - 1, cy - H2 + 4);
  Line(0, cy + H2 - 4, ScreenWidth - 1, cy + H2 - 4);

  CenterText(cy - 84, 'SEKTOR ' + IntToStr(Done) + '  ' + SectorName[Done], Cyan, 1);
  CenterText(cy - 64, 'B E R S I H !', White, 4);
  if Lives < MaxLives then
    CenterText(cy - 10, '+1  NYAWA', LightMagenta, 2)
  else
    CenterText(cy - 10, 'NYAWA PENUH', LightGray, 2);
  CenterText(cy + 26, 'BERSIAP:  SEKTOR ' + IntToStr(Next) + '  -  ' + SectorName[Next], LightCyan, 2);

  { bar hitung mundur 2 detik (ENTER/SPASI/klik = lewati) }
  bw := 360;
  SetColor(DarkGray);
  Rectangle(ScreenWidth div 2 - bw div 2 - 1, cy + 66, ScreenWidth div 2 + bw div 2 + 1, cy + 72);
  t0 := GetTickCount64;
  repeat
    f := (GetTickCount64 - t0) * bw div 2000;
    if f > bw then f := bw;
    SetFillStyle(SolidFill, LightCyan);
    Bar(ScreenWidth div 2 - bw div 2, cy + 67, ScreenWidth div 2 - bw div 2 + f, cy + 71);
    MusicTick;
    CheckWindowAlive;
    Delay(16);
  until (GetTickCount64 - t0 >= 2000) or WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) or WinKeyDown(VK_LBUTTON);

  { tutup }
  for f := 13 downto 0 do
  begin
    h := H2 * f div 14;
    SetFillStyle(SolidFill, Black);
    Bar(0, cy - H2 - 1, ScreenWidth - 1, cy + H2 + 1);
    SetColor(LightCyan);
    Line(0, cy - h, ScreenWidth - 1, cy - h);
    Line(0, cy + h, ScreenWidth - 1, cy + h);
    Delay(12);
  end;
end;

procedure CheckLevelClear;
begin
  if BricksLeft > 0 then Exit;
  if Level >= MaxLevel then
  begin
    GameWon := True;
    Exit;
  end;

  PlaySfx('levelup');
  ShowLevelBanner(Level, Level + 1);
  if Lives < MaxLives then Inc(Lives);
  LoadLevel(Level + 1);
  ClearDevice;
  DrawGame;
  WaitKeysReleased;
end;

end.
