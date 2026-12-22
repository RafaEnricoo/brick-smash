unit BrickScreens;

{ Layar menu bertema luar angkasa: pembuka, cara bermain, game over, kemenangan.
  Palet sengaja dibatasi (biru - cyan - putih) supaya tenang dan tidak norak.
  Semua menu memakai satu prosedur RunMenu dengan tombol neon & animasi latar. }

interface

uses Windows, Graph, Crt, SysUtils, BrickTypes, BrickGUI, BrickSound, BrickFX, BrickGameLogic;

procedure ShowSettingsScreen;
procedure ShowOpeningScreen;
function ShowGameOverScreen: Boolean;
function ShowVictoryScreen: Boolean;

implementation

const
  AnimNone = 0;
  AnimTitle = 1;      { kilau judul + UFO }
  AnimFireworks = 2;  { kembang api }
  AnimEmbers = 3;     { serpihan merah berjatuhan }

  WarpCount = 170;
  TitleStr = 'BRICK SMASH';
  TitleCols = 65;     { 11 huruf x 6 kolom - 1 }

  TwinkleCount = 7;
  MaxMeteors = 6;
  MetTrail = 10;
  TwDX: array[0..4] of Integer = (0, -1, 1, 0, 0);
  TwDY: array[0..4] of Integer = (0, 0, 0, -1, 1);

type
  TSprite = record
    X, Y, W, H: Integer;
    Buf: Pointer;
    Size: LongInt;
    Saved: Boolean;
  end;

var
  AnimMode, AnimTick: Integer;

  { sprite bergerak (latar disimpan & dipulihkan) }
  SprUfo, SprShip, SprSat: TSprite;
  SprAst: array[1..2] of TSprite;

  { nebula }
  NebCx, NebCy, NebRx, NebRy: array[1..2] of Integer;
  NebSparkX, NebSparkY: array[0..23] of Integer;
  NebSparkOn: array[0..23] of Boolean;
  NebSparkHead: Integer;

  { bintang berkelip }
  TwX, TwY, TwState: array[1..TwinkleCount] of Integer;
  TwSave: array[1..TwinkleCount, 0..4] of Integer;

  { pesawat }
  ShipX, ShipY, ShipDir, ShipWait: Integer;
  SmokeX, SmokeY, SmokeC: array[0..39] of Integer;
  SmokeOn: array[0..39] of Boolean;
  SmokeHead: Integer;

  { asteroid }
  AstX, AstY, AstVX, AstVY, AstAng, AstSpin: array[1..2] of Single;
  AstRad: array[1..2, 1..7] of Integer;

  { bulan & satelit buatan }
  MoonCx, MoonCy, MoonR: Integer;
  Sat2A: Single;

  { meteor }
  MetOn: array[1..MaxMeteors] of Boolean;
  MetX, MetY, MetDX, MetDY: array[1..MaxMeteors] of Single;
  MetPX, MetPY, MetPC: array[1..MaxMeteors, 0..MetTrail - 1] of Integer;
  MetPOn: array[1..MaxMeteors, 0..MetTrail - 1] of Boolean;
  MetHead: array[1..MaxMeteors] of Integer;
  MeteorWait, TitleFlashCol, TitleFlashT: Integer;


  { UFO }
  UfoBeamed: Boolean;
  UfoHover, UfoStopX: Integer;

  { animasi tombol meluncur masuk }
  SlideButtons: Boolean;

  { bintang warp }
  WX, WY, WZ: array[1..WarpCount] of Single;
  WPx, WPy, WCol: array[1..WarpCount] of Integer;
  WOn: array[1..WarpCount] of Boolean;
  WarpCX, WarpCY: Integer;
  { area terlarang bagi bintang (panel, tombol) }
  BlockN: Integer;
  BlockR: array[1..12, 1..4] of Integer;

  { judul dari balok }
  Cell, TitleX0, TitleY0: Integer;
  ShineCol, ShineWait: Integer;

  { UFO }
  UfoX, UfoY, UfoDX, UfoWait: Integer;
  UfoBand: Integer;
  LastHoverX, LastHoverY: Integer;

  { planet & animasinya }
  PlCx, PlCy, PlR: Integer;
  PlanetOn: Boolean;
  GlintA: array[1..3] of Single;
  GlintX, GlintY, GlintSave: array[1..3, 1..4] of Integer;
  GlintDrawn: array[1..3] of Boolean;
  SatA: Single;
  SatX, SatY: Integer;
  SatBuf: Pointer;
  SatBufSize: LongInt;
  SatSaved: Boolean;


  { menu aktif (untuk animasi tombol terpilih) }
  MenuOn: Boolean;
  MItems: array[0..5] of String;
  MTop: array[0..5] of Integer;
  MSel, MBtnL, MBtnR, MBtnH: Integer;

  { teks berkedip di bawah }
  BlinkText: String;
  BlinkY: Integer;

{ ================= bintang warp ================= }

procedure ResetStar(i: Integer; Far: Boolean);
begin
  WX[i] := (Random - 0.5) * ScreenWidth;
  WY[i] := (Random - 0.5) * ScreenHeight;
  if Far then WZ[i] := 1.0 else WZ[i] := 0.15 + Random * 0.85;
  WOn[i] := False;
end;

procedure AddStarBlock(L, T, R, B: Integer);
begin
  if BlockN >= 12 then Exit;
  Inc(BlockN);
  BlockR[BlockN, 1] := L; BlockR[BlockN, 2] := T;
  BlockR[BlockN, 3] := R; BlockR[BlockN, 4] := B;
end;

function InStarBlock(X, Y: Integer): Boolean;
var
  k: Integer;
begin
  InStarBlock := False;
  for k := 1 to BlockN do
    if (X >= BlockR[k, 1]) and (X <= BlockR[k, 3]) and (Y >= BlockR[k, 2]) and (Y <= BlockR[k, 4]) then
    begin
      InStarBlock := True;
      Exit;
    end;
end;

procedure InitWarp;
var
  i: Integer;
begin
  WarpCX := ScreenWidth div 2;
  WarpCY := ScreenHeight * 2 div 5;
  for i := 1 to WarpCount do ResetStar(i, False);
end;

procedure UpdateWarp;
var
  i, px, py, c: Integer;
begin
  for i := 1 to WarpCount do
  begin
    { hapus titik lama (hanya kalau masih milik bintang ini) }
    if WOn[i] and (GetPixel(WPx[i], WPy[i]) = WCol[i]) then
      PutPixel(WPx[i], WPy[i], Black);
    WOn[i] := False;

    WZ[i] := WZ[i] - 0.007;
    if WZ[i] <= 0.04 then begin ResetStar(i, True); Continue; end;

    px := WarpCX + Round(WX[i] / WZ[i] * 0.35);
    py := WarpCY + Round(WY[i] / WZ[i] * 0.35);
    if (px < 1) or (px >= ScreenWidth - 1) or (py < 1) or (py >= ScreenHeight - 1) then
    begin
      ResetStar(i, True);
      Continue;
    end;

    if WZ[i] > 0.65 then c := DarkGray
    else if WZ[i] > 0.3 then c := LightGray
    else if WZ[i] > 0.15 then c := White
    else c := LightCyan;

    { gambar hanya di atas langit kosong, jangan menimpa UI }
    if (not InStarBlock(px, py)) and (GetPixel(px, py) = Black) then
    begin
      PutPixel(px, py, c);
      WPx[i] := px; WPy[i] := py; WCol[i] := c;
      WOn[i] := True;
    end;
  end;
end;

{ Area ini akan digambar ulang: bintang di dalamnya jangan menghapus piksel lagi,
  supaya teks/tombol yang kebetulan sewarna bintang tidak ikut terhapus. }
procedure ForgetStars(L, T, R, B: Integer);
var
  i: Integer;
begin
  for i := 1 to WarpCount do
    if WOn[i] and (WPx[i] >= L) and (WPx[i] <= R) and (WPy[i] >= T) and (WPy[i] <= B) then
      WOn[i] := False;
end;

{ ================= dekorasi angkasa ================= }

{ Satu run horizontal berwarna "Lev". Level ganjil = campuran dua warna (dithering). }
var
  GrayBody: Boolean = False;   { True = palet abu-abu (bulan) }
  RevealMs: Integer = 0;       { >0 = animasi "scan hologram" saat menggambar (ms per 6 baris) }

procedure PlanetRun(X1, X2, Y, Lev: Integer);
const
  Base: array[0..8] of Integer = (Black, Black, Blue, Blue, LightBlue, LightBlue, LightCyan, LightCyan, White);
  Over: array[0..8] of Integer = (Black, Blue, Blue, LightBlue, LightBlue, LightCyan, LightCyan, White, White);
  GBase: array[0..8] of Integer = (Black, Black, DarkGray, DarkGray, DarkGray, LightGray, LightGray, LightGray, White);
  GOver: array[0..8] of Integer = (Black, DarkGray, DarkGray, DarkGray, LightGray, LightGray, LightGray, White, White);
var
  cb, co: Integer;
begin
  if GrayBody then begin cb := GBase[Lev]; co := GOver[Lev]; end
  else begin cb := Base[Lev]; co := Over[Lev]; end;
  if X2 < X1 then Exit;
  SetLineStyle(SolidLn, 0, NormWidth);
  SetColor(cb);
  Line(X1, Y, X2, Y);
  if co <> cb then
  begin
    { pola titik selang-seling; fase digeser tiap baris = papan catur }
    if ((X1 + Y) and 1) = 0 then SetLineStyle(UserBitLn, $5555, NormWidth)
    else SetLineStyle(UserBitLn, $AAAA, NormWidth);
    SetColor(co);
    Line(X1, Y, X2, Y);
    SetLineStyle(SolidLn, 0, NormWidth);
  end;
end;

{ Planet gas raksasa: pencahayaan dari kiri-atas, gradasi dithering, pita awan. }
procedure DrawPlanetBody(Cx, Cy, R: Integer);
const
  Lx = -0.55; Ly = -0.55; Lz = 0.63;
var
  y, x, w, Lev, RunLev, RunStart: Integer;
  nx, ny, nz, d, band: Single;
