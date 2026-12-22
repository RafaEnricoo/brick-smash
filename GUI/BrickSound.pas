unit BrickSound;

{$mode objfpc}{$H+}

{ Efek suara & musik chiptune.
  Semua bunyi disintesis sendiri (gelombang kotak/segitiga/noise) lalu disimpan
  sebagai berkas WAV di folder "sounds", kemudian diputar lewat MCI (winmm.dll).
  Tidak memakai aset audio dari luar. }

interface

uses Windows, SysUtils;

procedure InitSound;
procedure DoneSound;
procedure PlaySfx(const Name: String);
procedure PlayMusic(const Name: String);
procedure StopMusic;
procedure MusicTick;
procedure ToggleMute;
function SoundMuted: Boolean;

implementation

function mciSendStringA(Cmd: PChar; Ret: PChar; RetLen: UINT; Callback: HWND): DWORD;
  stdcall; external 'winmm.dll';
function PlaySoundA(Snd: Pointer; Hmod: HMODULE; Flags: DWORD): BOOL;
  stdcall; external 'winmm.dll';

const
  SND_ASYNC = $0001;
  SND_NODEFAULT = $0002;
  SND_MEMORY = $0004;

const
  Rate = 22050;
  WSquare = 0;
  WTriangle = 1;
  WNoise = 2;
  SfxNames: array[1..12] of String = ('paddle', 'brick', 'hard', 'steel', 'wall',
    'lose', 'levelup', 'gameover', 'victory', 'menu', 'select', 'powerup');

var
  Buf: array of Single;
  SoundDir: String;
  Muted: Boolean = False;
  Ready: Boolean = False;
  CurMusic: String = '';
  TickCount: Integer = 0;
  LoopMode: Boolean = False;
  { efek suara dimuat ke memori: diputar asinkron tanpa membuka perangkat tiap kali }
  SfxData: array[1..12] of array of Byte;

function Mci(const Cmd: String): DWORD;
begin
  Mci := mciSendStringA(PChar(Cmd), nil, 0, 0);
end;

function NoteFreq(N: Integer): Single;
begin
  NoteFreq := 440.0 * Exp(((N - 69) / 12.0) * Ln(2.0));
end;

{ ---------- sintesis ---------- }

procedure ClearBuf(Seconds: Single);
var
  i: Integer;
begin
  SetLength(Buf, Round(Seconds * Rate));
  for i := 0 to High(Buf) do Buf[i] := 0;
end;

{ Tambah satu nada (frekuensi bisa meluncur F1 -> F2) mulai detik ke-Start. }
procedure AddTone(Start, Dur, F1, F2: Single; Wave: Integer; Vol: Single);
var
  i, S0, N: LongInt;
  Phase, F, T, Env, V: Single;
begin
  S0 := Round(Start * Rate);
  N := Round(Dur * Rate);
  Phase := 0;
  for i := 0 to N - 1 do
  begin
    if S0 + i > High(Buf) then Break;
    T := i / N;
    F := F1 + (F2 - F1) * T;
    Phase := Phase + F / Rate;
    Phase := Phase - Trunc(Phase);
    case Wave of
      WSquare: if Phase < 0.5 then V := 1 else V := -1;
      WTriangle: V := 4 * Abs(Phase - 0.5) - 1;
    else
      V := Random * 2 - 1;
    end;
    { amplop: serangan cepat, lalu meluruh }
    if i < 80 then Env := i / 80 else Env := 1 - T * 0.85;
    Buf[S0 + i] := Buf[S0 + i] + V * Vol * Env;
  end;
end;

procedure SaveWav(const FileName: String);
var
  F: File;
  i, DataLen, L: LongInt;

  B: Byte;
  V: Single;
  Hdr: array[0..43] of Byte;

  procedure Put32(P: Integer; X: LongInt);
  begin
    Hdr[P] := X and $FF; Hdr[P + 1] := (X shr 8) and $FF;
    Hdr[P + 2] := (X shr 16) and $FF; Hdr[P + 3] := (X shr 24) and $FF;
  end;

  procedure Put16(P: Integer; X: Word);
  begin
    Hdr[P] := X and $FF; Hdr[P + 1] := (X shr 8) and $FF;
  end;

  procedure PutTag(P: Integer; const S: String);
  var k: Integer;
  begin
    for k := 1 to 4 do Hdr[P + k - 1] := Ord(S[k]);
  end;

