unit BrickBG;

{ Latar arena permainan: bintang + cakrawala planet di bawah.
  Warna latar setiap piksel disimpan di "peta latar" (BgMap) di memori,
  sehingga bagian yang dihapus (bola, balok pecah, partikel) bisa dipulihkan
  persis seperti semula, bukan sekadar dicat hitam. }

interface

uses Graph, BrickTypes;

var
  BgActive: Boolean = False;   { False = RestoreBG sama dengan cat hitam (dipakai di menu) }
  AtmoY: Integer;              { garis atmosfer: bola yang lewat sini = nyawa hilang }

procedure InitBackground;
procedure DrawBackground;
procedure RestoreBG(L, T, R, B: Integer);
procedure UpdateBgTwinkle;
procedure AddCrater(X: Integer);
procedure UpdateCraters;
function SurfaceY(X: Integer): Integer;

implementation

const
  MaxCraters = 4;
  SmokeN = 5;

var
  BgMap: array of Byte;        { warna per piksel; 0 = hitam }
  BgW, BgH: Integer;
  StarX, StarY: array[1..260] of Integer;
  StarC: array[1..260] of Byte;
  PlCx: LongInt;
  PlR: Double;
  { kawah bekas tabrakan }
  CrN: Integer = 0;
  CrX, CrY, CrAge, CrRx, CrRy: array[1..MaxCraters] of Integer;
  SmX, SmY, SmOldX, SmOldY: array[1..MaxCraters, 1..SmokeN] of Integer;
  SmDrawn: array[1..MaxCraters, 1..SmokeN] of Boolean;

function Idx(X, Y: Integer): LongInt; inline;
begin
  Idx := LongInt(Y) * BgW + X;
end;

procedure InitBackground;
var
  i, x, y, top, cx, d: LongInt;
  R, s, band: Double;
  c: Byte;
begin
  BgW := ScreenWidth;
  BgH := ScreenHeight;
  SetLength(BgMap, LongInt(BgW) * BgH);
  FillChar(BgMap[0], Length(BgMap), 0);

  { bintang: kebanyakan redup, sedikit terang }
  for i := 1 to 260 do
  begin
    StarX[i] := Random(BgW);
    StarY[i] := HudH + 4 + Random(BgH - HudH - 60);
    case Random(10) of
      0: StarC[i] := White;
      1, 2, 3: StarC[i] := LightGray;
    else
      StarC[i] := DarkGray;
    end;
    BgMap[Idx(StarX[i], StarY[i])] := StarC[i];
  end;

  { cakrawala planet: lingkaran sangat besar, puncaknya 34 px di atas tepi bawah }
  cx := BgW div 2;
  R := Sqr(BgW / 2) / (2 * 34);
  PlCx := cx; PlR := R;
  CrN := 0;
  top := BgH - 46;
  AtmoY := BgH - 44;
  for y := top to BgH - 1 do
    for x := 0 to BgW - 1 do
    begin
      { tinggi permukaan planet pada kolom x }
      s := (BgH - 34) + (R - Sqrt(R * R - Sqr(x - cx)));
      d := Round(y - s);
      c := Black;
      if d >= 0 then
      begin
        { pita awan halus + tepi bercahaya }
        band := Sin(x * 0.011 + y * 0.35) + 0.6 * Sin(x * 0.003 - y * 0.2);
        if d < 2 then c := LightCyan
        else if d < 5 then
        begin
          if ((x + y) and 1) = 0 then c := LightBlue else c := Cyan;
        end
        else if band > 0.6 then
        begin
          if ((x + y) and 1) = 0 then c := LightBlue else c := Blue;
        end
        else if band < -0.9 then
        begin
          if ((x + y) and 1) = 0 then c := Blue else c := Black;
        end
        else
          c := Blue;
      end
      else if d >= -6 then
      begin
        { lapisan atmosfer: titik-titik tipis yang makin rapat ke bawah }
        if (d >= -3) and (((x + y) and 1) = 0) then c := Blue
        else if (d < -3) and ((x + 2 * y) mod 4 = 0) then c := Blue;
      end;
      BgMap[Idx(x, y)] := c;
    end;
  BgActive := True;
