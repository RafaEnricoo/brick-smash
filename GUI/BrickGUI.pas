unit BrickGUI;

interface

uses Windows, Graph, BrickTypes;

procedure MakeStars;
procedure PaintStars;
procedure TripleBorder(m: Integer; c1, c2, c3: Integer);
procedure ShadowTitle(y: Integer; Txt: String; MainC, ShadC, Sz: Integer);
procedure CenterText(y: Integer; Txt: String; Col, Sz: Integer);
procedure Panel3D(x1, y1, x2, y2, FillC: Integer; Raised: Boolean);
procedure StyledButton(x1, y1, x2, y2: Integer; Txt: String; Highlight: Boolean);
procedure DrawDecoBricks;
procedure DrawMiniPaddleBall;
procedure DrawCornerDots(Col: Integer);
procedure DrawCornerX;
procedure DrawDecoLine(y: Integer; Col1, Col2: Integer);

implementation

procedure MakeStars;
var
  i: Integer;
begin
  for i := 1 to StarCount do
  begin
    StarsX[i] := Random(ScreenWidth);
    StarsY[i] := Random(ScreenHeight);
  end;
end;

procedure PaintStars;
var
  i, c: Integer;
begin
  for i := 1 to StarCount do
  begin
    c := i mod 3;
    case c of
      0: PutPixel(StarsX[i], StarsY[i], DarkGray);
      1: PutPixel(StarsX[i], StarsY[i], LightGray);
      2: PutPixel(StarsX[i], StarsY[i], White);
    end;
  end;
end;

procedure TripleBorder(m: Integer; c1, c2, c3: Integer);
begin
  SetColor(c1);
  Rectangle(m, m, ScreenWidth - m - 1, ScreenHeight - m - 1);
  SetColor(c2);
  Rectangle(m + 3, m + 3, ScreenWidth - m - 4, ScreenHeight - m - 4);
  SetColor(c3);
  Rectangle(m + 6, m + 6, ScreenWidth - m - 7, ScreenHeight - m - 7);
end;

procedure ShadowTitle(y: Integer; Txt: String; MainC, ShadC, Sz: Integer);
var
  tx: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, Sz);
  tx := (ScreenWidth - TextWidth(Txt)) div 2;
  SetColor(ShadC);
  OutTextXY(tx + 4, y + 4, Txt);
  SetColor(MainC);
  OutTextXY(tx, y, Txt);
end;

procedure CenterText(y: Integer; Txt: String; Col, Sz: Integer);
var
  tx: Integer;
begin
  SetTextStyle(DefaultFont, HorizDir, Sz);
  tx := (ScreenWidth - TextWidth(Txt)) div 2;
  SetColor(Col);
  OutTextXY(tx, y, Txt);
end;

procedure Panel3D(x1, y1, x2, y2, FillC: Integer; Raised: Boolean);
begin
  SetFillStyle(SolidFill, FillC);
  Bar(x1, y1, x2, y2);
  if Raised then
  begin
    SetColor(LightGray);
    Line(x1, y1, x2, y1);
    Line(x1, y1, x1, y2);
    SetColor(Black);
    Line(x1 + 1, y2, x2, y2);
    Line(x2, y1 + 1, x2, y2);
  end
  else
  begin
    SetColor(Black);
    Line(x1, y1, x2, y1);
    Line(x1, y1, x1, y2);
    SetColor(LightGray);
    Line(x1 + 1, y2, x2, y2);
    Line(x2, y1 + 1, x2, y2);
  end;
end;

procedure StyledButton(x1, y1, x2, y2: Integer; Txt: String; Highlight: Boolean);
var
  tx, ty, mid: Integer;
begin
  if Highlight then
  begin
    SetColor(Yellow);
    Rectangle(x1 - 4, y1 - 4, x2 + 4, y2 + 4);
    SetColor(Brown);
    Rectangle(x1 - 3, y1 - 3, x2 + 3, y2 + 3);

    SetColor(LightCyan);
    Rectangle(x1 - 1, y1 - 1, x2 + 1, y2 + 1);

    mid := y1 + (y2 - y1) div 3;
    SetFillStyle(SolidFill, LightBlue);
    Bar(x1, y1, x2, mid);
    SetFillStyle(SolidFill, Blue);
    Bar(x1, mid + 1, x2, y2);

    SetColor(White);
    Line(x1 + 2, y1 + 1, x2 - 2, y1 + 1);
    Line(x1 + 2, y1 + 2, x2 - 2, y1 + 2);

    SetColor(LightCyan);
    Line(x1, y1, x2, y1);
    Line(x1, y1, x1, y2);
    SetColor(DarkGray);
    Line(x1 + 1, y2, x2, y2);
    Line(x2, y1 + 1, x2, y2);

    SetFillStyle(SolidFill, Yellow);
    SetColor(Yellow);
    FillEllipse(x1 + 6, y1 + 6, 2, 2);
    FillEllipse(x2 - 6, y1 + 6, 2, 2);
    FillEllipse(x1 + 6, y2 - 6, 2, 2);
    FillEllipse(x2 - 6, y2 - 6, 2, 2);

    SetTextStyle(DefaultFont, HorizDir, 2);
    tx := (x1 + x2 - TextWidth(Txt)) div 2;
    ty := (y1 + y2 - TextHeight(Txt)) div 2;
    SetColor(DarkGray);
    OutTextXY(tx + 2, ty + 2, Txt);
    SetColor(White);
    OutTextXY(tx, ty, Txt);
  end
  else
  begin
    SetColor(LightGray);
    Rectangle(x1 - 1, y1 - 1, x2 + 1, y2 + 1);

    mid := y1 + (y2 - y1) div 3;
    SetFillStyle(SolidFill, DarkGray);
    Bar(x1, y1, x2, mid);
    SetFillStyle(SolidFill, DarkGray);
    Bar(x1, mid + 1, x2, y2);

    SetColor(LightGray);
    Line(x1, y1, x2, y1);
    Line(x1, y1, x1, y2);
    SetColor(Black);
    Line(x1 + 1, y2, x2, y2);
    Line(x2, y1 + 1, x2, y2);

    SetColor(Red);
    Line(x1 + 4, y2 - 2, x2 - 4, y2 - 2);

    SetColor(LightGray);
    Line(x1 + 3, y1 + 3, x1 + 7, y1 + 3);
    Line(x1 + 3, y1 + 3, x1 + 3, y1 + 7);
    Line(x2 - 7, y1 + 3, x2 - 3, y1 + 3);
    Line(x2 - 3, y1 + 3, x2 - 3, y1 + 7);

    SetTextStyle(DefaultFont, HorizDir, 2);
    tx := (x1 + x2 - TextWidth(Txt)) div 2;
    ty := (y1 + y2 - TextHeight(Txt)) div 2;
    SetColor(Black);
    OutTextXY(tx + 1, ty + 1, Txt);
    SetColor(LightGray);
    OutTextXY(tx, ty, Txt);
  end;