begin
  for y := -R to R do
  begin
    w := Round(Sqrt(R * R - y * y));
    ny := y / R;
    { pita awan: gelombang halus menurut lintang }
    if GrayBody then band := 0
    else band := 0.10 * Sin(ny * 11.0) + 0.05 * Sin(ny * 23.0);
    RunStart := -w;
    RunLev := -1;
    for x := -w to w + 1 do
    begin
      if x <= w then
      begin
        nx := x / R;
        nz := 1 - nx * nx - ny * ny;
        if nz < 0 then nz := 0 else nz := Sqrt(nz);
        d := nx * Lx + ny * Ly + nz * Lz + band;
        if d < -0.20 then Lev := 0
        else if d < 0.00 then Lev := 1
        else if d < 0.18 then Lev := 2
        else if d < 0.34 then Lev := 3
        else if d < 0.50 then Lev := 4
        else if d < 0.64 then Lev := 5
        else if d < 0.78 then Lev := 6
        else if d < 0.90 then Lev := 7
        else Lev := 8;
      end
      else
        Lev := -2;
      if Lev <> RunLev then
      begin
        if RunLev >= 0 then PlanetRun(Cx + RunStart, Cx + x - 1, Cy + y, RunLev);
        RunLev := Lev;
        RunStart := x;
      end;
    end;

    { efek scan hologram: garis cyan di baris berikutnya, lalu jeda singkat }
    if (RevealMs > 0) and (y < R) and ((y + R) mod 6 = 5) then
    begin
      w := Round(Sqrt(R * R - (y + 1) * (y + 1)));
      SetLineStyle(SolidLn, 0, NormWidth);
      SetColor(LightCyan);
      Line(Cx - w, Cy + y + 1, Cx + w, Cy + y + 1);
      Delay(RevealMs);
      if WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) or WinKeyDown(VK_LBUTTON) or
         WinKeyDown(VK_ESCAPE) then RevealMs := 0;
    end;
  end;
end;

procedure DrawRingHalf(Cx, Cy, R: Integer; Front: Boolean);
var
  a1, a2: Integer;
begin
  if Front then begin a1 := 180; a2 := 360; end else begin a1 := 0; a2 := 180; end;
  SetLineStyle(SolidLn, 0, NormWidth);
  SetColor(DarkGray);
  Ellipse(Cx, Cy, a1, a2, R * 2 + 8, R div 3 + 3);
  SetColor(Cyan);
  Ellipse(Cx, Cy, a1, a2, R * 2 + 4, R div 3 + 1);
  Ellipse(Cx, Cy, a1, a2, R * 2, R div 3);
  SetColor(LightCyan);
  Ellipse(Cx, Cy, a1, a2, R * 2 - 4, R div 3 - 1);
  SetColor(Cyan);
  Ellipse(Cx, Cy, a1, a2, R * 2 - 10, R div 3 - 3);
  SetColor(DarkGray);
  Ellipse(Cx, Cy, a1, a2, R * 2 - 16, R div 3 - 5);
end;

procedure DrawPlanet(Cx, Cy, R: Integer);
var
  k: Integer;
begin
  PlCx := Cx; PlCy := Cy; PlR := R;
  DrawRingHalf(Cx, Cy, R, False);
  DrawPlanetBody(Cx, Cy, R);
  DrawRingHalf(Cx, Cy, R, True);
  AddStarBlock(Cx - R * 2 - 12, Cy - R - 4, Cx + R * 2 + 12, Cy + R + 4);

  for k := 1 to 3 do
  begin
    GlintA[k] := 200 + k * 50;
    GlintDrawn[k] := False;
  end;
  SatA := 0;
  SatSaved := False;
  SatBufSize := ImageSize(0, 0, 13, 13);
  if SatBuf = nil then GetMem(SatBuf, SatBufSize);
  PlanetOn := True;
end;

{ Kilau berjalan di cincin depan + bulan kecil yang mengorbit planet. }
procedure UpdatePlanetAnim;
const
  DX: array[1..4] of Integer = (0, 1, 0, 1);
  DY: array[1..4] of Integer = (0, 0, 1, 1);
var
  k, j, px, py, rx, ry: Integer;
  rad: Single;
  Behind: Boolean;
begin
  if not PlanetOn then Exit;
  rx := PlR * 2 - 4;
  ry := PlR div 3 - 1;

  { --- kilau cincin --- }
  for k := 1 to 3 do
  begin
    if GlintDrawn[k] then
      for j := 1 to 4 do PutPixel(GlintX[k, j], GlintY[k, j], GlintSave[k, j]);
    GlintDrawn[k] := False;
    GlintA[k] := GlintA[k] + 0.9;
    if GlintA[k] >= 360 then GlintA[k] := 180;
    rad := GlintA[k] * Pi / 180;
    px := PlCx + Round(rx * Cos(rad));
    py := PlCy - Round(ry * Sin(rad));
    if (px > 2) and (px < ScreenWidth - 3) and (py < ScreenHeight - 3) then
    begin
      for j := 1 to 4 do
      begin
        GlintX[k, j] := px + DX[j];
        GlintY[k, j] := py + DY[j];
        GlintSave[k, j] := GetPixel(GlintX[k, j], GlintY[k, j]);
        PutPixel(GlintX[k, j], GlintY[k, j], White);
      end;
      GlintDrawn[k] := True;
    end;
  end;

  { --- satelit mengorbit (pakai GetImage/PutImage agar latar pulih sempurna) --- }
  if SatSaved then PutImage(SatX - 6, SatY - 6, SatBuf^, NormalPut);
  SatSaved := False;
  SatA := SatA + 0.6;
  if SatA >= 360 then SatA := SatA - 360;
  rad := SatA * Pi / 180;
  SatX := PlCx + Round(PlR * 1.55 * Cos(rad));
  SatY := PlCy - Round(PlR * 0.42 * Sin(rad)) - PlR div 5;
  { di belakang planet = setengah orbit atas & tertutup piringan planet }
  Behind := (Sin(rad) > 0) and (Sqr(SatX - PlCx) + Sqr(SatY - PlCy) < Sqr(PlR + 6));
  if Behind or (SatX < 8) or (SatX > ScreenWidth - 8) or (SatY > ScreenHeight - 8) then Exit;

  GetImage(SatX - 6, SatY - 6, SatX + 7, SatY + 7, SatBuf^);
  SatSaved := True;
  SetFillStyle(SolidFill, DarkGray);
  SetColor(DarkGray);
  FillEllipse(SatX, SatY, 5, 5);
  SetFillStyle(SolidFill, LightGray);
  SetColor(LightGray);
  FillEllipse(SatX - 1, SatY - 1, 3, 3);
  PutPixel(SatX - 2, SatY - 2, White);
end;

procedure DrawMoon(Cx, Cy, R: Integer);
begin
  MoonCx := Cx; MoonCy := Cy; MoonR := R;
  Sat2A := 30;
  GrayBody := True;
  DrawPlanetBody(Cx, Cy, R);
  GrayBody := False;
  { kawah: lingkaran gelap dengan bibir terang }
  SetFillStyle(SolidFill, DarkGray);
  SetColor(DarkGray);
  FillEllipse(Cx - R div 4, Cy - R div 5, R div 5, R div 6);
  FillEllipse(Cx + R div 6, Cy + R div 3, R div 7, R div 8);
  FillEllipse(Cx - R div 8, Cy + R div 6, R div 10, R div 11);
  SetColor(White);
  Arc(Cx - R div 4, Cy - R div 5, 200, 340, R div 5);
  AddStarBlock(Cx - R - 2, Cy - R - 2, Cx + R + 2, Cy + R + 2);
end;

{ Sudut bingkai ala layar kokpit. }
procedure DrawHudCorners(Col: Integer);
var
  m, s: Integer;
begin
  m := 14; s := 40;
  SetColor(Col);
  Line(m, m, m + s, m); Line(m, m, m, m + s);
  Line(ScreenWidth - m, m, ScreenWidth - m - s, m); Line(ScreenWidth - m, m, ScreenWidth - m, m + s);
  Line(m, ScreenHeight - m, m + s, ScreenHeight - m); Line(m, ScreenHeight - m, m, ScreenHeight - m - s);
  Line(ScreenWidth - m, ScreenHeight - m, ScreenWidth - m - s, ScreenHeight - m);
  Line(ScreenWidth - m, ScreenHeight - m, ScreenWidth - m, ScreenHeight - m - s);
  Line(m + 2, m + 2, m + s div 2, m + 2); Line(m + 2, m + 2, m + 2, m + s div 2);
end;

{ ================= sprite (simpan & pulihkan latar) ================= }

{ Simpan latar di bawah kotak sprite. Kotak harus di dalam layar. }
procedure SprSave(var S: TSprite; X, Y, W, H: Integer);
var
  need: LongInt;
begin
  S.Saved := False;
  if (X < 0) or (Y < 0) or (X + W >= ScreenWidth) or (Y + H >= ScreenHeight) then Exit;
  need := ImageSize(0, 0, W - 1, H - 1);
  if need > S.Size then
  begin
    if S.Buf <> nil then FreeMem(S.Buf, S.Size);
    GetMem(S.Buf, need);
    S.Size := need;
  end;
  S.X := X; S.Y := Y; S.W := W; S.H := H;
  GetImage(X, Y, X + W - 1, Y + H - 1, S.Buf^);
  S.Saved := True;
end;

procedure SprRestore(var S: TSprite);
begin
  if S.Saved then PutImage(S.X, S.Y, S.Buf^, NormalPut);
  S.Saved := False;
end;

{ ================= nebula ================= }

procedure InitNebula;
begin
  NebCx[1] := ScreenWidth * 26 div 100;  NebCy[1] := ScreenHeight * 30 div 100;
  NebRx[1] := ScreenWidth * 15 div 100;  NebRy[1] := ScreenHeight * 13 div 100;
  NebCx[2] := ScreenWidth * 80 div 100;  NebCy[2] := ScreenHeight * 27 div 100;
  NebRx[2] := ScreenWidth * 10 div 100;  NebRy[2] := ScreenHeight * 10 div 100;
end;

{ Rentang horizontal nebula ke-n pada baris y (tepi bergelombang). }
function NebSpan(n, y: Integer; Inner: Boolean; var X1, X2: Integer): Boolean;
var
  t, w: Single;
  sh: Integer;
