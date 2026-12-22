unit BrickFX;

{ Sistem partikel sederhana: serpihan balok & kembang api.
  Partikel digambar sebagai kotak 2x2 lalu dihapus (latar dipulihkan) di frame berikutnya.
  Partikel tidak digambar di atas balok yang masih ada supaya balok tidak rusak. }

interface

uses Graph, BrickTypes, BrickBG;

const
  MaxParticles = 220;

var
  ParticleMinY, ParticleMaxY: Integer;   { batas area gambar partikel }
  ParticleRespectBricks: Boolean;

procedure ClearParticles;
procedure SpawnBurst(X, Y, Col, Count, Speed: Integer);
procedure UpdateParticles;
function ParticlesAlive: Integer;

implementation

type
  TParticle = record
    X, Y, VX, VY: Single;
    DrawX, DrawY: Integer;
    Life, Col: Integer;
    Drawn: Boolean;
  end;

var
  P: array[1..MaxParticles] of TParticle;

function Blocked(X, Y: Integer): Boolean;
var
  i, j: Integer;
begin
  Blocked := True;
  if (X < 2) or (X > ScreenWidth - 4) or (Y < ParticleMinY) or (Y > ParticleMaxY) then Exit;
  Blocked := False;
  if not ParticleRespectBricks then Exit;
  if (Y < BrickTopY) or (Y >= BrickTopY + BrickRows * BrickHeight) then Exit;
  i := (Y - BrickTopY) div BrickHeight + 1;
  if X < BrickLeftX then Exit;
  j := (X - BrickLeftX) div BrickWidth + 1;
  if (i >= 1) and (i <= BrickRows) and (j >= 1) and (j <= BrickCols) then
    Blocked := Bricks[i, j] > 0;
end;

procedure ClearParticles;
var
  i: Integer;
begin
  for i := 1 to MaxParticles do P[i].Life := 0;
end;

procedure SpawnBurst(X, Y, Col, Count, Speed: Integer);
var
  i, n: Integer;
begin
  n := 0;
  for i := 1 to MaxParticles do
    if (P[i].Life <= 0) and (n < Count) then
    begin
      Inc(n);
      P[i].X := X;
      P[i].Y := Y;
      P[i].VX := (Random(200) - 100) / 100 * Speed;
      P[i].VY := (Random(200) - 130) / 100 * Speed;
      P[i].Life := 18 + Random(22);
      P[i].Col := Col;
      if Random(4) = 0 then P[i].Col := White;
      P[i].Drawn := False;
    end;
end;

procedure UpdateParticles;
var
  i: Integer;
begin
  for i := 1 to MaxParticles do
    if (P[i].Life > 0) or P[i].Drawn then
    begin
      { hapus posisi lama }
      if P[i].Drawn then
      begin
        if not Blocked(P[i].DrawX, P[i].DrawY) then
        begin
          RestoreBG(P[i].DrawX, P[i].DrawY, P[i].DrawX + 1, P[i].DrawY + 1);
        end;
        P[i].Drawn := False;
      end;
      if P[i].Life <= 0 then Continue;

      Dec(P[i].Life);
      P[i].X := P[i].X + P[i].VX;
      P[i].Y := P[i].Y + P[i].VY;
      P[i].VY := P[i].VY + 0.25;    { gravitasi }

      if P[i].Life > 0 then
      begin
        P[i].DrawX := Round(P[i].X);
        P[i].DrawY := Round(P[i].Y);
        if Blocked(P[i].DrawX, P[i].DrawY) then
        begin
          if (P[i].DrawY > ParticleMaxY) or (P[i].DrawX < 2) or (P[i].DrawX > ScreenWidth - 4) then
            P[i].Life := 0;
        end
        else
        begin
          { partikel yang hampir padam meredup }
          if P[i].Life < 6 then SetFillStyle(SolidFill, DarkGray)
          else SetFillStyle(SolidFill, P[i].Col);
          Bar(P[i].DrawX, P[i].DrawY, P[i].DrawX + 1, P[i].DrawY + 1);
          P[i].Drawn := True;
        end;
      end;
    end;
end;

function ParticlesAlive: Integer;
var
  i, n: Integer;
begin
  n := 0;
  for i := 1 to MaxParticles do
    if P[i].Life > 0 then Inc(n);
  ParticlesAlive := n;
end;

end.