end;

procedure DrawDecoBricks;
var
  i, j: Integer;
  Bx, By, Bw, Bh, c: Integer;
begin
  Bw := ScreenWidth div 12 - 4;
  Bh := ScreenHeight div 28;
  for i := 1 to 2 do
    for j := 1 to 12 do
    begin
      Bx := (j - 1) * (Bw + 4) + 14;
      By := (i - 1) * (Bh + 3) + 24;
      c := ((i - 1) * 12 + j - 1) mod 6 + 1;

      SetFillStyle(SolidFill, GetBrickColor(c));
      Bar(Bx, By, Bx + Bw, By + Bh);
      SetColor(White);
      Line(Bx, By, Bx + Bw, By);
      Line(Bx, By, Bx, By + Bh);
      SetColor(GetBrickDark(c));
      Line(Bx + 1, By + Bh, Bx + Bw, By + Bh);
      Line(Bx + Bw, By + 1, Bx + Bw, By + Bh);
    end;
end;

procedure DrawMiniPaddleBall;
var
  Px, Py, Pw, Ph: Integer;
begin
  Pw := ScreenWidth div 5;
  Ph := ScreenHeight div 35;
  Px := (ScreenWidth - Pw) div 2;
  Py := ScreenHeight * 3 div 4 - 20;

  SetFillStyle(SolidFill, DarkGray);
  Bar(Px + 3, Py + 3, Px + Pw + 3, Py + Ph + 3);
  SetFillStyle(SolidFill, LightCyan);
  Bar(Px, Py, Px + Pw, Py + Ph);
  SetColor(White);
  Line(Px, Py, Px + Pw, Py);
  Line(Px, Py, Px, Py + Ph);
  SetColor(Cyan);
  Line(Px + 1, Py + Ph, Px + Pw, Py + Ph);
  Line(Px + Pw, Py + 1, Px + Pw, Py + Ph);
  SetColor(White);
  Line(Px + Pw div 2 - 8, Py + Ph div 2, Px + Pw div 2 + 8, Py + Ph div 2);

  SetFillStyle(SolidFill, DarkGray);
  SetColor(DarkGray);
  FillEllipse(ScreenWidth div 2 + 3, Py - 22, BallRadius + 2, BallRadius + 2);
  SetFillStyle(SolidFill, Brown);
  SetColor(Brown);
  FillEllipse(ScreenWidth div 2, Py - 25, BallRadius + 4, BallRadius + 4);
  SetFillStyle(SolidFill, Yellow);
  SetColor(Yellow);
  FillEllipse(ScreenWidth div 2, Py - 25, BallRadius + 1, BallRadius + 1);
  PutPixel(ScreenWidth div 2 - 2, Py - 28, White);
  PutPixel(ScreenWidth div 2 - 1, Py - 28, White);
  PutPixel(ScreenWidth div 2 - 2, Py - 27, White);
end;

procedure DrawCornerDots(Col: Integer);
begin
  SetFillStyle(SolidFill, Col);
  SetColor(Col);
  FillEllipse(16, 16, 4, 4);
  FillEllipse(ScreenWidth - 17, 16, 4, 4);
  FillEllipse(16, ScreenHeight - 17, 4, 4);
  FillEllipse(ScreenWidth - 17, ScreenHeight - 17, 4, 4);
end;

procedure DrawCornerX;
begin
  SetColor(LightRed);
  Line(12, 12, 22, 22); Line(22, 12, 12, 22);
  Line(ScreenWidth - 23, 12, ScreenWidth - 13, 22);
  Line(ScreenWidth - 13, 12, ScreenWidth - 23, 22);
  Line(12, ScreenHeight - 23, 22, ScreenHeight - 13);
  Line(22, ScreenHeight - 23, 12, ScreenHeight - 13);
  Line(ScreenWidth - 23, ScreenHeight - 23, ScreenWidth - 13, ScreenHeight - 13);
  Line(ScreenWidth - 13, ScreenHeight - 23, ScreenWidth - 23, ScreenHeight - 13);
end;

procedure DrawDecoLine(y: Integer; Col1, Col2: Integer);
begin
  SetColor(Col1);
  Line(ScreenWidth div 4, y, ScreenWidth * 3 div 4, y);
  SetColor(Col2);
  Line(ScreenWidth div 3, y + 3, ScreenWidth * 2 div 3, y + 3);
end;

end.