begin
  NebSpan := False;
  if Abs(y - NebCy[n]) >= NebRy[n] then Exit;
  t := (y - NebCy[n]) / NebRy[n];
  w := NebRx[n] * Sqrt(1 - t * t) * (0.82 + 0.18 * Sin(y * 0.045 + n * 2.1));
  if Inner then w := w * 0.5;
  if w < 2 then Exit;
  sh := Round(NebRx[n] * 0.12 * Sin(y * 0.021 + n));
  X1 := NebCx[n] + sh - Round(w);
  X2 := NebCx[n] + sh + Round(w);
  NebSpan := True;
end;

{ Gambar nebula hanya di dalam kotak L..R x T..B (dipakai juga untuk "menambal"). }
procedure DrawNebulaRect(L, T, R, B: Integer);
var
  n, y, x1, x2: Integer;
begin
  for n := 1 to 2 do
    for y := T to B do
    begin
      { lapisan luar: titik sangat jarang (~6%) }
      if (y mod 4 = 0) and NebSpan(n, y, False, x1, x2) then
      begin
        if x1 < L then x1 := L;
        if x2 > R then x2 := R;
        if x2 > x1 then
        begin
          x1 := x1 - (x1 mod 4);
          if (y div 4) mod 2 = 0 then SetLineStyle(UserBitLn, $8888, NormWidth)
          else SetLineStyle(UserBitLn, $2222, NormWidth);
          SetColor(Blue);
          Line(x1, y, x2, y);
        end;
      end;
      { inti: titik jarang (~12%) }
      if (y mod 2 = 0) and NebSpan(n, y, True, x1, x2) then
      begin
        if x1 < L then x1 := L;
        if x2 > R then x2 := R;
        if x2 > x1 then
        begin
          x1 := x1 - (x1 mod 4);
          if (y div 2) mod 2 = 0 then SetLineStyle(UserBitLn, $2222, NormWidth)
          else SetLineStyle(UserBitLn, $8888, NormWidth);
          SetColor(Blue);
          Line(x1, y, x2, y);
        end;
      end;
    end;
  SetLineStyle(SolidLn, 0, NormWidth);
end;

procedure DrawNebula;
begin
  DrawNebulaRect(0, 0, ScreenWidth - 1, ScreenHeight - 1);
end;

{ Nebula "bernapas": titik-titik acak menyala pelan lalu padam. }
procedure UpdateNebula;
var
  k, n, y, x1, x2, x: Integer;
begin
  { padamkan kilau yang sudah tua }
  k := (NebSparkHead + 1) mod 24;
  if NebSparkOn[k] and (GetPixel(NebSparkX[k], NebSparkY[k]) = LightBlue) then
    PutPixel(NebSparkX[k], NebSparkY[k], Blue);
  NebSparkOn[k] := False;
  NebSparkHead := k;
  if AnimTick mod 2 <> 0 then Exit;
  { nyalakan satu yang baru }
  n := Random(2) + 1;
  y := NebCy[n] - NebRy[n] div 2 + Random(NebRy[n]);
  if not NebSpan(n, y, True, x1, x2) then Exit;
  x := x1 + Random(x2 - x1 + 1);
  if GetPixel(x, y) = Blue then
  begin
    PutPixel(x, y, LightBlue);
    NebSparkX[k] := x; NebSparkY[k] := y; NebSparkOn[k] := True;
  end;
end;

{ ================= bintang berkelip (+) ================= }

procedure InitTwinkles;
const
  FX: array[1..TwinkleCount] of Integer = (6, 34, 61, 94, 5, 46, 70);
  FY: array[1..TwinkleCount] of Integer = (17, 7, 9, 13, 74, 46, 62);
var
  k, j: Integer;
begin
  for k := 1 to TwinkleCount do
  begin
    TwX[k] := ScreenWidth * FX[k] div 100;
    TwY[k] := ScreenHeight * FY[k] div 100;
    for j := 0 to 4 do
      TwSave[k, j] := GetPixel(TwX[k] + TwDX[j], TwY[k] + TwDY[j]);
    TwState[k] := 0;
  end;
end;

procedure UpdateTwinkles;
var
  k, j, ph, st: Integer;
begin
  for k := 1 to TwinkleCount do
  begin
    ph := (AnimTick + k * 53) mod 150;
    if ph < 8 then st := 1 else if ph < 18 then st := 2 else if ph < 24 then st := 3 else st := 0;
    if st = TwState[k] then Continue;
    TwState[k] := st;
    for j := 0 to 4 do
    begin
      case st of
        1: if j = 0 then PutPixel(TwX[k], TwY[k], White)
           else PutPixel(TwX[k] + TwDX[j], TwY[k] + TwDY[j], LightGray);
        2: if j = 0 then PutPixel(TwX[k], TwY[k], White)
           else PutPixel(TwX[k] + TwDX[j] * 2, TwY[k] + TwDY[j] * 2, LightCyan);
        3: if j = 0 then PutPixel(TwX[k], TwY[k], LightGray)
           else
           begin
             PutPixel(TwX[k] + TwDX[j] * 2, TwY[k] + TwDY[j] * 2, Black);
             PutPixel(TwX[k] + TwDX[j], TwY[k] + TwDY[j], DarkGray);
           end;
      else
        begin
          PutPixel(TwX[k] + TwDX[j], TwY[k] + TwDY[j], TwSave[k, j]);
          if j > 0 then PutPixel(TwX[k] + TwDX[j] * 2, TwY[k] + TwDY[j] * 2, Black);
        end;
      end;
    end;
  end;
end;

{ ================= judul dari balok ================= }

function GlyphRow(Ch: Char; R: Integer): String;
const
  GB: array[1..7] of String[5] = ('11110','10001','10001','11110','10001','10001','11110');
  GR: array[1..7] of String[5] = ('11110','10001','10001','11110','10100','10010','10001');
  GI: array[1..7] of String[5] = ('11111','00100','00100','00100','00100','00100','11111');
  GC: array[1..7] of String[5] = ('01111','10000','10000','10000','10000','10000','01111');
  GK: array[1..7] of String[5] = ('10001','10010','10100','11000','10100','10010','10001');
  GS: array[1..7] of String[5] = ('01111','10000','10000','01110','00001','00001','11110');
  GM: array[1..7] of String[5] = ('10001','11011','10101','10101','10001','10001','10001');
  GA: array[1..7] of String[5] = ('01110','10001','10001','11111','10001','10001','10001');
  GH: array[1..7] of String[5] = ('10001','10001','10001','11111','10001','10001','10001');
begin
  case Ch of
    'B': GlyphRow := GB[R];
    'R': GlyphRow := GR[R];
    'I': GlyphRow := GI[R];
    'C': GlyphRow := GC[R];
    'K': GlyphRow := GK[R];
    'S': GlyphRow := GS[R];
    'M': GlyphRow := GM[R];
    'A': GlyphRow := GA[R];
    'H': GlyphRow := GH[R];
  else
    GlyphRow := '00000';
  end;
end;

{ Satu sel = balok mini. Mode: 0 normal, 1 kilau, 2 hapus }
procedure DrawCell(X, Y, Mode: Integer);
var
  s: Integer;
begin
  s := Cell - 2;
  ForgetStars(X, Y, X + Cell + 3, Y + Cell + 3);
  case Mode of
    2: begin
         SetFillStyle(SolidFill, Black);
         Bar(X, Y, X + Cell + 2, Y + Cell + 2);
       end;
    1: begin
         SetFillStyle(SolidFill, White);
         Bar(X, Y, X + s, Y + s);
       end;
  else
    begin
      SetFillStyle(SolidFill, Blue);         { bayangan }
      Bar(X + 3, Y + 3, X + s + 3, Y + s + 3);
      SetFillStyle(SolidFill, LightCyan);
      Bar(X, Y, X + s, Y + s);
      SetColor(White);
      Line(X, Y, X + s, Y);
      Line(X, Y, X, Y + s);
      SetColor(Cyan);
      Line(X + 1, Y + s, X + s, Y + s);
      Line(X + s, Y + 1, X + s, Y + s);
    end;
  end;
end;

procedure DrawLetter(K, YOff, Mode: Integer);
var
  r, c: Integer;
  G: String;
begin
  for r := 1 to 7 do
  begin
    G := GlyphRow(TitleStr[K], r);
    for c := 1 to 5 do
      if G[c] = '1' then
        DrawCell(TitleX0 + ((K - 1) * 6 + c - 1) * Cell, TitleY0 + YOff + (r - 1) * Cell, Mode);
  end;
end;

{ Gambar satu kolom judul (0..TitleCols-1), normal atau berkilau. }
procedure DrawTitleColumn(Gc, Mode: Integer);
var
  K, c, r: Integer;
  G: String;
begin
  if (Gc < 0) or (Gc >= TitleCols) then Exit;
  K := Gc div 6 + 1;
  c := Gc mod 6 + 1;
  if c > 5 then Exit;
  for r := 1 to 7 do
  begin
    G := GlyphRow(TitleStr[K], r);
    if G[c] = '1' then
      DrawCell(TitleX0 + Gc * Cell, TitleY0 + (r - 1) * Cell, Mode);
  end;
end;

procedure UpdateShine;
begin
  if ShineWait > 0 then
  begin
    Dec(ShineWait);
    Exit;
  end;
  DrawTitleColumn(ShineCol - 2, 0);
  DrawTitleColumn(ShineCol, 1);
  DrawTitleColumn(ShineCol - 1, 1);
  Inc(ShineCol);
  if ShineCol > TitleCols + 2 then
  begin
    ShineCol := 0;
    ShineWait := 160;
  end;
end;

function SkipPressed: Boolean;
begin
  SkipPressed := WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) or
                 WinKeyDown(VK_ESCAPE) or WinKeyDown(VK_LBUTTON);
end;

{ Intro: huruf jatuh satu per satu lalu "mendarat". }
procedure TitleIntro;
const
  Drop: array[0..9] of Integer = (-260, -200, -145, -98, -60, -30, -10, 4, -3, 0);
var
  K, s: Integer;
  Skip: Boolean;