end;

{ Gambar ulang peta latar pada kotak L..R x T..B (run horizontal sewarna = satu Line). }
procedure RestoreBG(L, T, R, B: Integer);
var
  x, y, x0: Integer;
  c: Byte;
begin
  if L < 0 then L := 0;
  if T < 0 then T := 0;
  if R >= ScreenWidth then R := ScreenWidth - 1;
  if B >= ScreenHeight then B := ScreenHeight - 1;
  if (R < L) or (B < T) then Exit;
  SetFillStyle(SolidFill, Black);
  Bar(L, T, R, B);
  if not BgActive then Exit;
  SetLineStyle(SolidLn, 0, NormWidth);
  for y := T to B do
  begin
    x := L;
    while x <= R do
    begin
      c := BgMap[Idx(x, y)];
      if c = Black then begin Inc(x); Continue; end;
      x0 := x;
      while (x < R) and (BgMap[Idx(x + 1, y)] = c) do Inc(x);
      if x = x0 then PutPixel(x0, y, c)
      else
      begin
        SetColor(c);
        Line(x0, y, x, y);
      end;
      Inc(x);
    end;
  end;
end;

procedure DrawBackground;
begin
  RestoreBG(0, HudH + 1, ScreenWidth - 1, ScreenHeight - 1);
end;

{ Satu bintang berkedip per frame (hanya kalau tidak sedang tertutup objek). }
procedure UpdateBgTwinkle;
var
  i: Integer;
  cur: Word;
begin
  if not BgActive then Exit;
  i := Random(260) + 1;
  cur := GetPixel(StarX[i], StarY[i]);
  if cur = StarC[i] then
  begin
    if StarC[i] = DarkGray then PutPixel(StarX[i], StarY[i], LightGray)
    else PutPixel(StarX[i], StarY[i], DarkGray);
  end
  else if (cur = LightGray) or (cur = DarkGray) then
    PutPixel(StarX[i], StarY[i], StarC[i]);
end;

{ tinggi permukaan planet pada kolom x }
function SurfaceY(X: Integer): Integer;
begin
  SurfaceY := Round((BgH - 34) + (PlR - Sqrt(PlR * PlR - Sqr(X - PlCx))));
end;

{ bentuk kawah: 0 = di luar, 1 = ceruk dalam, 2 = bibir }
function CraterPart(k, dx, dy: Integer): Integer;
var
  e: Double;
begin
  e := Sqr(dx / CrRx[k]) + Sqr(dy / CrRy[k]);
  if e <= 0.5 then CraterPart := 1
  else if e <= 1.0 then CraterPart := 2
  else CraterPart := 0;
end;

{ inti panas: titik-titik bara di dalam ceruk (dither) }
procedure PaintCore(k, Col: Integer);
var
  dx, dy: Integer;
begin
  for dy := -CrRy[k] to CrRy[k] do
    for dx := -CrRx[k] to CrRx[k] do
      if (CraterPart(k, dx, dy) = 1) and (((CrX[k] + dx + CrY[k] + dy) and 1) = 0) then
        PutPixel(CrX[k] + dx, CrY[k] + dy, Col);
end;

procedure PaintRim(k, Col: Integer);
var
  dx, dy: Integer;
begin
  for dy := -CrRy[k] to CrRy[k] do
    for dx := -CrRx[k] to CrRx[k] do
      if (CraterPart(k, dx, dy) = 2) and (dy <= 0) then
        PutPixel(CrX[k] + dx, CrY[k] + dy, Col);
end;

{ Tambah kawah permanen di peta latar pada kolom X. }
procedure AddCrater(X: Integer);
var
  k, dx, dy, px, py, n: Integer;
  c: Byte;