var
  Data: array of Byte;
begin
  DataLen := Length(Buf);
  PutTag(0, 'RIFF'); Put32(4, 36 + DataLen); PutTag(8, 'WAVE');
  PutTag(12, 'fmt '); Put32(16, 16); Put16(20, 1); Put16(22, 1);
  Put32(24, Rate); Put32(28, Rate); Put16(32, 1); Put16(34, 8);
  PutTag(36, 'data'); Put32(40, DataLen);

  SetLength(Data, DataLen);
  for i := 0 to DataLen - 1 do
  begin
    V := Buf[i];
    if V > 1 then V := 1;
    if V < -1 then V := -1;
    L := Round(128 + V * 120);
    B := L;
    Data[i] := B;
  end;

  Assign(F, FileName);
  {$I-} Rewrite(F, 1); {$I+}
  if IOResult <> 0 then Exit;
  BlockWrite(F, Hdr, 44);
  if DataLen > 0 then BlockWrite(F, Data[0], DataLen);
  Close(F);
end;

procedure MakeSfx;
var
  i: Integer;
begin
  ClearBuf(0.08); AddTone(0, 0.08, 520, 700, WSquare, 0.35); SaveWav(SoundDir + 'paddle.wav');
  ClearBuf(0.12); AddTone(0, 0.06, 880, 1100, WSquare, 0.3); AddTone(0.05, 0.07, 1320, 1320, WSquare, 0.25);
  SaveWav(SoundDir + 'brick.wav');
  ClearBuf(0.10); AddTone(0, 0.10, 330, 260, WSquare, 0.3); AddTone(0, 0.05, 0, 0, WNoise, 0.15);
  SaveWav(SoundDir + 'hard.wav');
  ClearBuf(0.15); AddTone(0, 0.15, 1800, 1700, WTriangle, 0.4); AddTone(0, 0.15, 2400, 2300, WTriangle, 0.2);
  SaveWav(SoundDir + 'steel.wav');
  ClearBuf(0.04); AddTone(0, 0.04, 300, 300, WTriangle, 0.35); SaveWav(SoundDir + 'wall.wav');
  ClearBuf(0.7); AddTone(0, 0.7, 600, 80, WSquare, 0.3); AddTone(0, 0.4, 0, 0, WNoise, 0.2);
  SaveWav(SoundDir + 'lose.wav');

  ClearBuf(0.9);
  for i := 0 to 5 do
    AddTone(i * 0.11, 0.14, NoteFreq(72 + i * 2 + Ord(i > 2)), NoteFreq(72 + i * 2 + Ord(i > 2)), WSquare, 0.25);
  AddTone(0.66, 0.24, NoteFreq(84), NoteFreq(84), WSquare, 0.3);
  SaveWav(SoundDir + 'levelup.wav');

  ClearBuf(1.6);
  AddTone(0.0, 0.3, NoteFreq(67), NoteFreq(67), WSquare, 0.3);
  AddTone(0.3, 0.3, NoteFreq(66), NoteFreq(66), WSquare, 0.3);
  AddTone(0.6, 0.3, NoteFreq(65), NoteFreq(65), WSquare, 0.3);
  AddTone(0.9, 0.7, NoteFreq(64), NoteFreq(52), WSquare, 0.3);
  AddTone(0.9, 0.7, NoteFreq(40), NoteFreq(40), WTriangle, 0.4);
  SaveWav(SoundDir + 'gameover.wav');

  ClearBuf(2.0);
  AddTone(0.00, 0.15, NoteFreq(72), NoteFreq(72), WSquare, 0.25);
  AddTone(0.15, 0.15, NoteFreq(76), NoteFreq(76), WSquare, 0.25);
  AddTone(0.30, 0.15, NoteFreq(79), NoteFreq(79), WSquare, 0.25);
  AddTone(0.45, 0.30, NoteFreq(84), NoteFreq(84), WSquare, 0.25);
  AddTone(0.80, 0.15, NoteFreq(81), NoteFreq(81), WSquare, 0.25);
  AddTone(0.95, 1.00, NoteFreq(84), NoteFreq(84), WSquare, 0.3);
  AddTone(0.00, 0.75, NoteFreq(48), NoteFreq(48), WTriangle, 0.45);
  AddTone(0.80, 1.15, NoteFreq(53), NoteFreq(48), WTriangle, 0.45);
  SaveWav(SoundDir + 'victory.wav');

  ClearBuf(0.05); AddTone(0, 0.05, 660, 660, WSquare, 0.2); SaveWav(SoundDir + 'menu.wav');
  ClearBuf(0.2); AddTone(0, 0.08, 660, 660, WSquare, 0.25); AddTone(0.08, 0.12, 990, 990, WSquare, 0.25);
  SaveWav(SoundDir + 'select.wav');
  ClearBuf(0.35);
  for i := 0 to 3 do AddTone(i * 0.07, 0.08, NoteFreq(76 + i * 4), NoteFreq(76 + i * 4), WTriangle, 0.4);
  SaveWav(SoundDir + 'powerup.wav');