begin
  Skip := False;
  for K := 1 to Length(TitleStr) do
  begin
    if TitleStr[K] = ' ' then Continue;
    if not Skip then
      for s := 0 to High(Drop) do
      begin
        if TitleY0 + Drop[s] > 0 then DrawLetter(K, Drop[s], 0);
        Delay(14);
        if s < High(Drop) then
        begin
          SetFillStyle(SolidFill, Black);
          if TitleY0 + Drop[s] > 0 then
          begin
            Bar(TitleX0 + (K - 1) * 6 * Cell, TitleY0 + Drop[s],
                TitleX0 + ((K - 1) * 6 + 5) * Cell + 3, TitleY0 + Drop[s] + 7 * Cell + 3);
            DrawNebulaRect(TitleX0 + (K - 1) * 6 * Cell, TitleY0 + Drop[s],
                TitleX0 + ((K - 1) * 6 + 5) * Cell + 3, TitleY0 + Drop[s] + 7 * Cell + 3);
          end;
        end;
        if SkipPressed then Skip := True;
      end;
    DrawLetter(K, 0, 0);
    if not Skip then PlaySfx('hard');
  end;
  WaitKeysReleased;
end;

procedure Typewriter(Y: Integer; const Txt: String; Col: Integer; Animate: Boolean);
var
  i, X: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, 2);
  X := (ScreenWidth - TextWidth(Txt)) div 2;
  SetColor(Col);
  for i := 1 to Length(Txt) do
  begin
    OutTextXY(X + TextWidth(Copy(Txt, 1, i - 1)), Y, Txt[i]);
    if Animate and (Txt[i] <> ' ') then
    begin
      if i mod 3 = 0 then PlaySfx('menu');
      Delay(28);
      if SkipPressed then Animate := False;
    end;
  end;
end;

{ ================= UFO (+ sinar penarik) ================= }

procedure DrawUfoAt(X, Y: Integer);
begin
  SetFillStyle(SolidFill, LightCyan);
  SetColor(LightCyan);
  FillEllipse(X, Y - 5, 10, 9);
  SetFillStyle(SolidFill, LightGray);
  SetColor(LightGray);
  FillEllipse(X, Y + 2, 26, 6);
  SetColor(White);
  Line(X - 20, Y, X + 20, Y);
  if (AnimTick div 6) mod 2 = 0 then
  begin
    PutPixel(X - 14, Y + 3, LightCyan); PutPixel(X, Y + 4, White); PutPixel(X + 14, Y + 3, LightCyan);
  end
  else
  begin
    PutPixel(X - 14, Y + 3, White); PutPixel(X, Y + 4, LightCyan); PutPixel(X + 14, Y + 3, White);
  end;
end;

procedure DrawBeam(X, Y: Integer);
var
  r, w: Integer;
begin
  for r := 0 to 38 do
  begin
    w := 6 + r * 2 div 3;
    if ((r + AnimTick div 3) and 1) = 0 then SetLineStyle(UserBitLn, $AAAA, NormWidth)
    else SetLineStyle(UserBitLn, $5555, NormWidth);
    if (r + AnimTick div 2) mod 8 < 2 then SetColor(White) else SetColor(LightCyan);
    Line(X - w, Y + 9 + r, X + w, Y + 9 + r);
  end;
  SetLineStyle(SolidLn, 0, NormWidth);
end;

procedure UpdateUfo;
const
  Wob: array[0..7] of Integer = (0, 1, 2, 1, 0, -1, -2, -1);
begin
  SprRestore(SprUfo);
  if UfoDX = 0 then
  begin
    Dec(UfoWait);
    if UfoWait > 0 then Exit;
    if Random(2) = 0 then begin UfoX := 40; UfoDX := 3; end
    else begin UfoX := ScreenWidth - 40; UfoDX := -3; end;
    UfoBeamed := False;
    UfoHover := 0;
  end;

  if UfoHover > 0 then Dec(UfoHover)
  else
  begin
    UfoX := UfoX + UfoDX;
    { sekali per lintasan: berhenti & menembakkan sinar di tengah layar }
    if (not UfoBeamed) and (Abs(UfoX - UfoStopX) < 3) then
    begin
      UfoHover := 90;
      UfoBeamed := True;
    end;
  end;
  UfoY := UfoBand + Wob[(AnimTick div 3) mod 8];

  if (UfoX < 36) or (UfoX > ScreenWidth - 36) then
  begin
    UfoDX := 0;
    UfoWait := 200 + Random(250);
    Exit;
  end;
  if UfoHover > 10 then
  begin
    SprSave(SprUfo, UfoX - 34, UfoY - 16, 68, 66);
    DrawBeam(UfoX, UfoY);
  end
  else
    SprSave(SprUfo, UfoX - 30, UfoY - 16, 61, 28);
  DrawUfoAt(UfoX, UfoY);
end;

{ ================= pesawat + jejak asap ================= }

procedure DrawShipAt(X, Y, Dir: Integer);
var
  P: array[1..5] of PointType;
  Fin: array[1..3] of PointType;
  fl: Integer;
begin
  { api pendorong berkedip }
  if (AnimTick div 2) mod 2 = 0 then fl := 9 else fl := 5;
  SetFillStyle(SolidFill, LightCyan);
  SetColor(LightCyan);
  Fin[1].x := X - 15 * Dir; Fin[1].y := Y - 3;
  Fin[2].x := X - 15 * Dir; Fin[2].y := Y + 3;
  Fin[3].x := X - (15 + fl) * Dir; Fin[3].y := Y;
  FillPoly(3, Fin);
  PutPixel(X - 16 * Dir, Y, White);

  { badan }
  P[1].x := X - 14 * Dir; P[1].y := Y - 5;
  P[2].x := X + 8 * Dir;  P[2].y := Y - 5;
  P[3].x := X + 17 * Dir; P[3].y := Y;
  P[4].x := X + 8 * Dir;  P[4].y := Y + 5;
  P[5].x := X - 14 * Dir; P[5].y := Y + 5;
  SetFillStyle(SolidFill, LightGray);
  SetColor(White);
  FillPoly(5, P);
  { sirip & kokpit }
  Fin[1].x := X - 13 * Dir; Fin[1].y := Y - 5;
  Fin[2].x := X - 6 * Dir;  Fin[2].y := Y - 5;
  Fin[3].x := X - 15 * Dir; Fin[3].y := Y - 10;
  SetFillStyle(SolidFill, DarkGray);
  SetColor(DarkGray);
  FillPoly(3, Fin);
  SetFillStyle(SolidFill, LightCyan);
  SetColor(LightCyan);
  FillEllipse(X + 5 * Dir, Y - 1, 4, 2);
  SetColor(Blue);
  Line(X - 10 * Dir, Y + 2, X + 6 * Dir, Y + 2);
end;

procedure UpdateShip;
var
  k: Integer;
begin
  SprRestore(SprShip);

  { asap: titik abu-abu yang memudar }
  k := (SmokeHead + 1) mod 40;
  if SmokeOn[k] and (GetPixel(SmokeX[k], SmokeY[k]) = SmokeC[k]) then
    PutPixel(SmokeX[k], SmokeY[k], Black);
  SmokeOn[k] := False;
  SmokeHead := k;

  if ShipDir = 0 then
  begin
    Dec(ShipWait);
    if ShipWait > 0 then Exit;
    if Random(2) = 0 then begin ShipDir := 1; ShipX := 30; end
    else begin ShipDir := -1; ShipX := ScreenWidth - 30; end;
  end;

  ShipX := ShipX + ShipDir * 4;
  if (ShipX < 28) or (ShipX > ScreenWidth - 28) then
  begin
    ShipDir := 0;
    ShipWait := 300 + Random(400);
    Exit;
  end;

  if AnimTick mod 2 = 0 then
  begin
    SmokeX[k] := ShipX - (26 + Random(4)) * ShipDir;
    SmokeY[k] := ShipY - 1 + Random(3);
    if GetPixel(SmokeX[k], SmokeY[k]) = Black then
    begin
      if Random(3) = 0 then SmokeC[k] := LightGray else SmokeC[k] := DarkGray;
      PutPixel(SmokeX[k], SmokeY[k], SmokeC[k]);
      SmokeOn[k] := True;
    end;
  end;

  SprSave(SprShip, ShipX - 26, ShipY - 11, 53, 22);
  DrawShipAt(ShipX, ShipY, ShipDir);
end;

{ ================= asteroid berputar ================= }

procedure InitAsteroids;
var
  a, k: Integer;
begin
  for a := 1 to 2 do
  begin
    AstX[a] := ScreenWidth * (8 + a * 9) div 100;
    AstY[a] := ScreenHeight * (64 + a * 10) div 100;
    if a = 1 then begin AstVX[a] := 0.35; AstVY[a] := 0.12; AstSpin[a] := 1.6; end
    else begin AstVX[a] := -0.25; AstVY[a] := -0.08; AstSpin[a] := -1.1; end;
    AstAng[a] := Random(360);
    for k := 1 to 7 do AstRad[a, k] := 8 + Random(6) + (2 - a) * 3;
  end;
end;

procedure UpdateAsteroids;
var
  a, k, cx, cy: Integer;
  P: array[1..7] of PointType;
  ang: Single;
begin
  for a := 1 to 2 do
  begin
    SprRestore(SprAst[a]);
    AstX[a] := AstX[a] + AstVX[a];
    AstY[a] := AstY[a] + AstVY[a];
    AstAng[a] := AstAng[a] + AstSpin[a];
    { tetap di wilayah kiri-bawah }
    if AstX[a] < ScreenWidth * 4 div 100 then AstX[a] := ScreenWidth * 30 div 100;
    if AstX[a] > ScreenWidth * 30 div 100 then AstX[a] := ScreenWidth * 4 div 100;
    if AstY[a] < ScreenHeight * 62 div 100 then AstY[a] := ScreenHeight * 90 div 100;
    if AstY[a] > ScreenHeight * 90 div 100 then AstY[a] := ScreenHeight * 62 div 100;

    cx := Round(AstX[a]); cy := Round(AstY[a]);
    for k := 1 to 7 do
    begin
      ang := (AstAng[a] + k * 360 / 7) * Pi / 180;
      P[k].x := cx + Round(AstRad[a, k] * Cos(ang));
      P[k].y := cy + Round(AstRad[a, k] * Sin(ang));
    end;
    SprSave(SprAst[a], cx - 20, cy - 20, 41, 41);
    SetFillStyle(SolidFill, DarkGray);
    SetColor(LightGray);
    FillPoly(7, P);
    { kawah kecil ikut berputar }
    ang := AstAng[a] * Pi / 180;
    PutPixel(cx + Round(4 * Cos(ang)), cy + Round(4 * Sin(ang)), Black);
    PutPixel(cx - Round(3 * Sin(ang)), cy + Round(3 * Cos(ang)), LightGray);
  end;
