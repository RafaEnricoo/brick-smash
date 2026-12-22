unit BrickTypes;

{ Konstanta, variabel global, dan utilitas input/berkas untuk Brick Smash. }

interface

uses Windows, Graph, Crt, SysUtils;

const
  BrickRows = 6;
  BrickCols = 10;
  MaxLives = 3;
  MaxLevel = 3;
  StarCount = 150;
  HighScoreFile = 'brick_highscore.dat';

var
  gd, gm: Integer;
  ScreenWidth, ScreenHeight: Integer;
  PaddleWidth, PaddleHeight: Integer;
  BrickWidth, BrickHeight: Integer;
  BallRadius: Integer;
  PaddleX, PaddleY: Integer;
  BallX, BallY: Integer;
  BallDX, BallDY: Integer;
  BallSpeed: Integer;            { kecepatan vertikal bola, naik tiap level }
  OldBallX, OldBallY: Integer;
  OldPaddleX: Integer;
  Lives, Score, HighScore: Integer;
  Level: Integer;
  BricksLeft: Integer;           { jumlah balok yang masih bisa dihancurkan }
  { 0 = kosong, 1 = balok biasa, 2 = balok keras (2 pukulan), 3 = baja (tak bisa hancur) }
  Bricks: array[1..BrickRows, 1..BrickCols] of Integer;
  BallLaunched: Boolean;         { False = bola masih menempel di paddle }
  HudDirty: Boolean;             { True = HUD perlu digambar ulang }
  QuitToMenu: Boolean;
  DemoMiss: Boolean = False;
  DemoMode: Boolean;             { paddle bergerak sendiri (mode demo / pengembangan) }
  StarsX: array[1..StarCount] of Integer;
  StarsY: array[1..StarCount] of Integer;
  Key: Char;
  HudH, BrickTopY, BrickLeftX: Integer;

procedure CalcDimensions;
procedure InstallCloseHandler;
procedure CheckWindowAlive;
procedure BeginFrame;
procedure EndFrame;
function SuspendFrame: Boolean;
procedure ResumeFrame(WasIn: Boolean);
procedure FocusWindow;
function WinKeyDown(VK: Integer): Boolean;
procedure WaitKeysReleased;
function MouseClickIn(L, T, R, B: Integer): Boolean;
function GetBrickColor(Row: Integer): Integer;
function GetBrickDark(Row: Integer): Integer;
procedure LoadHighScore;
procedure SaveHighScore;

implementation

procedure CalcDimensions;
begin
  ScreenWidth := GetMaxX + 1;
  ScreenHeight := GetMaxY + 1;
  BrickLeftX := ScreenWidth div 24;
  BrickWidth := (ScreenWidth - 2 * BrickLeftX) div BrickCols;
  BrickLeftX := (ScreenWidth - BrickWidth * BrickCols) div 2;
  BrickHeight := ScreenHeight div 32;
  PaddleWidth := ScreenWidth * 2 div 17;
  PaddleHeight := ScreenHeight div 52;
  if PaddleHeight < 12 then PaddleHeight := 12;
  BallRadius := ScreenWidth div 200;
  if BallRadius < 5 then BallRadius := 5;
  HudH := ScreenHeight div 11;
  BrickTopY := HudH + ScreenHeight div 14;
end;

var
  OldWndProc: LONG_PTR = 0;
  GameWnd: HWND = 0;

{ Unit Graph tidak menghentikan program saat tombol X diklik.
  Prosedur jendela ini mencegat WM_CLOSE lalu langsung mengakhiri proses. }