begin
  if not BgActive then Exit;
  if CrN < MaxCraters then Inc(CrN);
  k := CrN;
  CrX[k] := X;
  CrY[k] := SurfaceY(X) + 3;
  CrRx[k] := 24 + Random(6);
  CrRy[k] := 9;
  CrAge[k] := 0;
  for dy := -CrRy[k] to CrRy[k] do
    for dx := -CrRx[k] to CrRx[k] do
    begin
      px := CrX[k] + dx; py := CrY[k] + dy;
      if (px < 0) or (px >= BgW) or (py < 0) or (py >= BgH) then Continue;
      case CraterPart(k, dx, dy) of
        1: if ((px + py) and 1) = 0 then c := Black else c := DarkGray;
        2: if dy <= 0 then c := LightGray else c := DarkGray;
      else
        Continue;
      end;
      BgMap[Idx(px, py)] := c;
    end;
  { serpihan terlontar di sekitar kawah }
  for n := 1 to 10 do
  begin
    px := CrX[k] + (Random(2) * 2 - 1) * (CrRx[k] + 2 + Random(10));
    py := SurfaceY(px) + Random(4);
    if (px >= 0) and (px < BgW) and (py < BgH) then BgMap[Idx(px, py)] := DarkGray;
  end;
  for n := 1 to SmokeN do
  begin
    SmX[k, n] := CrX[k] - CrRx[k] div 2 + Random(CrRx[k]);
    SmY[k, n] := CrY[k] - 4 - Random(24);
    SmDrawn[k, n] := False;
  end;
  RestoreBG(CrX[k] - CrRx[k] - 14, CrY[k] - CrRy[k] - 2, CrX[k] + CrRx[k] + 14, CrY[k] + CrRy[k] + 4);
end;

{ Bara meredup + asap tipis naik selama beberapa detik setelah tabrakan. }
procedure UpdateCraters;
var
  k, n, a: Integer;
begin
  if not BgActive then Exit;
  for k := 1 to CrN do
  begin
    a := CrAge[k];
    if a > 400 then Continue;
    Inc(CrAge[k]);
    { bara: kuning -> merah terang -> merah -> dingin (warna peta latar) }
    if a mod 6 = 0 then
    begin
      if a < 70 then
      begin
        PaintRim(k, Yellow); PaintCore(k, LightRed);
      end
      else if a < 170 then
      begin
        if (a div 6) mod 5 = 0 then PaintRim(k, Yellow) else PaintRim(k, LightRed);
        PaintCore(k, Red);
      end
      else if a < 290 then
      begin
        PaintRim(k, Red);
        if a = 174 then
          RestoreBG(CrX[k] - CrRx[k], CrY[k] - CrRy[k], CrX[k] + CrRx[k], CrY[k] + CrRy[k]);
      end
      else if a = 294 then
        RestoreBG(CrX[k] - CrRx[k], CrY[k] - CrRy[k], CrX[k] + CrRx[k], CrY[k] + CrRy[k]);
    end;
    { asap: titik abu-abu yang naik perlahan lalu muncul lagi dari kawah }
    if Odd(a) then
      for n := 1 to SmokeN do
      begin
        if SmDrawn[k, n] then
          RestoreBG(SmOldX[k, n], SmOldY[k, n], SmOldX[k, n] + 1, SmOldY[k, n] + 1);
        SmDrawn[k, n] := False;
        if a > 330 then Continue;
        Dec(SmY[k, n]);
        if Random(3) = 0 then SmX[k, n] := SmX[k, n] + Random(3) - 1;
        if SmY[k, n] < CrY[k] - 34 then
        begin
          SmY[k, n] := CrY[k] - 4;
          SmX[k, n] := CrX[k] - CrRx[k] div 2 + Random(CrRx[k]);
        end;
        if GetPixel(SmX[k, n], SmY[k, n]) <> Black then Continue;  { jangan menimpa objek }
        if SmY[k, n] > CrY[k] - 18 then SetFillStyle(SolidFill, LightGray)
        else SetFillStyle(SolidFill, DarkGray);
        Bar(SmX[k, n], SmY[k, n], SmX[k, n] + 1, SmY[k, n] + 1);
        SmOldX[k, n] := SmX[k, n]; SmOldY[k, n] := SmY[k, n];
        SmDrawn[k, n] := True;
      end;
  end;
end;

end.