end;

{ ================= satelit buatan di dekat bulan ================= }

procedure UpdateSatellite;
var
  rad: Single;
  x, y: Integer;
  Behind: Boolean;
begin
  SprRestore(SprSat);
  Sat2A := Sat2A + 1.0;
  if Sat2A >= 360 then Sat2A := Sat2A - 360;
  rad := Sat2A * Pi / 180;
  x := MoonCx + Round(MoonR * 1.9 * Cos(rad));
  y := MoonCy - Round(MoonR * 0.55 * Sin(rad)) + MoonR div 4;
  Behind := (Sin(rad) > 0) and (Sqr(x - MoonCx) + Sqr(y - MoonCy) < Sqr(MoonR + 8));
  if Behind then Exit;

  SprSave(SprSat, x - 13, y - 8, 27, 16);
  { panel surya }
  SetFillStyle(SolidFill, Blue);
  Bar(x - 11, y - 2, x - 4, y + 2);
  Bar(x + 4, y - 2, x + 11, y + 2);
  SetColor(Cyan);
  Rectangle(x - 11, y - 2, x - 4, y + 2);
  Rectangle(x + 4, y - 2, x + 11, y + 2);
  { badan + antena berkedip }
  SetFillStyle(SolidFill, LightGray);
  Bar(x - 3, y - 3, x + 3, y + 3);
  SetColor(LightGray);
  Line(x, y - 3, x, y - 6);
  if (AnimTick div 15) mod 2 = 0 then PutPixel(x, y - 7, White) else PutPixel(x, y - 7, DarkGray);
end;

{ ================= hujan meteor + judul bereaksi ================= }

procedure SpawnMeteor;
var
  m: Integer;
begin
  for m := 1 to MaxMeteors do
    if not MetOn[m] then
    begin
      MetOn[m] := True;
      MetX[m] := ScreenWidth * (0.05 + Random * 0.85);
      MetY[m] := 10 + Random(ScreenHeight div 8);
      MetDX[m] := 6 + Random * 4;
      MetDY[m] := 2.5 + Random * 2;
      if MetX[m] > ScreenWidth / 2 then MetDX[m] := -MetDX[m];
      Exit;
    end;
end;

function HitsTitle(x, y: Integer; var Col: Integer): Boolean;
begin
  HitsTitle := False;
  if (x < TitleX0) or (x >= TitleX0 + TitleCols * Cell) or
     (y < TitleY0) or (y >= TitleY0 + 7 * Cell) then Exit;
  Col := (x - TitleX0) div Cell;
  HitsTitle := True;
end;

procedure UpdateMeteors;
var
  m, k, j, x, y, c, col: Integer;
begin
  { jadwal: sesekali satu meteor, kadang hujan 4 sekaligus }
  Dec(MeteorWait);
  if MeteorWait <= 0 then
  begin
    if Random(4) = 0 then
    begin
      for k := 1 to 4 do SpawnMeteor;
      MeteorWait := 500 + Random(300);
    end
    else
    begin
      SpawnMeteor;
      MeteorWait := 150 + Random(200);
    end;
  end;

  for m := 1 to MaxMeteors do
  begin
    { hapus titik jejak tertua }
    k := (MetHead[m] + 1) mod MetTrail;
    if MetPOn[m, k] and (GetPixel(MetPX[m, k], MetPY[m, k]) = MetPC[m, k]) then
      PutPixel(MetPX[m, k], MetPY[m, k], Black);
    MetPOn[m, k] := False;
    MetHead[m] := k;
    if not MetOn[m] then Continue;

    MetX[m] := MetX[m] + MetDX[m];
    MetY[m] := MetY[m] + MetDY[m];
    x := Round(MetX[m]); y := Round(MetY[m]);
    if (x < 4) or (x > ScreenWidth - 4) or (y > ScreenHeight * 6 div 10) then
    begin
      MetOn[m] := False;
      Continue;
    end;
    if HitsTitle(x, y, col) then
    begin
      { meteor menabrak judul: satu kolom balok berkilat }
      MetOn[m] := False;
      if TitleFlashT > 0 then DrawTitleColumn(TitleFlashCol, 0);
      TitleFlashCol := col;
      TitleFlashT := 8;
      DrawTitleColumn(col, 1);
      Continue;
    end;
    if (not InStarBlock(x, y)) and (GetPixel(x, y) = Black) then
    begin
      PutPixel(x, y, White);
      MetPX[m, k] := x; MetPY[m, k] := y; MetPC[m, k] := White; MetPOn[m, k] := True;
    end;
    { redupkan ekor }
    for j := 1 to MetTrail - 1 do
    begin
      c := (k + MetTrail - j) mod MetTrail;
      if MetPOn[m, c] then
      begin
        if j < 3 then x := White else if j < 6 then x := LightGray else x := DarkGray;
        if (MetPC[m, c] <> x) and (GetPixel(MetPX[m, c], MetPY[m, c]) = MetPC[m, c]) then
        begin
          PutPixel(MetPX[m, c], MetPY[m, c], x);
          MetPC[m, c] := x;
        end;
      end;
    end;
  end;

  if TitleFlashT > 0 then
  begin
    Dec(TitleFlashT);
    if TitleFlashT = 0 then DrawTitleColumn(TitleFlashCol, 0);
  end;
end;

{ ================= transisi warp ================= }

procedure WarpTransition;
var
  f, i, ox, oy, nx, ny, c: Integer;
  dz: Single;
begin
  PlaySfx('levelup');
  for f := 1 to 42 do
  begin
    dz := 0.006 + f * 0.0015;
    for i := 1 to WarpCount do
    begin
      ox := WarpCX + Round(WX[i] / WZ[i] * 0.35);
      oy := WarpCY + Round(WY[i] / WZ[i] * 0.35);
      WZ[i] := WZ[i] - dz;
      if WZ[i] <= 0.03 then begin ResetStar(i, True); Continue; end;
      nx := WarpCX + Round(WX[i] / WZ[i] * 0.35);
      ny := WarpCY + Round(WY[i] / WZ[i] * 0.35);
      if WZ[i] < 0.2 then c := White else if WZ[i] < 0.5 then c := LightCyan else c := Cyan;
      SetColor(c);
      Line(ox, oy, nx, ny);
    end;
    if f > 30 then
    begin
      { kilatan penutup }
      SetFillStyle(SolidFill, Blue);
      Bar(WarpCX - (f - 30) * 80, 0, WarpCX + (f - 30) * 80, ScreenHeight);
    end;
    Delay(16);
  end;
  ClearDevice;
end;

{ ================= tombol neon ================= }

function PulseColor(Phase: Integer): Integer;
begin
  case Phase mod 6 of
    0, 4: PulseColor := LightCyan;
    1, 2, 3: PulseColor := White;
  else
    PulseColor := Cyan;
  end;
end;

{ Panah kiri-kanan tombol terpilih. Offset memantul 0..4 piksel. }
procedure DrawSelArrows(L, T, R, B, Offset: Integer);
var
  my: Integer;
  Tri: array[1..3] of PointType;
begin
  my := (T + B) div 2;
  SetFillStyle(SolidFill, Black);
  Bar(L - 40, my - 10, L - 10, my + 10);
  Bar(R + 10, my - 10, R + 40, my + 10);
  SetFillStyle(SolidFill, White);
  SetColor(White);
  Tri[1].x := L - 34 + Offset; Tri[1].y := my - 8;
  Tri[2].x := L - 34 + Offset; Tri[2].y := my + 8;
  Tri[3].x := L - 20 + Offset; Tri[3].y := my;
  FillPoly(3, Tri);
  Tri[1].x := R + 34 - Offset; Tri[1].y := my - 8;
  Tri[2].x := R + 34 - Offset; Tri[2].y := my + 8;
  Tri[3].x := R + 20 - Offset; Tri[3].y := my;
  FillPoly(3, Tri);
end;

{ Gambar tombol tanpa menghapus area dulu (langsung ditimpa), supaya tidak berkedip. }
procedure NeonButton(L, T, R, B: Integer; const Txt: String; Sel: Boolean; Phase: Integer);
var
  tx, ty, my: Integer;
begin
  ForgetStars(L - 42, T - 4, R + 42, B + 4);
  SetTextStyle(DefaultFont, HorizDir, 2);
  tx := (L + R - TextWidth(Txt)) div 2;
  ty := (T + B - TextHeight(Txt)) div 2;
  my := (T + B) div 2;

  if Sel then
  begin
    SetFillStyle(SolidFill, Blue);
    Bar(L + 1, T + 1, R - 1, B - 1);
    SetColor(LightBlue);
    Line(L + 3, T + 3, R - 3, T + 3);
    SetColor(PulseColor(Phase));
    Rectangle(L, T, R, B);
    Rectangle(L - 2, T - 2, R + 2, B + 2);
    DrawSelArrows(L, T, R, B, 0);
    SetColor(Black);
    OutTextXY(tx + 2, ty + 2, Txt);
    SetColor(White);
    OutTextXY(tx, ty, Txt);
  end
  else
  begin
    SetFillStyle(SolidFill, Black);
    Bar(L + 1, T + 1, R - 1, B - 1);
    Bar(L - 40, my - 10, L - 3, my + 10);
    Bar(R + 3, my - 10, R + 40, my + 10);
    SetColor(Black);
    Rectangle(L - 2, T - 2, R + 2, B + 2);
    SetColor(DarkGray);
    Rectangle(L, T, R, B);
    SetColor(Cyan);
    Line(L, T, L + 10, T); Line(L, T, L, T + 10);
    Line(R, B, R - 10, B); Line(R, B, R, B - 10);
    SetColor(LightGray);
    OutTextXY(tx, ty, Txt);
  end;