function CloseWndProc(hWnd: HWND; Msg: UINT; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
begin
  if (Msg = WM_CLOSE) or (Msg = WM_DESTROY) then
    ExitProcess(0);
  CloseWndProc := CallWindowProc(WNDPROC(OldWndProc), hWnd, Msg, wParam, lParam);
end;

procedure InstallCloseHandler;
begin
  GameWnd := FindWindow(nil, 'Graph window application');
  if GameWnd = 0 then Exit;
  OldWndProc := SetWindowLongPtr(GameWnd, GWL_WNDPROC, LONG_PTR(@CloseWndProc));
end;

{ Double buffering manual.
  Unit Graph menggambar ke layar (windc) DAN ke bitmap cadangan (bitmapdc).
  Selama satu frame, gambar ke layar dimatikan; di akhir frame hasil akhirnya
  disalin sekaligus, sehingga kondisi "setengah jadi" tidak pernah terlihat. }
var
  SavedWinDC: HDC = 0;
  DummyDC: HDC = 0;
  FrameDepth: Integer = 0;

procedure BeginFrame;
var
  Bmp: HBITMAP;
begin
  Inc(FrameDepth);
  if FrameDepth > 1 then Exit;
  SavedWinDC := windc;
  { kanvas tersembunyi seformat layar: unit Graph tetap bisa membuat bitmap
    (mis. cache huruf) yang kompatibel, tapi tidak ada yang tampil di layar }
  if DummyDC = 0 then
  begin
    DummyDC := CreateCompatibleDC(SavedWinDC);
    Bmp := CreateCompatibleBitmap(SavedWinDC, ScreenWidth, ScreenHeight);
    SelectObject(DummyDC, Bmp);
  end;
  windc := DummyDC;
end;

procedure EndFrame;
begin
  Dec(FrameDepth);
  if FrameDepth > 0 then Exit;
  windc := SavedWinDC;
  BitBlt(windc, 0, 0, ScreenWidth, ScreenHeight, bitmapdc, 0, 0, SRCCOPY);
end;

{ Animasi panjang di tengah frame (mis. bola jatuh) harus langsung tampil:
  hentikan buffering sementara, lalu lanjutkan sesudahnya. }
function SuspendFrame: Boolean;
begin
  SuspendFrame := FrameDepth > 0;
  if FrameDepth > 0 then
  begin
    FrameDepth := 1;
    EndFrame;
  end;
end;

procedure ResumeFrame(WasIn: Boolean);
begin
  if WasIn then BeginFrame;
end;

{ Cadangan: bila jendela game sudah hilang, akhiri program. }
procedure CheckWindowAlive;
begin
  if (GameWnd <> 0) and not IsWindow(GameWnd) then ExitProcess(0);
end;

procedure FocusWindow;
var
  hWin: HWND;
begin
  hWin := FindWindow(nil, 'Graph window application');
  if (hWin <> 0) and (GetForegroundWindow <> hWin) then
  begin
    SetForegroundWindow(hWin);
    SetActiveWindow(hWin);
  end;
end;

function WinKeyDown(VK: Integer): Boolean;
begin
  WinKeyDown := (GetAsyncKeyState(VK) and $8000) <> 0;
end;

{ Tunggu sampai tombol menu dilepas lalu kosongkan buffer keyboard,
  supaya ENTER/ESC dari layar sebelumnya tidak "tembus" ke layar berikutnya. }
procedure WaitKeysReleased;
begin
  while WinKeyDown(VK_RETURN) or WinKeyDown(VK_SPACE) or WinKeyDown(VK_ESCAPE) or
        WinKeyDown(VK_UP) or WinKeyDown(VK_DOWN) or WinKeyDown(VK_LBUTTON) or
        WinKeyDown(Ord('P')) do
    Delay(10);
end;

function MouseClickIn(L, T, R, B: Integer): Boolean;
var
  Pt: POINT;
  hWin: HWND;
begin
  MouseClickIn := False;
  if WinKeyDown(VK_LBUTTON) then
  begin
    hWin := FindWindow(nil, 'Graph window application');
    if hWin <> 0 then
    begin
      GetCursorPos(Pt);
      ScreenToClient(hWin, Pt);
      if (Pt.x >= L) and (Pt.x <= R) and (Pt.y >= T) and (Pt.y <= B) then
      begin
        MouseClickIn := True;
        while WinKeyDown(VK_LBUTTON) do Delay(20);
      end;
    end;
  end;
end;

function GetBrickColor(Row: Integer): Integer;
begin
  case Row of
    1, 2: GetBrickColor := LightMagenta;
    3, 4: GetBrickColor := LightBlue;
    5, 6: GetBrickColor := LightCyan;
  else
    GetBrickColor := White;
  end;
end;

function GetBrickDark(Row: Integer): Integer;
begin
  case Row of
    1, 2: GetBrickDark := Magenta;
    3, 4: GetBrickDark := Blue;
    5, 6: GetBrickDark := Cyan;
  else
    GetBrickDark := DarkGray;
  end;
end;

procedure LoadHighScore;
var
  F: Text;
begin
  HighScore := 0;
  if not FileExists(ExtractFilePath(ParamStr(0)) + HighScoreFile) then Exit;
  Assign(F, ExtractFilePath(ParamStr(0)) + HighScoreFile);
  {$I-} Reset(F); {$I+}
  if IOResult <> 0 then Exit;
  {$I-} ReadLn(F, HighScore); {$I+}
  if IOResult <> 0 then HighScore := 0;
  Close(F);
end;

procedure SaveHighScore;
var
  F: Text;
begin
  Assign(F, ExtractFilePath(ParamStr(0)) + HighScoreFile);
  {$I-} Rewrite(F); {$I+}
  if IOResult <> 0 then Exit;
  WriteLn(F, HighScore);
  Close(F);
end;

end.