end;

{ Lagu chiptune orisinal: progresi Am - F - C - G, melodi 8 nada per birama. }
procedure MakeSong(const FileName: String; Tempo: Integer; Octave: Integer);
const
  Melody: array[0..63] of Integer = (
    69, 72, 76, 72, 74, 72, 71, 69,   65, 69, 72, 69, 71, 72, 74, 76,
    72, 76, 79, 76, 77, 76, 74, 72,   71, 74, 79, 74, 76, 74, 72, 71,
    76,  0, 76, 74, 72,  0, 72, 74,   77,  0, 77, 76, 74, 72, 69,  0,
    79, 77, 76, 74, 72, 74, 76, 79,   74,  0, 71, 72, 74, 76, 74,  0);
  Bass: array[0..7] of Integer = (45, 41, 48, 43, 45, 41, 48, 43);
var
  i: Integer;
  E, T: Single;
  N: Integer;
begin
  E := 30.0 / Tempo;                { durasi satu not 1/8 }
  ClearBuf(64 * E);
  for i := 0 to 63 do
  begin
    T := i * E;
    N := Melody[i];
    if N > 0 then
      AddTone(T, E * 0.9, NoteFreq(N + Octave), NoteFreq(N + Octave), WSquare, 0.16);
    { bass: akar & oktaf bergantian }
    N := Bass[i div 8];
    if i mod 2 = 1 then N := N + 12;
    AddTone(T, E * 0.85, NoteFreq(N), NoteFreq(N), WTriangle, 0.32);
    { hi-hat noise tiap ketukan genap, snare di ketukan 2 & 4 }
    if i mod 2 = 0 then AddTone(T, 0.02, 0, 0, WNoise, 0.06);
    if i mod 4 = 2 then AddTone(T, 0.08, 0, 0, WNoise, 0.14);
  end;
  SaveWav(FileName);
end;

{ Lagu kedua (saat bermain): E minor, lebih cepat & menghentak.
  Progresi Em - C - D - B, dengan kick drum di setiap ketukan. }
procedure MakeBattleSong(const FileName: String; Tempo: Integer);
const
  Melody: array[0..63] of Integer = (
    76, 79, 83, 79, 81, 79, 76, 74,   72, 76, 79, 76, 77, 76, 72, 71,
    74, 78, 81, 78, 79, 78, 74, 73,   71, 75, 78, 75, 76, 75, 71,  0,
    76,  0, 76, 79, 83,  0, 81, 79,   79,  0, 77, 76, 72, 74, 76,  0,
    78, 81, 86, 81, 78, 74, 78, 81,   83,  0, 78,  0, 75,  0, 71,  0);
  Bass: array[0..7] of Integer = (40, 36, 38, 35, 40, 36, 38, 35);
var
  i, N: Integer;
  E, T: Single;
begin
  E := 30.0 / Tempo;
  ClearBuf(64 * E);
  for i := 0 to 63 do
  begin
    T := i * E;
    N := Melody[i];
    if N > 0 then
    begin
      AddTone(T, E * 0.55, NoteFreq(N), NoteFreq(N), WSquare, 0.13);
      AddTone(T + E * 0.5, E * 0.4, NoteFreq(N + 12), NoteFreq(N + 12), WTriangle, 0.05);
    end;
    N := Bass[i div 8];
    AddTone(T, E * 0.45, NoteFreq(N), NoteFreq(N), WSquare, 0.10);
    if i mod 2 = 1 then N := N + 12;
    AddTone(T + E * 0.5, E * 0.45, NoteFreq(N), NoteFreq(N), WTriangle, 0.30);
    if i mod 2 = 0 then AddTone(T, 0.09, 150, 45, WTriangle, 0.55);
    if i mod 4 = 2 then AddTone(T, 0.10, 0, 0, WNoise, 0.18);
    AddTone(T + E * 0.5, 0.015, 0, 0, WNoise, 0.05);
  end;
  SaveWav(FileName);