end;

procedure DrawMenuButtons(Phase: Integer);
var
  k: Integer;
begin
  for k := 0 to High(MItems) do
    if MItems[k] <> '' then
      NeonButton(MBtnL, MTop[k], MBtnR, MTop[k] + MBtnH, MItems[k], k = MSel, Phase);
end;

{ Animasi denyut: hanya bingkai & panah, teks tidak disentuh. }
procedure PulseSelected;
const
  Bounce: array[0..7] of Integer = (0, 1, 2, 3, 4, 3, 2, 1);
var
  L, T, R, B: Integer;
begin
  L := MBtnL; R := MBtnR; T := MTop[MSel]; B := T + MBtnH;
  if AnimTick mod 5 = 0 then
  begin
    SetColor(PulseColor(AnimTick div 5));
    Rectangle(L, T, R, B);
    Rectangle(L - 2, T - 2, R + 2, B + 2);
  end;
  if AnimTick mod 4 = 0 then
    DrawSelArrows(L, T, R, B, Bounce[(AnimTick div 4) mod 8]);
end;

{ ================= loop animasi ================= }

procedure AnimateFrame;
begin
  Inc(AnimTick);
  UpdateWarp;
  MusicTick;
  if MenuOn then PulseSelected;

  if (BlinkText <> '') and (AnimTick mod 30 = 0) then
  begin
    ForgetStars(0, BlinkY - 2, ScreenWidth, BlinkY + 10);
    if (AnimTick div 30) mod 2 = 0 then CenterText(BlinkY, BlinkText, LightCyan, 1)
    else CenterText(BlinkY, BlinkText, DarkGray, 1);
  end;

  case AnimMode of
    AnimTitle:
      begin
        UpdateNebula;
        UpdateTwinkles;
        UpdateShine;
        UpdateMeteors;
        UpdateUfo;
        UpdateShip;
        UpdateAsteroids;
        UpdateSatellite;
        UpdatePlanetAnim;
      end;
    AnimFireworks:
      begin
        if AnimTick mod 24 = 1 then
        begin
          SpawnBurst(80 + Random(ScreenWidth - 160), ParticleMinY + 30 + Random(60),
                     LightCyan, 34, 4);
          PlaySfx('brick');
        end;
        UpdateParticles;
      end;
    AnimEmbers:
      begin
        if AnimTick mod 6 = 0 then
          SpawnBurst(30 + Random(ScreenWidth - 60), ParticleMinY, LightRed, 3, 1);
        UpdateParticles;
      end;
  end;
end;

procedure PrepareScreen;
var
  k: Integer;
begin
  ClearDevice;
  CalcDimensions;
  FocusWindow;
  ClearParticles;
  ParticleRespectBricks := False;
  AnimTick := 0;
  AnimMode := AnimNone;
  MenuOn := False;
  BlinkText := '';
  for k := 0 to High(MItems) do MItems[k] := '';
  BlockN := 0;
  PlanetOn := False;
  SprUfo.Saved := False; SprShip.Saved := False; SprSat.Saved := False;
  SprAst[1].Saved := False; SprAst[2].Saved := False;
  for k := 1 to MaxMeteors do
  begin
    MetOn[k] := False;
    MetHead[k] := 0;
  end;
  FillChar(MetPOn, SizeOf(MetPOn), 0);
  TitleFlashT := 0;
  MeteorWait := 90;
  for k := 0 to 39 do SmokeOn[k] := False;
  for k := 0 to 23 do NebSparkOn[k] := False;
  SmokeHead := 0; NebSparkHead := 0;
  ShipDir := 0; ShipWait := 150;
  SlideButtons := False;
  LastHoverX := -1;
  LastHoverY := -1;
  InitWarp;
end;

{ ================= menu bersama ================= }

{ Daftar tombol vertikal; kembalikan indeks pilihan. EscIndex = pilihan bila ESC. }
function HoverIndex(Count: Integer): Integer;
var
  Pt: POINT;
  hWin: HWND;
  k: Integer;
begin
  HoverIndex := -1;
  hWin := FindWindow(nil, 'Graph window application');
  if hWin = 0 then Exit;
  GetCursorPos(Pt);
  ScreenToClient(hWin, Pt);
  if (Pt.x = LastHoverX) and (Pt.y = LastHoverY) then Exit;   { hanya saat mouse bergerak }
  if LastHoverX = -1 then
  begin
    { frame pertama: catat posisi saja, jangan langsung memilih }
    LastHoverX := Pt.x; LastHoverY := Pt.y;
    Exit;
  end;
  LastHoverX := Pt.x; LastHoverY := Pt.y;
  for k := 0 to Count - 1 do
    if (Pt.x >= MBtnL) and (Pt.x <= MBtnR) and (Pt.y >= MTop[k]) and (Pt.y <= MTop[k] + MBtnH) then
      HoverIndex := k;
end;

function RunMenu(const Items: array of String; Top, EscIndex: Integer): Integer;
var
  Count, OldSel, k, Gap, Dir, HeldDir: Integer;
  Confirmed: Boolean;
  FrameStart, HoldUntil: QWord;
begin
  Count := Length(Items);
  MBtnH := 44;
  Gap := 14;
  MBtnL := (ScreenWidth - ScreenWidth div 4) div 2;
  MBtnR := MBtnL + ScreenWidth div 4;
  for k := 0 to High(MItems) do MItems[k] := '';
  for k := 0 to Count - 1 do
  begin
    MItems[k] := Items[k];
    MTop[k] := Top + k * (MBtnH + Gap);
  end;

  AddStarBlock(MBtnL - 44, MTop[0] - 6, MBtnR + 44, MTop[Count - 1] + MBtnH + 6);
  MSel := 0;
  OldSel := -1;
  Confirmed := False;
  MenuOn := True;
  WaitKeysReleased;

  { tombol meluncur masuk satu per satu dari bawah }
  if SlideButtons then
  begin
    for k := 0 to Count - 1 do
      for Dir := 8 downto 0 do
      begin
        Gap := MTop[k] + Dir * Dir;
        BeginFrame;
        NeonButton(MBtnL, Gap, MBtnR, Gap + MBtnH, MItems[k], k = 0, 1);
        AnimateFrame;
        EndFrame;
        Delay(14);
        if Dir > 0 then
        begin
          SetFillStyle(SolidFill, Black);
          Bar(MBtnL - 42, Gap - 4, MBtnR + 42, Gap + MBtnH + 4);
        end;
      end;
    SlideButtons := False;
    OldSel := 0;
  end;
  HeldDir := 0;
  HoldUntil := 0;
  repeat
    FrameStart := GetTickCount64;
    CheckWindowAlive;

    { hover mouse ikut memilih tombol }
    k := HoverIndex(Count);
    if k >= 0 then MSel := k;

    { panah: sekali tekan = pindah satu; ditahan = ulang otomatis }
    Dir := 0;
    if WinKeyDown(VK_UP) or WinKeyDown(Ord('W')) then Dir := -1
    else if WinKeyDown(VK_DOWN) or WinKeyDown(Ord('S')) then Dir := 1;
    if Dir = 0 then HeldDir := 0
    else if (Dir <> HeldDir) or (GetTickCount64 >= HoldUntil) then
    begin
      if Dir <> HeldDir then HoldUntil := GetTickCount64 + 380
      else HoldUntil := GetTickCount64 + 110;
      HeldDir := Dir;
      MSel := (MSel + Count + Dir) mod Count;
    end;

    if MSel <> OldSel then
    begin
      BeginFrame;
      if OldSel >= 0 then
      begin
        PlaySfx('menu');
        NeonButton(MBtnL, MTop[OldSel], MBtnR, MTop[OldSel] + MBtnH, MItems[OldSel], False, 0);
      end
      else
        DrawMenuButtons(0);
      NeonButton(MBtnL, MTop[MSel], MBtnR, MTop[MSel] + MBtnH, MItems[MSel], True, 1);
      EndFrame;
      OldSel := MSel;
    end;

    for k := 0 to Count - 1 do
      if MouseClickIn(MBtnL, MTop[k], MBtnR, MTop[k] + MBtnH) then
      begin
        MSel := k;
        Confirmed := True;
      end;

    if WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) then Confirmed := True;
    if WinKeyDown(VK_ESCAPE) and (EscIndex >= 0) then
    begin
      MSel := EscIndex;
      Confirmed := True;
    end;
    if WinKeyDown(Ord('M')) then
    begin
      ToggleMute;
      while WinKeyDown(Ord('M')) do Delay(10);
    end;

    if not Confirmed then
    begin
      { kunci penggambaran: jendela tidak di-refresh di tengah frame (anti kedip) }
      BeginFrame;
      AnimateFrame;
      EndFrame;
      { jaga ~60 fps stabil }
      while GetTickCount64 - FrameStart < 16 do Sleep(1);
    end;
  until Confirmed;

  MenuOn := False;
  PlaySfx('select');
  WaitKeysReleased;
  RunMenu := MSel;
end;

{ Panel kaca gelap dengan sudut neon. }
procedure SpacePanel(L, T, R, B, Accent: Integer; const Head: String);
begin
  AddStarBlock(L, T, R, B);
  SetFillStyle(SolidFill, Black);
  Bar(L, T, R, B);
  SetColor(DarkGray);
  Rectangle(L, T, R, B);
  SetColor(Accent);
  Line(L, T, L + 24, T); Line(L, T, L, T + 24);
  Line(R, T, R - 24, T); Line(R, T, R, T + 24);
  Line(L, B, L + 24, B); Line(L, B, L, B - 24);
  Line(R, B, R - 24, B); Line(R, B, R, B - 24);
  SetTextStyle(DefaultFont, HorizDir, 2);
  SetColor(Accent);
  OutTextXY((L + R - TextWidth(Head)) div 2, T + 14, Head);
  SetColor(DarkGray);
  Line(L + 20, T + 40, R - 20, T + 40);
end;

{ ================= layar-layar ================= }

{ Tuts keyboard kecil. Mengembalikan lebar yang dipakai. }
function KeyCap(X, Y: Integer; const Txt: String): Integer;
var
  w: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, 2);
  w := TextWidth(Txt) + 22;
  if w < 40 then w := 40;
  SetFillStyle(SolidFill, DarkGray);
  Bar(X + 2, Y + 4, X + w + 2, Y + 36);          { bayangan tuts }
  SetFillStyle(SolidFill, Black);
  Bar(X, Y, X + w, Y + 32);
  SetColor(LightGray);
  Rectangle(X, Y, X + w, Y + 32);
  SetColor(LightCyan);
  Line(X + 1, Y + 1, X + w - 1, Y + 1);
  SetColor(White);
  OutTextXY(X + (w - TextWidth(Txt)) div 2 + 1, Y + 9, Txt);
  KeyCap := w;
end;

{ Satu baris kontrol: deretan tuts (dipisah '|') lalu keterangan. }
procedure ControlRow(X, Y, DescX: Integer; const Keys, Desc: String);
var
  Rest, K: String;
  p: Integer;
begin
  Rest := Keys;
  while Rest <> '' do
  begin
    p := Pos('|', Rest);
    if p = 0 then begin K := Rest; Rest := ''; end
    else begin K := Copy(Rest, 1, p - 1); Delete(Rest, 1, p); end;
    if K = '/' then
    begin
      SetTextStyle(DefaultFont, HorizDir, 2);
      SetColor(DarkGray);
      OutTextXY(X - 2, Y + 9, '/');
      X := X + 18;
    end
    else
      X := X + KeyCap(X, Y, K) + 8;
  end;
  SetTextStyle(DefaultFont, HorizDir, 2);
  SetColor(LightGray);
  OutTextXY(DescX, Y + 9, Desc);
end;

procedure LegendRow(IconX, Y, TextX: Integer; const Title, Sub: String);
begin
  SetTextStyle(DefaultFont, HorizDir, 2);
  SetColor(White);
  OutTextXY(TextX, Y, Title);
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(LightGray);
  OutTextXY(TextX, Y + 22, Sub);
end;

{ lebar deretan tuts (sama persis dengan yang digambar ControlRow) }
function KeysWidth(const Keys: String): Integer;
var
  Rest, K: String;
  p, w, kw: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, 2);
  Rest := Keys; w := 0;
  while Rest <> '' do
  begin
    p := Pos('|', Rest);
    if p = 0 then begin K := Rest; Rest := ''; end
    else begin K := Copy(Rest, 1, p - 1); Delete(Rest, 1, p); end;
    if K = '/' then w := w + 18
    else
    begin
      kw := TextWidth(K) + 22;
      if kw < 40 then kw := 40;
      w := w + kw + 8;
    end;
  end;
  KeysWidth := w;
end;

{ chip tips: label berwarna + keterangan, rata tengah dalam kotak }
procedure TipChip(L, T, R, B: Integer; const Head, Txt: String; Col: Integer);
var
  w: Integer;
begin
  AddStarBlock(L, T, R, B);
  SetFillStyle(SolidFill, Black);
  Bar(L, T, R, B);
  SetColor(DarkGray);
  Rectangle(L, T, R, B);
  SetColor(Col);
  Line(L, T, L, B); Line(L + 1, T, L + 1, B);
  SetTextStyle(DefaultFont, HorizDir, 1);
  w := TextWidth(Head) + 12 + TextWidth(Txt);
  SetColor(Col);
  OutTextXY((L + R - w) div 2, (T + B) div 2 - 3, Head);
  SetColor(LightGray);
  OutTextXY((L + R - w) div 2 + TextWidth(Head) + 12, (T + B) div 2 - 3, Txt);
end;

{ ilustrasi mini arena: balok, lintasan bola, paddle kapal, cakrawala planet }
procedure MissionArt(L, T, R, B: Integer);
var
  i, j, bw, bh, cx, k, px, py, pw: Integer;
  x0, y0, x1, y1, tt: Single;
begin
  SetColor(DarkGray);
  Rectangle(L, T, R, B);
  bw := (R - L - 20) div 6; bh := 14;
  for i := 1 to 3 do
    for j := 1 to 6 do
      if not ((i = 3) and ((j = 2) or (j = 5))) then
        DrawBrickAt(L + 10 + (j - 1) * bw + 2, T + 12 + (i - 1) * (bh + 4), bw - 4, bh, 1, i * 2);
  { planet }
  SetColor(LightCyan);
  Arc((L + R) div 2, B + (R - L) * 2, 83, 97, (R - L) * 2 + 10);
  SetColor(Blue);
  Arc((L + R) div 2, B + (R - L) * 2, 84, 96, (R - L) * 2 + 6);
  { paddle }
  pw := (R - L) div 4; cx := L + (R - L) * 40 div 100;
  py := B - 34;
  SetFillStyle(SolidFill, DarkGray); SetColor(DarkGray);
  Bar(cx - pw div 2, py, cx + pw div 2, py + 8);
  SetFillStyle(SolidFill, LightGray);
  Bar(cx - pw div 2 + 4, py, cx + pw div 2 - 4, py + 2);
  SetFillStyle(SolidFill, LightCyan);
  Bar(cx - pw div 4, py + 4, cx + pw div 4, py + 6);
  { lintasan bola putus-putus: paddle -> balok -> dinding }
  x0 := cx; y0 := py - 6; x1 := L + (R - L) * 70 div 100; y1 := T + 12 + 3 * (bh + 4);
  for k := 0 to 16 do
  begin
    tt := k / 16;
    px := Round(x0 + (x1 - x0) * tt); py := Round(y0 + (y1 - y0) * tt);
    PutPixel(px, py, Cyan); PutPixel(px + 1, py, Cyan);
  end;
  for k := 0 to 8 do
  begin
    tt := k / 8;
    px := Round(x1 + (R - 8 - x1) * tt); py := Round(y1 + 40 * tt);
    PutPixel(px, py, Blue);
  end;
  SetFillStyle(SolidFill, White); SetColor(LightCyan);
  FillEllipse(Round(x0 + (x1 - x0) * 0.55), Round(y0 + (y1 - y0) * 0.55), 5, 5);
end;

procedure StepRow(X, Y, N: Integer; const Txt, Sub: String);
begin
  SetColor(Cyan);
  Rectangle(X, Y, X + 26, Y + 26);
  SetTextStyle(DefaultFont, HorizDir, 2);
  SetColor(LightCyan);
  OutTextXY(X + 6, Y + 6, IntToStr(N));
  SetColor(White);
  OutTextXY(X + 40, Y, Txt);
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(DarkGray);
  OutTextXY(X + 40, Y + 20, Sub);
end;