end;

{ ---------- pemutaran ---------- }

procedure LoadSfx(i: Integer; const FileName: String);
var
  F: File;
  N: LongInt;
begin
  SetLength(SfxData[i], 0);
  if not FileExists(FileName) then Exit;
  AssignFile(F, FileName);
  FileMode := 0;
  Reset(F, 1);
  N := FileSize(F);
  SetLength(SfxData[i], N);
  if N > 0 then BlockRead(F, SfxData[i][0], N);
  CloseFile(F);
end;

procedure InitSound;
var
  i: Integer;
begin
  Randomize;
  SoundDir := ExtractFilePath(ParamStr(0)) + 'sounds\';
  if not DirectoryExists(SoundDir) then CreateDir(SoundDir);
  { "music_battle.wav" juga penanda versi: bila belum ada, semua bunyi dibuat ulang }
  if not FileExists(SoundDir + 'music_battle.wav') then
  begin
    MakeSfx;
    MakeSong(SoundDir + 'music_menu.wav', 112, 0);
    MakeBattleSong(SoundDir + 'music_battle.wav', 156);
    SetLength(Buf, 0);
    if FileExists(SoundDir + 'music_game.wav') then DeleteFile(SoundDir + 'music_game.wav');
  end;

  for i := Low(SfxNames) to High(SfxNames) do
    LoadSfx(i, SoundDir + SfxNames[i] + '.wav');
  Ready := True;
end;

procedure DoneSound;
begin
  if not Ready then Exit;
  PlaySoundA(nil, 0, 0);
  Mci('close all');
  Ready := False;
end;

procedure PlaySfx(const Name: String);
var
  i: Integer;
begin
  if (not Ready) or Muted then Exit;
  for i := Low(SfxNames) to High(SfxNames) do
    if (SfxNames[i] = Name) and (Length(SfxData[i]) > 0) then
    begin
      PlaySoundA(@SfxData[i][0], 0, SND_ASYNC or SND_MEMORY or SND_NODEFAULT);
      Exit;
    end;
end;

procedure StartBgm;
begin
  if Muted then Exit;
  if LoopMode then
  begin
    if Mci('play bgm from 0 repeat') <> 0 then
    begin
      LoopMode := False;
      Mci('play bgm from 0');
    end;
  end
  else
    Mci('play bgm from 0');
end;

procedure StopMusic;
begin
  if CurMusic = '' then Exit;
  Mci('stop bgm');
  Mci('close bgm');
  CurMusic := '';
end;

procedure PlayMusic(const Name: String);
begin
  if not Ready then Exit;
  if CurMusic = Name then Exit;
  StopMusic;
  CurMusic := Name;
  { mpegvideo mendukung "repeat" sehingga lagu berulang mulus tanpa jeda,
    walau game sedang sibuk (banner level, jeda, dsb.). Bila gagal, pakai waveaudio. }
  LoopMode := Mci('open "' + SoundDir + 'music_' + Name + '.wav" type mpegvideo alias bgm') = 0;
  if not LoopMode then
    Mci('open "' + SoundDir + 'music_' + Name + '.wav" type waveaudio alias bgm');
  StartBgm;
end;

{ Dipanggil berkala: memutar ulang musik saat habis (loop). }
procedure MusicTick;
var
  St: array[0..63] of Char;
begin
  Inc(TickCount);
  if (CurMusic = '') or Muted or LoopMode or (TickCount mod 10 <> 0) then Exit;
  St[0] := #0;
  mciSendStringA('status bgm mode', St, SizeOf(St), 0);
  if StrPas(St) = 'stopped' then Mci('play bgm from 0');
end;

procedure ToggleMute;
begin
  Muted := not Muted;
  if CurMusic <> '' then
    if Muted then Mci('stop bgm') else StartBgm;
end;

function SoundMuted: Boolean;
begin
  SoundMuted := Muted;
end;

end.