procedure ShowSettingsScreen;
const
  NK = 6;
  Keys: array[1..NK] of String = ('A|D', #27'|'#26, 'MOUSE', 'SPASI|/|KLIK', 'P|/|ESC', 'M');
  Descs: array[1..NK] of String = ('Gerak', 'Gerak', 'Ikut mouse', 'Luncur', 'Jeda', 'Suara');
var
  M, Gap, W, L, T, B, k, y, Rh, ix, kw, dw, dx, cw, iconW: Integer;
  Col: array[1..3] of Integer;
begin
  PrepareScreen;
  DrawHudCorners(Cyan);
  ShadowTitle(ScreenHeight div 16, 'CARA BERMAIN', LightCyan, Blue, 5);
  CenterText(ScreenHeight div 16 + 56, 'B R I E F I N G   M I S I', DarkGray, 1);

  M := ScreenWidth div 20;
  Gap := 20;
  W := (ScreenWidth - 2 * M - 2 * Gap) div 3;
  for k := 1 to 3 do Col[k] := M + (k - 1) * (W + Gap);
  T := ScreenHeight div 16 + 86;
  B := ScreenHeight - 184;

  { ---- kolom 1: misi ---- }
  L := Col[1];
  SpacePanel(L, T, L + W, B, LightCyan, 'MISI');
  MissionArt(L + 20, T + 56, L + W - 20, T + 56 + (B - T) * 42 div 100);
  y := T + 56 + (B - T) * 42 div 100 + 22;
  Rh := (B - 16 - y) div 3;
  StepRow(L + 22, y, 1, 'Luncurkan bola', 'dari kapal di atas planet');
  StepRow(L + 22, y + Rh, 2, 'Pecahkan balok', 'bersihkan semua sektor');
  StepRow(L + 22, y + Rh * 2, 3, 'Jaga bolanya', 'jangan sampai jatuh ke planet');

  { ---- kolom 2: kontrol ---- }
  L := Col[2];
  SpacePanel(L, T, L + W, B, LightCyan, 'KONTROL');
  kw := 0;
  for k := 1 to NK do if KeysWidth(Keys[k]) > kw then kw := KeysWidth(Keys[k]);
  SetTextStyle(DefaultFont, HorizDir, 2);
  dw := 0;
  for k := 1 to NK do if TextWidth(Descs[k]) > dw then dw := TextWidth(Descs[k]);
  ix := L + (W - (kw + 12 + dw)) div 2;
  dx := ix + kw + 12;
  Rh := (B - T - 72) div NK;
  for k := 1 to NK do
  begin
    y := T + 62 + (k - 1) * Rh + (Rh - 36) div 2;
    ControlRow(ix, y, dx, Keys[k], Descs[k]);
  end;

  { ---- kolom 3: balok & power-up ---- }
  L := Col[3];
  SpacePanel(L, T, L + W, B, LightCyan, 'BALOK & POWER-UP');
  iconW := 76;
  ix := L + 24;
  Rh := (B - T - 66) div 7;
  for k := 0 to 6 do
  begin
    y := T + 60 + k * Rh + (Rh - 26) div 2;
    case k of
      0: begin DrawBrickAt(ix, y, iconW, 24, 1, 5); LegendRow(ix, y - 2, ix + iconW + 20, 'Balok biasa', 'pecah dalam 1 pukulan'); end;
      1: begin DrawBrickAt(ix, y, iconW, 24, 2, 1); LegendRow(ix, y - 2, ix + iconW + 20, 'Balok keras', 'butuh 2 pukulan'); end;
      2: begin DrawBrickAt(ix, y, iconW, 24, 3, 1); LegendRow(ix, y - 2, ix + iconW + 20, 'Balok baja', 'tidak bisa dihancurkan'); end;
      3: begin DrawCapsuleAt(ix + iconW div 2, y + 12, 1); LegendRow(ix, y - 2, ix + iconW + 20, 'Paddle lebar', '1,5x selama 12 detik'); end;
      4: begin DrawCapsuleAt(ix + iconW div 2, y + 12, 2); LegendRow(ix, y - 2, ix + iconW + 20, '+1 Nyawa', 'nyawa penuh = +250 skor'); end;
      5: begin DrawCapsuleAt(ix + iconW div 2, y + 12, 3); LegendRow(ix, y - 2, ix + iconW + 20, 'Bola lambat', 'melambat selama 10 detik'); end;
      6: begin DrawCapsuleAt(ix + iconW div 2, y + 12, 4); LegendRow(ix, y - 2, ix + iconW + 20, 'Multi-ball', 'bola membelah jadi 3'); end;
    end;
  end;

  { ---- chip tips sejajar dengan kolom ---- }
  cw := W;
  TipChip(Col[1], B + 14, Col[1] + cw, B + 48, 'COMBO', 'balok beruntun = skor x5', Yellow);
  TipChip(Col[2], B + 14, Col[2] + cw, B + 48, 'SEKTOR BERSIH', '+1 nyawa bonus', LightMagenta);
  TipChip(Col[3], B + 14, Col[3] + cw, B + 48, 'PANTULAN', 'ujung paddle = miring', LightCyan);

  RunMenu(['KEMBALI'], ScreenHeight - 108, 0);
end;

procedure ShowOpeningScreen;
var
  Choice, SubY, MenuTop: Integer;
  FirstTime: Boolean;
begin
  PlayMusic('menu');
  FirstTime := True;
  repeat
    PrepareScreen;

    { tata letak }
    Cell := (ScreenWidth * 6 div 10) div TitleCols;
    if Cell < 6 then Cell := 6;
    TitleX0 := (ScreenWidth - TitleCols * Cell) div 2;
    TitleY0 := ScreenHeight div 7;
    SubY := TitleY0 + 7 * Cell + 26;
    MenuTop := ScreenHeight * 56 div 100;
    UfoBand := MenuTop - 72;
    WarpCY := TitleY0 + 7 * Cell div 2;
    ShipY := TitleY0 - 55;
    if ShipY < 40 then ShipY := 40;

    InitNebula;
    DrawNebula;
    if FirstTime then RevealMs := 8;
    DrawMoon(ScreenWidth div 8, ScreenHeight * 2 div 5, ScreenHeight div 16);
    DrawPlanet(ScreenWidth - ScreenHeight div 4 - 50, ScreenHeight - ScreenHeight div 8 - 70, ScreenHeight div 8);
    RevealMs := 0;
    DrawHudCorners(Cyan);

    { judul }
    if FirstTime then TitleIntro
    else for Choice := 1 to Length(TitleStr) do
      if TitleStr[Choice] <> ' ' then DrawLetter(Choice, 0, 0);
    ShineCol := 0;
    ShineWait := 20;

    Typewriter(SubY, 'A R C A D E   E D I T I O N', LightGray, FirstTime);
    SetColor(Cyan);
    Line(ScreenWidth div 2 - 160, SubY + 28, ScreenWidth div 2 + 160, SubY + 28);
    SetColor(Blue);
    Line(ScreenWidth div 2 - 100, SubY + 31, ScreenWidth div 2 + 100, SubY + 31);

    if HighScore > 0 then
      CenterText(SubY + 46, 'REKOR TERTINGGI  ' + IntToStr(HighScore), LightCyan, 1);

    BlinkText := '- TEKAN  ENTER  UNTUK  MULAI -';
    BlinkY := ScreenHeight - 62;
    CenterText(ScreenHeight - 36, 'PANAH ATAS / BAWAH  |  klik mouse  |  M = suara', DarkGray, 1);

    InitAsteroids;
    InitTwinkles;

    UfoDX := 0;
    UfoWait := 60;
    UfoStopX := ScreenWidth * (30 + Random(40)) div 100;
    AnimMode := AnimTitle;
    SlideButtons := FirstTime;
    FirstTime := False;

    Choice := RunMenu(['MULAI MISI', 'CARA BERMAIN', 'KELUAR'], MenuTop, 2);
    if Choice = 0 then WarpTransition;
    case Choice of
      1: ShowSettingsScreen;
      2: begin
           DoneSound;
           CloseGraph;
           Halt;
         end;
    end;
  until Choice = 0;

  ClearDevice;
end;

{ ================= layar hasil (game over / menang) ================= }

{ Angka besar di tengah kartu statistik. }
procedure StatValue(L, T, R, B: Integer; const Value: String; Col: Integer);
var
  y: Integer;
begin
  SetFillStyle(SolidFill, Black);
  Bar(L + 2, T + 34, R - 2, B - 10);
  SetTextStyle(DefaultFont, HorizDir, 4);
  y := T + 34 + (B - 10 - T - 34 - TextHeight('0')) div 2;
  SetColor(Col);
  OutTextXY((L + R - TextWidth(Value)) div 2, y, Value);
end;

{ Kartu statistik: label kecil di atas, angka besar di tengah. }
procedure StatCard(L, T, R, B: Integer; const Lbl, Value: String; Accent, ValCol: Integer);
begin
  AddStarBlock(L - 2, T - 2, R + 2, B + 2);
  SetFillStyle(SolidFill, Black);
  Bar(L, T, R, B);
  SetColor(DarkGray);
  Rectangle(L, T, R, B);
  SetColor(Accent);
  Line(L, T, L + 16, T); Line(L, T, L, T + 16);
  Line(R, B, R - 16, B); Line(R, B, R, B - 16);
  Line((L + R) div 2 - 24, B, (L + R) div 2 + 24, B);
  SetTextStyle(DefaultFont, HorizDir, 1);
  SetColor(Accent);
  OutTextXY((L + R - TextWidth(Lbl)) div 2, T + 16, Lbl);
  StatValue(L, T, R, B, Value, ValCol);
end;

{ Susun layar hasil; True bila pemain memilih MAIN LAGI. }
function ResultScreen(Win: Boolean): Boolean;
const
  N = 3;
var
  Accent, Dk, k, cw, gap, x0, T, B, cy, f, ty: Integer;
  Lbls, Vals: array[1..N] of String;
  Title, Sub: String;
begin
  StopMusic;
  if Win then PlaySfx('victory') else PlaySfx('gameover');
  PrepareScreen;
  if Win then
  begin
    Accent := LightCyan; Dk := Blue;
    Title := 'MISI SELESAI!';
    Sub := 'semua sektor balok berhasil dibersihkan';
    Lbls[1] := 'TOTAL SKOR';    Vals[1] := IntToStr(Score);
    Lbls[2] := 'NYAWA TERSISA'; Vals[2] := IntToStr(Lives) + '/' + IntToStr(MaxLives);
    Lbls[3] := 'LEVEL';         Vals[3] := IntToStr(MaxLevel) + '/' + IntToStr(MaxLevel);
  end
  else
  begin
    Accent := LightRed; Dk := Red;
    Title := 'GAME OVER';
    Sub := 'sinyal kapal hilang di angkasa...';
    Lbls[1] := 'SKOR AKHIR';    Vals[1] := IntToStr(Score);
    Lbls[2] := 'LEVEL';         Vals[2] := IntToStr(Level) + '/' + IntToStr(MaxLevel);
    Lbls[3] := 'BALOK TERSISA'; Vals[3] := IntToStr(BricksLeft);
  end;
  DrawHudCorners(Accent);

  { satu titik acuan vertikal: semua jarak dihitung dari sini }
  ty := ScreenHeight * 16 div 100;
  if Win then ShadowTitle(ty, Title, White, Dk, 6)
  else ShadowTitle(ty, Title, LightRed, Red, 6);
  CenterText(ty + 72, Sub, LightGray, 1);
  SetColor(Accent);
  Line(ScreenWidth div 2 - 60, ty + 92, ScreenWidth div 2 + 60, ty + 92);

  { kartu statistik sejajar }
  cw := ScreenWidth * 18 div 100;
  if cw > 300 then cw := 300;
  gap := 24;
  x0 := (ScreenWidth - (N * cw + (N - 1) * gap)) div 2;
  T := ty + 130;
  B := T + 118;
  StatCard(x0, T, x0 + cw, B, Lbls[1], '0', Accent, White);
  for k := 2 to N do
    StatCard(x0 + (k - 1) * (cw + gap), T, x0 + (k - 1) * (cw + gap) + cw, B,
             Lbls[k], Vals[k], Accent, LightGray);

  { rekor }
  cy := B + 30;
  if NewRecord then
  begin
    SetColor(Yellow);
    Rectangle(ScreenWidth div 2 - 160, cy - 8, ScreenWidth div 2 + 160, cy + 24);
    CenterText(cy, 'REKOR BARU!  ' + IntToStr(HighScore), Yellow, 2);
  end
  else
    CenterText(cy + 4, 'REKOR TERTINGGI   ' + IntToStr(HighScore), DarkGray, 1);

  { animasi hitung naik skor (bisa dilewati) }
  for f := 1 to 40 do
  begin
    StatValue(x0, T, x0 + cw, B, IntToStr(Int64(Score) * f div 40), White);
    if WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) or WinKeyDown(VK_LBUTTON) then Break;
    Delay(22);
  end;
  StatValue(x0, T, x0 + cw, B, Vals[1], White);
  WaitKeysReleased;

  ParticleMinY := 14;
  ParticleMaxY := ty - 10;
  if Win then AnimMode := AnimFireworks else AnimMode := AnimEmbers;

  CenterText(ScreenHeight - 36, 'PANAH ATAS / BAWAH + ENTER   |   klik mouse   |   ESC = beranda', DarkGray, 1);
  ResultScreen := RunMenu(['MAIN LAGI', 'KE BERANDA'], cy + 56, 1) = 0;
end;

function ShowGameOverScreen: Boolean;
begin
  ShowGameOverScreen := ResultScreen(False);
end;

function ShowVictoryScreen: Boolean;
begin
  ShowVictoryScreen := ResultScreen(True);
end;

end.
