; =====================================================================
;  FLOPPY BIRD  -  x86 MASM (32-bit), Win32 API + GDI (+ GDI+ for PNG)
;
;  Image files needed next to the .exe (or in the VS project folder):
;     welcome_light.png  instructions_light.png  levels_light.png
;     name_light.png     game_light.png
;     welcome_dark.png   instructions_dark.png   levels_dark.png
;     name_dark.png      game_dark.png           theme.png
;  (800 x 600 is best; other sizes are stretched to fit.)
;
;  Screen flow (SPACE continues on every screen)
;     Welcome -> Instructions -> Levels (1/2/3) -> Theme (1 = Light,
;     2 = Dark) -> Name entry -> Game
;  Menus start in light mode; after a theme is chosen every screen,
;  including the game, uses it.
;
;  Controls in game
;     SPACE, UP arrow or left click = flap
;     P = pause, ESC = main menu, M = sound on/off
;  Sound files (also next to the .exe or in the project folder):
;     flap.wav  hit.wav  gameover.wav  select.wav  error.wav
;  You have 3 lives (hearts, top right). Each crash costs one.
;  The best score is saved in highscore.txt (next to the .exe), so it
;  is still there after the game is closed and opened again.
; =====================================================================

.386
.model flat, stdcall
option casemap:none

includelib kernel32.lib
includelib user32.lib
includelib gdi32.lib
includelib gdiplus.lib
includelib winmm.lib

; ---------------------------------------------------------------------
;  Structures (declared here so no windows.inc is needed)
; ---------------------------------------------------------------------
POINT STRUCT
    ptX         DWORD ?
    ptY         DWORD ?
POINT ENDS

RECT STRUCT
    left        DWORD ?
    top         DWORD ?
    right       DWORD ?
    bottom      DWORD ?
RECT ENDS

WNDCLASSEXA STRUCT
    cbSize          DWORD ?
    style           DWORD ?
    lpfnWndProc     DWORD ?
    cbClsExtra      DWORD ?
    cbWndExtra      DWORD ?
    hInstance       DWORD ?
    hIcon           DWORD ?
    hCursor         DWORD ?
    hbrBackground   DWORD ?
    lpszMenuName    DWORD ?
    lpszClassName   DWORD ?
    hIconSm         DWORD ?
WNDCLASSEXA ENDS

MSGW STRUCT
    msHwnd      DWORD ?
    msMsg       DWORD ?
    msWParam    DWORD ?
    msLParam    DWORD ?
    msTime      DWORD ?
    msPt        POINT <>
MSGW ENDS

PAINTSTRUCT STRUCT
    psHdc       DWORD ?
    fErase      DWORD ?
    rcPaint     RECT <>
    fRestore    DWORD ?
    fIncUpdate  DWORD ?
    rgbReserved BYTE 32 dup(?)
PAINTSTRUCT ENDS

GDIPSTARTUPINPUT STRUCT
    GdiplusVersion              DWORD ?
    DebugEventCallback          DWORD ?
    SuppressBackgroundThread    DWORD ?
    SuppressExternalCodecs      DWORD ?
GDIPSTARTUPINPUT ENDS

; ---------------------------------------------------------------------
;  API prototypes
; ---------------------------------------------------------------------
GetModuleHandleA    PROTO :DWORD
ExitProcess         PROTO :DWORD
GetTickCount        PROTO
MultiByteToWideChar PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
GetModuleFileNameA  PROTO :DWORD,:DWORD,:DWORD
CreateFileA         PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
ReadFile            PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
WriteFile           PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
CloseHandle         PROTO :DWORD
GetFileSize         PROTO :DWORD,:DWORD
GlobalAlloc         PROTO :DWORD,:DWORD
GlobalFree          PROTO :DWORD
PlaySoundA          PROTO :DWORD,:DWORD,:DWORD

RegisterClassExA    PROTO :DWORD
CreateWindowExA     PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
ShowWindow          PROTO :DWORD,:DWORD
UpdateWindow        PROTO :DWORD
DestroyWindow       PROTO :DWORD
GetMessageA         PROTO :DWORD,:DWORD,:DWORD,:DWORD
TranslateMessage    PROTO :DWORD
DispatchMessageA    PROTO :DWORD
PostQuitMessage     PROTO :DWORD
DefWindowProcA      PROTO :DWORD,:DWORD,:DWORD,:DWORD
LoadCursorA         PROTO :DWORD,:DWORD
LoadIconA           PROTO :DWORD,:DWORD
SetTimer            PROTO :DWORD,:DWORD,:DWORD,:DWORD
KillTimer           PROTO :DWORD,:DWORD
InvalidateRect      PROTO :DWORD,:DWORD,:DWORD
BeginPaint          PROTO :DWORD,:DWORD
EndPaint            PROTO :DWORD,:DWORD
GetDC               PROTO :DWORD
ReleaseDC           PROTO :DWORD,:DWORD
AdjustWindowRect    PROTO :DWORD,:DWORD,:DWORD
FillRect            PROTO :DWORD,:DWORD,:DWORD
DrawTextA           PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
wsprintfA           PROTO C :DWORD,:DWORD,:VARARG

CreateCompatibleDC      PROTO :DWORD
CreateCompatibleBitmap  PROTO :DWORD,:DWORD,:DWORD
SelectObject            PROTO :DWORD,:DWORD
DeleteObject            PROTO :DWORD
DeleteDC                PROTO :DWORD
BitBlt                  PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
StretchBlt              PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
SetStretchBltMode       PROTO :DWORD,:DWORD
CreateSolidBrush        PROTO :DWORD
CreatePen               PROTO :DWORD,:DWORD,:DWORD
Rectangle               PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
Ellipse                 PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
Polygon                 PROTO :DWORD,:DWORD,:DWORD
RoundRect               PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
SetBkMode               PROTO :DWORD,:DWORD
SetTextColor            PROTO :DWORD,:DWORD
GetStockObject          PROTO :DWORD
CreateFontA             PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD

; GDI+ flat API (used only to load the PNG files)
GdiplusStartup              PROTO :DWORD,:DWORD,:DWORD
GdiplusShutdown             PROTO :DWORD
GdipCreateBitmapFromFile    PROTO :DWORD,:DWORD
GdipCreateHBITMAPFromBitmap PROTO :DWORD,:DWORD,:DWORD
GdipGetImageWidth           PROTO :DWORD,:DWORD
GdipGetImageHeight          PROTO :DWORD,:DWORD
GdipDisposeImage            PROTO :DWORD

; ---------------------------------------------------------------------
;  Our own procedure prototypes
; ---------------------------------------------------------------------
WinMainProc     PROTO
WndProc         PROTO :DWORD,:DWORD,:DWORD,:DWORD
InitGraphics    PROTO :DWORD
FreeGraphics    PROTO
LoadPicture     PROTO :DWORD
TryLoad         PROTO :DWORD
BuildExePath    PROTO :DWORD
BuildBackground PROTO
FillBox         PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
BeginShape      PROTO :DWORD,:DWORD,:DWORD
EndShape        PROTO :DWORD
EllipseC        PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
DrawCenterText  PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
DrawLeftText    PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
DrawImage       PROTO :DWORD
Rand            PROTO
RandRange       PROTO :DWORD,:DWORD
NewGapY         PROTO
EnterName       PROTO
LoadSounds      PROTO
LoadSoundFile   PROTO :DWORD
FreeSounds      PROTO
PlaySfx         PROTO :DWORD
LoadHighScore   PROTO
SaveHighScore   PROTO
ApplyTheme      PROTO
ThemeImg        PROTO :DWORD
StartGame       PROTO
Flap            PROTO
LoseLife        PROTO
ScrollGround    PROTO :DWORD
UpdateGame      PROTO
CheckHit        PROTO
RenderFrame     PROTO
DrawNameScreen  PROTO
DrawSelectRing  PROTO :DWORD,:DWORD
DrawGame        PROTO
DrawPipe        PROTO :DWORD,:DWORD
DrawGround      PROTO
DrawBird        PROTO :DWORD,:DWORD
DrawHearts      PROTO
OffEllipse      PROTO :DWORD,:DWORD,:DWORD,:DWORD
OffPoly         PROTO :DWORD,:DWORD
DrawGameOver    PROTO
ShowError       PROTO :DWORD
OnKey           PROTO :DWORD
OnChar          PROTO :DWORD
OnClick         PROTO

; ---------------------------------------------------------------------
;  Windows constants
; ---------------------------------------------------------------------
NULL                equ 0
FALSE               equ 0
TRUE                equ 1
CP_ACP              equ 0
WS_OVERLAPPED       equ 00000000h
WS_CAPTION          equ 00C00000h
WS_SYSMENU          equ 00080000h
WS_MINIMIZEBOX      equ 00020000h
WND_STYLE           equ WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU or WS_MINIMIZEBOX
CW_USEDEFAULT       equ 80000000h
CS_VREDRAW          equ 1
CS_HREDRAW          equ 2
SW_SHOWNORMAL       equ 1
IDC_ARROW           equ 32512
IDI_APPLICATION     equ 32512

WM_CREATE           equ 0001h
WM_DESTROY          equ 0002h
WM_PAINT            equ 000Fh
WM_ERASEBKGND       equ 0014h
WM_KEYDOWN          equ 0100h
WM_CHAR             equ 0102h
WM_TIMER            equ 0113h
WM_LBUTTONDOWN      equ 0201h

SRCCOPY             equ 00CC0020h
HALFTONE            equ 4
TRANSPARENT         equ 1
PS_SOLID            equ 0
NULL_BRUSH          equ 5
FW_BOLD             equ 700
DEFAULT_CHARSET     equ 1
ANTIALIASED_QUALITY equ 4
DT_LEFT             equ 0
DT_CENTER           equ 1
DT_SINGLELINE       equ 20h
DT_NOCLIP           equ 100h

VK_BACK             equ 08h
VK_RETURN           equ 0Dh
VK_ESCAPE           equ 1Bh
VK_SPACE            equ 20h
VK_LEFT             equ 25h
VK_UP               equ 26h
VK_RIGHT            equ 27h
VK_NUMPAD1          equ 61h

; files and sound
GENERIC_READ        equ 80000000h
GENERIC_WRITE       equ 40000000h
FILE_SHARE_READ     equ 1
CREATE_ALWAYS       equ 2
OPEN_EXISTING       equ 3
FILE_ATTRIBUTE_NORMAL equ 80h
INVALID_HANDLE_VALUE  equ -1
GMEM_FIXED          equ 0
SND_ASYNC           equ 1
SND_NODEFAULT       equ 2
SND_MEMORY          equ 4
VK_NUMPAD2          equ 62h
VK_NUMPAD3          equ 63h

; ---------------------------------------------------------------------
;  Game constants
; ---------------------------------------------------------------------
CLIENT_W        equ 800
CLIENT_H        equ 600
GROUND_Y        equ 510         ; top of the ground strip
BIRD_X          equ 150         ; bird centre x (bird never moves sideways)
BIRD_HW         equ 14          ; hitbox half width
BIRD_HH         equ 11          ; hitbox half height
PIPE_W          equ 70
CAP_OUT         equ 6           ; pipe cap sticks out this much each side
CAP_H           equ 26
NUM_PIPES       equ 4
PIPE_SPACING    equ 260
FP              equ 16          ; fixed point: 16 units = 1 pixel
GRAVITY         equ 7
FLAP_VEL        equ -120
MAX_FALL        equ 176
START_LIVES     equ 3
INVULN_FRAMES   equ 120         ; about 2 seconds of blinking after a crash
TIMER_ID        equ 1
FRAME_MS        equ 16          ; about 60 frames per second
RESTART_DELAY   equ 30          ; frames before game over accepts input
MAX_NAME        equ 20          ; longest allowed name
ERROR_FRAMES    equ 120
TUFT_GAP        equ 18          ; spacing of the scrolling grass tufts

; pre-calculated values (MASM's .if can't take maths in brackets)
CEIL_FP         equ BIRD_HH * FP
RECYCLE_X_FP    equ -1376                   ; -(PIPE_W + CAP_OUT + 10) * FP
BIRD_LEFT       equ BIRD_X - BIRD_HW
BIRD_RIGHT      equ BIRD_X + BIRD_HW
GROUND_REST_FP  equ 7984                    ; (GROUND_Y - BIRD_HH) * FP
OUCH_FRAMES     equ INVULN_FRAMES - 50

; name input box (drawn by the code on top of name.png)
BOX_L           equ 200
BOX_T           equ 255
BOX_R           equ 600
BOX_B           equ 335

; image slots: 5 per theme (light = 0..4, dark = 5..9), then the theme picker
IMG_WELCOME     equ 0
IMG_INSTR       equ 1
IMG_LEVELS      equ 2
IMG_NAME        equ 3
IMG_GAME        equ 4
SLOTS_PER_THEME equ 5
IMG_THEME       equ 10
NUM_IMAGES      equ 11

; sound effects
SFX_FLAP        equ 0
SFX_HIT         equ 1
SFX_DIE         equ 2
SFX_SELECT      equ 3
SFX_ERROR       equ 4
NUM_SFX         equ 5

THEME_LIGHT     equ 0
THEME_DARK      equ 1

; game states
ST_WELCOME      equ 0
ST_INSTR        equ 1
ST_LEVEL        equ 2
ST_THEME        equ 3
ST_NAME         equ 4
ST_READY        equ 5
ST_PLAY         equ 6
ST_PAUSE        equ 7
ST_OVER         equ 8

; colours (COLORREF = 00BBGGRRh)
C_WHITE         equ 00FFFFFFh
C_OUTLINE       equ 00321428h
C_SHADOW        equ 003C2820h
C_YELLOW        equ 003CD6FFh
C_RED           equ 005A78FFh
C_ERROR         equ 003030E0h
C_TEXT_DARK     equ 0046283Ch
C_TEXT_BROWN    equ 003C5078h
C_CREAM         equ 00D6F4FFh
C_SKY           equ 00CAC04Eh
C_SUN           equ 0046D6FFh
C_SUN_LN        equ 0028AAF0h
C_MOON          equ 00FFF0ECh
; bird (new colours: red-orange body, teal crest)
C_BODY          equ 00425CEEh
C_BELLY         equ 0078DEFFh
C_WING          equ 006E96FFh
C_CREST         equ 00B4BE3Ch
C_BEAK          equ 0028B8FFh
C_TAIL          equ 002C34B0h
C_PUPIL         equ 0028141Eh
C_CHEEK         equ 00968CFFh
C_HEART         equ 003C32E6h
C_SELECT        equ 0046C4FFh

; =====================================================================
.data
szClass         db "FloppyBirdClass",0
szTitle         db "Floppy Bird",0
szFontName      db "Arial",0

; ---- image file names (change these if yours are named differently) ----
szImgWelcomeL   db "welcome_light.png",0
szImgInstrL     db "instructions_light.png",0
szImgLevelsL    db "levels_light.png",0
szImgNameL      db "name_light.png",0
szImgGameL      db "game_light.png",0
szImgWelcomeD   db "welcome_dark.png",0
szImgInstrD     db "instructions_dark.png",0
szImgLevelsD    db "levels_dark.png",0
szImgNameD      db "name_dark.png",0
szImgGameD      db "game_dark.png",0
szImgTheme      db "theme.png",0
imgFiles        dd offset szImgWelcomeL, offset szImgInstrL, offset szImgLevelsL, offset szImgNameL, offset szImgGameL
                dd offset szImgWelcomeD, offset szImgInstrD, offset szImgLevelsD, offset szImgNameD, offset szImgGameD
                dd offset szImgTheme

; hint shown if an image is missing
szHintWelcome   db "Press SPACE to continue      ESC = quit",0
szHintInstr     db "Press SPACE to continue      ESC = back",0
szHintLevels    db "1 / 2 / 3 = pick level      SPACE = continue",0
szHintName      db "Type your name (letters only), then press SPACE",0
szHintGame      db " ",0
; ---- sound files (WAV, next to the pictures) ----
szSfxFlap       db "flap.wav",0
szSfxHit        db "hit.wav",0
szSfxDie        db "gameover.wav",0
szSfxSelect     db "select.wav",0
szSfxError      db "error.wav",0
sfxFiles        dd offset szSfxFlap, offset szSfxHit, offset szSfxDie
                dd offset szSfxSelect, offset szSfxError
; a sound can't cut off a more important one that is still playing
sfxPrio         dd 1, 3, 4, 1, 2            ; flap, hit, die, select, error
sfxLen          dd 8, 21, 59, 5, 16         ; length in frames (~64 per second)
szMuted         db "Sound off (M)",0

; ---- high score file (plain text, saved next to the .exe) ----
szScoreFile     db "highscore.txt",0

szHintTheme     db "1 = Light    2 = Dark      SPACE = continue",0
imgHints        dd offset szHintWelcome, offset szHintInstr, offset szHintLevels, offset szHintName, offset szHintGame
                dd offset szHintWelcome, offset szHintInstr, offset szHintLevels, offset szHintName, offset szHintGame
                dd offset szHintTheme
szMissingFmt    db "Image not found: %s",0

szNumFmt        db "%d",0
szScoreFmt      db "Score: %d",0
szBestFmt       db "Best: %d",0
szPlayerFmt     db "Player: %s",0
szHudFmt        db "%s  (%s)",0
szLevelFmt      db "Level: %s",0
szNameCursor    db "%s_",0
szNameNoCursor  db "%s ",0

szEasy          db "Easy",0
szMedium        db "Medium",0
szHard          db "Hard",0
levelNames      dd offset szEasy, offset szMedium, offset szHard

szGetReady      db "Get Ready!",0
szTapHint       db "Press SPACE or click to flap",0
szPaused        db "PAUSED",0
szPauseHint     db "P = continue      ESC = menu",0
szOuch          db "OUCH!  You lost a life",0
szGameOver      db "GAME OVER",0
szAgain         db "SPACE or click = play again",0
szMenuHint      db "ESC = main menu",0
szNewBest       db "NEW BEST!",0

szErrLetters    db "Only letters A-Z or a-z are allowed",0
szErrEmpty      db "Please type your name first",0
szErrTooLong    db "Name can be at most 20 letters",0

; per level: Easy, Medium, Hard  (fixed point: 16 = 1 pixel per frame)
levelSpeed      dd 40, 56, 72       ; 2.5, 3.5, 4.5 pixels per frame
levelGap        dd 190, 160, 135    ; vertical gap between pipes (pixels)


; shapes as (dx, dy) offsets from a centre point
tailPts         dd -15,-2,  -28,-11,  -23,1,  -29,10,  -14,6
crest1Pts       dd -7,-13,  -4,-23,  0,-14
crest2Pts       dd -1,-15,  3,-25,  6,-15
crest3Pts       dd 5,-14,  10,-21,  10,-11
beakPts         dd 15,-3,  28,1,  15,6
heartPts        dd 0,-4,  0,-6,  3,-9,  8,-11,  14,-8,  16,-3,  14,3,  8,8,  3,13,  0,17
                dd 0,18,  0,17,  -3,13,  -8,8,  -14,3,  -16,-3,  -14,-8,  -8,-11,  -3,-9,  0,-6
HEART_PTS       equ 20

; ---- in-game backgrounds drawn in code (match game_light.png / game_dark.png) ----
SKY_BAND        equ 3
NUM_BANDS       equ 170
skyLight        dd 0E69E4Eh, 0E69E4Eh, 0E69E4Fh, 0E69F4Fh, 0E69F50h, 0E69F50h, 0E6A051h, 0E6A051h
                dd 0E6A052h, 0E7A152h, 0E7A153h, 0E7A153h, 0E7A254h, 0E7A254h, 0E7A355h, 0E7A355h
                dd 0E7A356h, 0E8A456h, 0E8A457h, 0E8A457h, 0E8A558h, 0E8A558h, 0E8A559h, 0E8A659h
                dd 0E8A65Ah, 0E8A65Ah, 0E9A75Bh, 0E9A75Bh, 0E9A75Ch, 0E9A85Ch, 0E9A85Dh, 0E9A85Dh
                dd 0E9A95Eh, 0E9A95Eh, 0EAAA5Fh, 0EAAA5Fh, 0EAAA60h, 0EAAB60h, 0EAAB61h, 0EAAB61h
                dd 0EAAC62h, 0EAAC62h, 0EAAC63h, 0EBAD63h, 0EBAD64h, 0EBAD64h, 0EBAE65h, 0EBAE65h
                dd 0EBAE66h, 0EBAF66h, 0EBAF67h, 0EBAF67h, 0ECB068h, 0ECB068h, 0ECB169h, 0ECB169h
                dd 0ECB16Ah, 0ECB26Ah, 0ECB26Bh, 0ECB26Bh, 0EDB36Ch, 0EDB36Ch, 0EDB36Dh, 0EDB46Dh
                dd 0EDB46Eh, 0EDB46Eh, 0EDB56Fh, 0EDB56Fh, 0EDB570h, 0EEB670h, 0EEB671h, 0EEB771h
                dd 0EEB772h, 0EEB772h, 0EEB873h, 0EEB873h, 0EEB874h, 0EFB974h, 0EFB975h, 0EFB975h
                dd 0EFBA76h, 0EFBA76h, 0EFBA77h, 0EFBB77h, 0EFBB78h, 0EFBB78h, 0F0BC79h, 0F0BC79h
                dd 0F0BC7Ah, 0F0BD7Ah, 0F0BD7Bh, 0F0BE7Bh, 0F0BE7Ch, 0F0BE7Ch, 0F1BF7Dh, 0F1BF7Dh
                dd 0F1BF7Eh, 0F1C07Eh, 0F1C07Fh, 0F1C07Fh, 0F1C180h, 0F1C180h, 0F1C181h, 0F2C281h
                dd 0F2C282h, 0F2C282h, 0F2C383h, 0F2C383h, 0F2C384h, 0F2C484h, 0F2C485h, 0F3C585h
                dd 0F3C586h, 0F3C586h, 0F3C687h, 0F3C687h, 0F3C688h, 0F3C788h, 0F3C789h, 0F3C789h
                dd 0F4C88Ah, 0F4C88Bh, 0F4C98Ch, 0F4C98Dh, 0F4CA8Dh, 0F4CA8Eh, 0F4CA8Fh, 0F4CB90h
                dd 0F4CB91h, 0F4CC92h, 0F5CC92h, 0F5CD93h, 0F5CD94h, 0F5CE95h, 0F5CE96h, 0F5CF97h
                dd 0F5CF98h, 0F5CF98h, 0F5D099h, 0F5D09Ah, 0F6D19Bh, 0F6D19Ch, 0F6D29Dh, 0F6D29Eh
                dd 0F6D39Eh, 0F6D39Fh, 0F6D3A0h, 0F6D4A1h, 0F6D4A2h, 0F6D5A3h, 0F7D5A3h, 0F7D6A4h
                dd 0F7D6A5h, 0F7D7A6h, 0F7D7A7h, 0F7D8A8h, 0F7D8A9h, 0F7D8A9h, 0F7D9AAh, 0F7D9ABh
                dd 0F8DAACh, 0F8DAADh, 0F8DBAEh, 0F8DBAFh, 0F8DCAFh, 0F8DCB0h, 0F8DCB1h, 0F8DDB2h
                dd 0F8DDB3h, 0F8DEB4h
skyDark         dd 0240C06h, 0240C06h, 0250C06h, 0250C06h, 0250C06h, 0260D06h, 0260D06h, 0270D06h
                dd 0270D07h, 0280E07h, 0280E07h, 0280E07h, 0290E07h, 0290E07h, 02A0F07h, 02A0F07h
                dd 02B0F08h, 02B0F08h, 02C1008h, 02C1008h, 02C1008h, 02D1008h, 02D1008h, 02E1108h
                dd 02E1109h, 02F1109h, 02F1109h, 02F1109h, 0301209h, 0301209h, 0311209h, 0311209h
                dd 032130Ah, 032130Ah, 033130Ah, 033130Ah, 033130Ah, 034140Ah, 034140Ah, 035140Bh
                dd 035140Bh, 036150Bh, 036150Bh, 036150Bh, 037150Bh, 037150Bh, 038160Bh, 038160Ch
                dd 039160Ch, 039160Ch, 03A170Ch, 03A170Ch, 03A170Ch, 03B170Ch, 03B170Ch, 03C180Dh
                dd 03C180Dh, 03D180Dh, 03D180Dh, 03D180Dh, 03E190Dh, 03E190Dh, 03F190Dh, 03F190Eh
                dd 0401A0Eh, 0401A0Eh, 0401A0Eh, 0411A0Eh, 0411A0Eh, 0421B0Eh, 0421B0Eh, 0431B0Fh
                dd 0431B0Fh, 0441C0Fh, 0441C0Fh, 0441C0Fh, 0451C0Fh, 0451C0Fh, 0461D0Fh, 0461D10h
                dd 0471D10h, 0471D10h, 0471D10h, 0481E10h, 0481E10h, 0491E10h, 0491E11h, 04A1F11h
                dd 04A1F11h, 04B1F11h, 04B1F11h, 04B1F11h, 04C2011h, 04C2011h, 04D2012h, 04D2012h
                dd 04E2112h, 04E2112h, 04E2112h, 04F2112h, 04F2112h, 0502212h, 0502213h, 0512213h
                dd 0512213h, 0522313h, 0522313h, 0522313h, 0532313h, 0532313h, 0542414h, 0542414h
                dd 0552514h, 0562515h, 0562615h, 0572615h, 0572615h, 0582716h, 0592716h, 0592816h
                dd 05A2817h, 05A2917h, 05B2917h, 05C2A17h, 05C2A18h, 05D2A18h, 05D2B18h, 05E2B19h
                dd 05F2C19h, 05F2C19h, 0602D19h, 0602D1Ah, 0612E1Ah, 0622E1Ah, 0622E1Bh, 0632F1Bh
                dd 0632F1Bh, 064301Bh, 065301Ch, 065311Ch, 066311Ch, 066321Dh, 067321Dh, 068321Dh
                dd 068331Dh, 069331Eh, 069341Eh, 06A341Eh, 06B351Fh, 06B351Fh, 06C361Fh, 06C3620h
                dd 06D3620h, 06E3720h, 06E3720h, 06F3821h, 06F3821h, 0703921h, 0713922h, 0713A22h
                dd 0723A22h, 0723A22h, 0733B23h, 0743B23h, 0743C23h, 0753C24h, 0753D24h, 0763D24h
                dd 0773E24h, 0773E25h
NUM_STARS       equ 78
starData        dd 241,155,2,  738,202,3,  158,46,2,  20,205,2,  783,30,2,  532,274,2,  283,88,2,  268,109,2
                dd 198,84,2,  296,190,2,  620,172,3,  518,127,2,  253,242,2,  91,280,2,  7,149,2,  783,260,2
                dd 423,216,2,  441,231,2,  238,156,2,  44,41,2,  473,143,3,  717,175,2,  422,103,3,  282,94,2
                dd 446,164,2,  331,51,2,  725,117,2,  783,298,2,  125,169,2,  297,235,2,  43,182,2,  292,167,2
                dd 330,147,2,  156,210,2,  300,98,3,  299,69,2,  390,81,2,  586,4,2,  45,232,2,  373,185,2
                dd 585,49,3,  212,217,2,  116,30,2,  56,86,2,  621,20,3,  596,127,2,  36,62,2,  792,209,2
                dd 489,103,2,  449,210,3,  37,112,3,  454,127,3,  220,255,2,  32,18,2,  259,124,2,  790,118,3
                dd 267,72,2,  52,161,2,  583,206,2,  506,198,2,  440,107,2,  344,151,3,  657,161,3,  540,110,2
                dd 346,200,3,  76,143,2,  45,202,2,  785,137,2,  171,237,3,  764,206,3,  223,1,2,  160,6,2
                dd 118,202,3,  227,281,2,  206,82,2,  575,241,3,  27,40,2,  712,57,3
NUM_CLOUD_ELL   equ 20
cloudData       dd 90,95,28,20,  120,83,32,26,  152,95,28,20,  122,103,48,16,  316,160,22,16,  340,150,26,21
                dd 366,160,22,16,  342,166,38,13,  474,70,24,17,  500,60,27,22,  527,70,24,17,  502,77,41,14
                dd 209,255,20,14,  230,247,22,18,  252,255,20,14,  231,261,34,11,  712,215,21,15,  735,206,24,20
                dd 759,215,21,15,  736,221,36,12
HILL1_PTS       equ 83
hill1Pts        dd 0,600,  0,438,  10,444,  20,449,  30,452,  40,454,  50,453,  60,451,  70,446,  80,440
                dd 90,432,  100,423,  110,412,  120,402,  130,392,  140,383,  150,375,  160,368,  170,363,  180,360
                dd 190,359,  200,360,  210,362,  220,366,  230,370,  240,374,  250,379,  260,383,  270,386,  280,388
                dd 290,388,  300,388,  310,386,  320,383,  330,379,  340,375,  350,372,  360,368,  370,366,  380,365
                dd 390,366,  400,368,  410,372,  420,378,  430,386,  440,395,  450,405,  460,415,  470,425,  480,434
                dd 490,442,  500,449,  510,454,  520,456,  530,457,  540,455,  550,452,  560,447,  570,441,  580,434
                dd 590,426,  600,419,  610,412,  620,407,  630,402,  640,399,  650,398,  660,397,  670,398,  680,400
                dd 690,402,  700,405,  710,407,  720,409,  730,409,  740,408,  750,406,  760,402,  770,397,  780,390
                dd 790,383,  800,375,  800,600
HILL2_PTS       equ 83
hill2Pts        dd 0,600,  0,474,  10,477,  20,479,  30,480,  40,479,  50,477,  60,473,  70,468,  80,461
                dd 90,454,  100,446,  110,439,  120,431,  130,424,  140,419,  150,414,  160,411,  170,409,  180,409
                dd 190,410,  200,412,  210,415,  220,418,  230,421,  240,425,  250,428,  260,430,  270,431,  280,431
                dd 290,431,  300,429,  310,427,  320,424,  330,421,  340,419,  350,416,  360,415,  370,415,  380,416
                dd 390,418,  400,421,  410,426,  420,432,  430,439,  440,446,  450,454,  460,461,  470,468,  480,474
                dd 490,478,  500,481,  510,483,  520,483,  530,481,  540,478,  550,474,  560,469,  570,464,  580,458
                dd 590,453,  600,448,  610,444,  620,440,  630,438,  640,437,  650,437,  660,438,  670,440,  680,442
                dd 690,443,  700,445,  710,446,  720,446,  730,445,  740,443,  750,440,  760,436,  770,431,  780,425
                dd 790,419,  800,413,  800,600
HILL3_PTS       equ 83
hill3Pts        dd 0,600,  0,476,  10,475,  20,474,  30,473,  40,472,  50,471,  60,472,  70,472,  80,474
                dd 90,476,  100,479,  110,483,  120,487,  130,491,  140,495,  150,498,  160,501,  170,503,  180,504
                dd 190,504,  200,503,  210,501,  220,498,  230,494,  240,490,  250,485,  260,480,  270,475,  280,471
                dd 290,467,  300,464,  310,462,  320,460,  330,460,  340,460,  350,461,  360,463,  370,464,  380,466
                dd 390,468,  400,469,  410,469,  420,470,  430,469,  440,468,  450,466,  460,464,  470,462,  480,459
                dd 490,457,  500,455,  510,453,  520,453,  530,453,  540,454,  550,456,  560,459,  570,463,  580,468
                dd 590,473,  600,478,  610,483,  620,488,  630,492,  640,496,  650,499,  660,500,  670,501,  680,500
                dd 690,499,  700,497,  710,494,  720,491,  730,488,  740,485,  750,483,  760,481,  770,479,  780,478
                dd 790,478,  800,479,  800,600
C_MOON_CUT      equ 032130Ah

; per-theme colours: Light, Dark
themePipe       dd 0060B050h, 00648C28h
themePipeLight  dd 008CDC8Ch, 008CAF46h
themePipeLine   dd 003A1822h, 001E0A06h
themeGround     dd 004E9C42h, 00422C12h
themeGrass      dd 0068CE7Ch, 00745C28h
themeHill1      dd 0096D69Eh, 007C462Eh
themeHill2      dd 006EBC6Ch, 00643420h
themeHill3      dd 005C9642h, 004C2616h

gdipInput       GDIPSTARTUPINPUT <1, 0, 0, 0>

; =====================================================================
.data?
hInst           dd ?
hWnd            dd ?
hBackDC         dd ?        ; back buffer (everything is drawn here)
hBackBmp        dd ?
hOldBackBmp     dd ?
hBgDC           dd ?        ; pre-drawn sky / city / clouds
hBgBmp          dd ?
hOldBgBmp       dd ?
hImgDC          dd ?        ; used to blit the loaded pictures
hFontBig        dd ?
hFontMid        dd ?
hFontSmall      dd ?
hShapePen       dd ?
hShapeBrush     dd ?
hOldPen         dd ?
hOldBrush       dd ?

gdipToken       dd ?
gpTmp           dd ?        ; temporary GDI+ bitmap
hbTmp           dd ?
wTmp            dd ?
hTmp            dd ?
wideName        dw 260 dup(?)
pathBuf         db 260 dup(?)

hImg            dd NUM_IMAGES dup(?)    ; HBITMAP per screen (0 = missing)
imgW            dd NUM_IMAGES dup(?)
imgH            dd NUM_IMAGES dup(?)

gState          dd ?
gLevel          dd ?
gSelLevel       dd ?        ; highlighted card on the level screen
gTheme          dd ?        ; THEME_LIGHT or THEME_DARK
gSelTheme       dd ?        ; highlighted card on the theme screen
gPipeCol        dd ?        ; colours of the current theme
gPipeLight      dd ?
gPipeLine       dd ?
gGroundCol      dd ?
gGrassCol       dd ?
gSpeed          dd ?        ; fixed point
gGap            dd ?
gBirdY          dd ?        ; fixed point
gBirdVel        dd ?        ; fixed point
gScore          dd ?
gBest           dd ?        ; loaded from / saved to highscore.txt
gNewBest        dd ?        ; 1 if the last game beat the old best
scoreBuf        db 16 dup(?)    ; text of the high score file
gLives          dd ?
gInvuln         dd ?        ; frames of invincibility left after a crash
gSeed           dd ?
gTick           dd ?
gOverTick       dd ?
gGroundOff      dd ?        ; fixed point
gOx             dd ?        ; shape drawing origin
gOy             dd ?

gName           db MAX_NAME + 1 dup(?)
gNameLen        dd ?
sfxData         dd NUM_SFX dup(?)       ; WAV files loaded into memory
gSfxUntil       dd ?
gSfxPrio        dd ?
gMute           dd ?
bytesRead       dd ?
gSkipChar       dd ?        ; swallow the WM_CHAR of the key that opened the name screen
gErrMsg         dd ?
gErrTimer       dd ?

pipeX           dd NUM_PIPES dup(?)     ; fixed point
pipeGap         dd NUM_PIPES dup(?)     ; y of the top of each gap (pixels)
pipePassed      dd NUM_PIPES dup(?)

ptBuf           POINT 24 dup(<>)
textBuf         db 128 dup(?)

; =====================================================================
.code
main:
    invoke GetModuleHandleA, NULL
    mov hInst, eax
    invoke WinMainProc
    invoke ExitProcess, eax

; ---------------------------------------------------------------------
WinMainProc proc uses esi edi
    LOCAL wc:WNDCLASSEXA
    LOCAL msg:MSGW
    LOCAL rc:RECT

    mov wc.cbSize, sizeof WNDCLASSEXA
    mov wc.style, CS_HREDRAW or CS_VREDRAW
    mov wc.lpfnWndProc, offset WndProc
    mov wc.cbClsExtra, 0
    mov wc.cbWndExtra, 0
    mov eax, hInst
    mov wc.hInstance, eax
    invoke LoadIconA, NULL, IDI_APPLICATION
    mov wc.hIcon, eax
    mov wc.hIconSm, eax
    invoke LoadCursorA, NULL, IDC_ARROW
    mov wc.hCursor, eax
    mov wc.hbrBackground, 0
    mov wc.lpszMenuName, 0
    mov wc.lpszClassName, offset szClass
    invoke RegisterClassExA, addr wc

    ; make the client area exactly 800 x 600
    mov rc.left, 0
    mov rc.top, 0
    mov rc.right, CLIENT_W
    mov rc.bottom, CLIENT_H
    invoke AdjustWindowRect, addr rc, WND_STYLE, FALSE
    mov esi, rc.right
    sub esi, rc.left
    mov edi, rc.bottom
    sub edi, rc.top

    invoke CreateWindowExA, 0, addr szClass, addr szTitle, WND_STYLE,
                            CW_USEDEFAULT, CW_USEDEFAULT, esi, edi,
                            NULL, NULL, hInst, NULL
    mov hWnd, eax
    invoke ShowWindow, hWnd, SW_SHOWNORMAL
    invoke UpdateWindow, hWnd

msgLoop:
    invoke GetMessageA, addr msg, NULL, 0, 0
    cmp eax, 0
    jle msgDone
    invoke TranslateMessage, addr msg
    invoke DispatchMessageA, addr msg
    jmp msgLoop
msgDone:
    mov eax, msg.msWParam
    ret
WinMainProc endp

; ---------------------------------------------------------------------
WndProc proc hWin:DWORD, uMsg:DWORD, wParam:DWORD, lParam:DWORD
    LOCAL ps:PAINTSTRUCT

    .if uMsg == WM_CREATE
        mov gTheme, THEME_LIGHT         ; menus start in light mode
        mov gSelTheme, THEME_LIGHT
        invoke InitGraphics, hWin
        invoke LoadSounds
        invoke GetTickCount
        mov gSeed, eax
        mov gState, ST_WELCOME
        invoke LoadHighScore            ; best score from last time (0 if no file)
        mov gSelLevel, 0
        invoke SetTimer, hWin, TIMER_ID, FRAME_MS, NULL

    .elseif uMsg == WM_TIMER
        invoke UpdateGame
        invoke InvalidateRect, hWin, NULL, FALSE

    .elseif uMsg == WM_ERASEBKGND
        mov eax, 1                      ; we paint everything ourselves
        ret

    .elseif uMsg == WM_PAINT
        invoke BeginPaint, hWin, addr ps
        invoke RenderFrame
        invoke BitBlt, ps.psHdc, 0, 0, CLIENT_W, CLIENT_H, hBackDC, 0, 0, SRCCOPY
        invoke EndPaint, hWin, addr ps

    .elseif uMsg == WM_KEYDOWN
        mov eax, lParam
        test eax, 40000000h             ; ignore auto-repeat while key is held
        .if ZERO?
            invoke OnKey, wParam
        .endif

    .elseif uMsg == WM_CHAR             ; typed characters (name entry)
        invoke OnChar, wParam

    .elseif uMsg == WM_LBUTTONDOWN
        invoke OnClick

    .elseif uMsg == WM_DESTROY
        invoke KillTimer, hWin, TIMER_ID
        invoke FreeSounds
        invoke FreeGraphics
        invoke PostQuitMessage, 0

    .else
        invoke DefWindowProcA, hWin, uMsg, wParam, lParam
        ret
    .endif
    xor eax, eax
    ret
WndProc endp

; =====================================================================
;  Setup / cleanup
; =====================================================================
InitGraphics proc uses esi hWin:DWORD
    LOCAL hdc:DWORD

    invoke GetDC, hWin
    mov hdc, eax

    invoke CreateCompatibleDC, hdc
    mov hBackDC, eax
    invoke CreateCompatibleBitmap, hdc, CLIENT_W, CLIENT_H
    mov hBackBmp, eax
    invoke SelectObject, hBackDC, hBackBmp
    mov hOldBackBmp, eax

    invoke CreateCompatibleDC, hdc
    mov hBgDC, eax
    invoke CreateCompatibleBitmap, hdc, CLIENT_W, CLIENT_H
    mov hBgBmp, eax
    invoke SelectObject, hBgDC, hBgBmp
    mov hOldBgBmp, eax

    invoke CreateCompatibleDC, hdc
    mov hImgDC, eax

    invoke ReleaseDC, hWin, hdc
    invoke SetBkMode, hBackDC, TRANSPARENT
    invoke SetStretchBltMode, hBackDC, HALFTONE

    ; ---- load the PNG screens with GDI+ ----
    invoke GdiplusStartup, addr gdipToken, addr gdipInput, NULL
    xor esi, esi
    .while esi < NUM_IMAGES
        invoke LoadPicture, esi
        inc esi
    .endw

    invoke CreateFontA, 60, 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET,
                        0, 0, ANTIALIASED_QUALITY, 0, addr szFontName
    mov hFontBig, eax
    invoke CreateFontA, 38, 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET,
                        0, 0, ANTIALIASED_QUALITY, 0, addr szFontName
    mov hFontMid, eax
    invoke CreateFontA, 22, 0, 0, 0, FW_BOLD, 0, 0, 0, DEFAULT_CHARSET,
                        0, 0, ANTIALIASED_QUALITY, 0, addr szFontName
    mov hFontSmall, eax

    invoke ApplyTheme
    ret
InitGraphics endp

; Loads imgFiles[idx] (PNG, JPG or BMP) into hImg[idx] as a GDI bitmap.
; Looks in the current folder first, then in the folder of the .exe.
LoadPicture proc uses esi idx:DWORD
    mov esi, idx
    mov hImg[esi*4], 0
    invoke TryLoad, imgFiles[esi*4]
    .if eax == 0
        invoke BuildExePath, imgFiles[esi*4]
        invoke TryLoad, addr pathBuf
    .endif
    .if eax
        mov eax, hbTmp
        mov hImg[esi*4], eax
        mov eax, wTmp
        mov imgW[esi*4], eax
        mov eax, hTmp
        mov imgH[esi*4], eax
    .endif
    ret
LoadPicture endp

; eax = 1 if the file loaded (result in hbTmp, wTmp, hTmp)
TryLoad proc uses ebx pName:DWORD
    ; GDI+ wants a wide (UTF-16) file name
    invoke MultiByteToWideChar, CP_ACP, 0, pName, -1, addr wideName, 260
    mov gpTmp, 0
    invoke GdipCreateBitmapFromFile, addr wideName, addr gpTmp
    .if eax != 0                        ; 0 = Ok
        xor eax, eax
        ret
    .endif
    mov hbTmp, 0
    invoke GdipCreateHBITMAPFromBitmap, gpTmp, addr hbTmp, 0FF000000h
    mov ebx, eax
    invoke GdipGetImageWidth, gpTmp, addr wTmp
    invoke GdipGetImageHeight, gpTmp, addr hTmp
    invoke GdipDisposeImage, gpTmp
    xor eax, eax
    .if ebx == 0 && hbTmp != 0
        mov eax, 1
    .endif
    ret
TryLoad endp

; pathBuf = folder of the .exe + pName
BuildExePath proc uses esi edi pName:DWORD
    invoke GetModuleFileNameA, NULL, addr pathBuf, 260
    mov edi, offset pathBuf
    mov esi, edi                        ; esi = just after the last '\'
scanPath:
    mov al, [edi]
    cmp al, 0
    je scanDone
    inc edi
    cmp al, '\'
    jne scanPath
    mov esi, edi
    jmp scanPath
scanDone:
    mov edx, pName
copyName:
    mov al, [edx]
    mov [esi], al
    inc edx
    inc esi
    test al, al
    jnz copyName
    ret
BuildExePath endp

FreeGraphics proc uses esi
    invoke SelectObject, hBackDC, hOldBackBmp
    invoke DeleteObject, hBackBmp
    invoke DeleteDC, hBackDC
    invoke SelectObject, hBgDC, hOldBgBmp
    invoke DeleteObject, hBgBmp
    invoke DeleteDC, hBgDC
    invoke DeleteDC, hImgDC
    xor esi, esi
    .while esi < NUM_IMAGES
        mov eax, hImg[esi*4]
        .if eax
            invoke DeleteObject, eax
        .endif
        inc esi
    .endw
    invoke DeleteObject, hFontBig
    invoke DeleteObject, hFontMid
    invoke DeleteObject, hFontSmall
    invoke GdiplusShutdown, gdipToken
    ret
FreeGraphics endp

; Puts the game background into hBgDC: game_light.png or game_dark.png,
; or if that file is missing, the same scene drawn in code
BuildBackground proc uses ebx esi edi
    invoke ThemeImg, IMG_GAME
    mov esi, eax
    mov eax, hImg[esi*4]
    .if eax
        invoke SelectObject, hImgDC, eax
        mov ebx, eax
        .if imgW[esi*4] == CLIENT_W && imgH[esi*4] == CLIENT_H
            invoke BitBlt, hBgDC, 0, 0, CLIENT_W, CLIENT_H, hImgDC, 0, 0, SRCCOPY
        .else
            invoke SetStretchBltMode, hBgDC, HALFTONE
            invoke StretchBlt, hBgDC, 0, 0, CLIENT_W, CLIENT_H, hImgDC, 0, 0,
                               imgW[esi*4], imgH[esi*4], SRCCOPY
        .endif
        invoke SelectObject, hImgDC, ebx
        ret
    .endif

    ; ---- no picture: draw the same scene in code ----
    ; sky gradient
    .if gTheme == THEME_DARK
        mov ebx, offset skyDark
    .else
        mov ebx, offset skyLight
    .endif
    xor esi, esi
    xor edi, edi
    .while esi < NUM_BANDS
        lea ecx, [edi + SKY_BAND]
        invoke FillBox, hBgDC, 0, edi, CLIENT_W, ecx, dword ptr [ebx + esi*4]
        add edi, SKY_BAND
        inc esi
    .endw

    .if gTheme == THEME_DARK
        ; stars (x, y, size)
        mov esi, offset starData
        mov edi, NUM_STARS
        .while edi > 0
            mov eax, [esi]
            mov ecx, [esi+4]
            mov ebx, [esi+8]
            lea edx, [eax + ebx]
            add ebx, ecx
            invoke FillBox, hBgDC, eax, ecx, edx, ebx, C_WHITE
            add esi, 12
            dec edi
        .endw
        ; crescent moon: full moon, then a sky coloured circle over it
        invoke BeginShape, hBgDC, C_MOON, C_MOON
        invoke Ellipse, hBgDC, 610, 60, 690, 140
        invoke EndShape, hBgDC
        invoke BeginShape, hBgDC, C_MOON_CUT, C_MOON_CUT
        invoke Ellipse, hBgDC, 628, 52, 708, 132
        invoke EndShape, hBgDC
    .else
        ; sun
        invoke BeginShape, hBgDC, C_SUN, C_SUN_LN
        invoke Ellipse, hBgDC, 604, 59, 696, 151
        invoke EndShape, hBgDC
        ; clouds (centre x, centre y, radius x, radius y)
        invoke BeginShape, hBgDC, C_WHITE, C_WHITE
        mov esi, offset cloudData
        mov edi, NUM_CLOUD_ELL
        .while edi > 0
            invoke EllipseC, hBgDC, dword ptr [esi], dword ptr [esi+4], dword ptr [esi+8], dword ptr [esi+12]
            add esi, 16
            dec edi
        .endw
        invoke EndShape, hBgDC
    .endif

    ; three layers of hills, back to front
    mov ebx, gTheme
    invoke BeginShape, hBgDC, themeHill1[ebx*4], themeHill1[ebx*4]
    invoke Polygon, hBgDC, addr hill1Pts, HILL1_PTS
    invoke EndShape, hBgDC
    invoke BeginShape, hBgDC, themeHill2[ebx*4], themeHill2[ebx*4]
    invoke Polygon, hBgDC, addr hill2Pts, HILL2_PTS
    invoke EndShape, hBgDC
    invoke BeginShape, hBgDC, themeHill3[ebx*4], themeHill3[ebx*4]
    invoke Polygon, hBgDC, addr hill3Pts, HILL3_PTS
    invoke EndShape, hBgDC
    ret
BuildBackground endp

; copies the colours of gTheme into the g...Col variables and redraws the
; game background
ApplyTheme proc
    mov eax, gTheme
    mov ecx, themePipe[eax*4]
    mov gPipeCol, ecx
    mov ecx, themePipeLight[eax*4]
    mov gPipeLight, ecx
    mov ecx, themePipeLine[eax*4]
    mov gPipeLine, ecx
    mov ecx, themeGround[eax*4]
    mov gGroundCol, ecx
    mov ecx, themeGrass[eax*4]
    mov gGrassCol, ecx
    invoke BuildBackground
    ret
ApplyTheme endp

; eax = image index of a screen slot for the current theme
ThemeImg proc slot:DWORD
    mov eax, gTheme
    imul eax, eax, SLOTS_PER_THEME
    add eax, slot
    ret
ThemeImg endp

; =====================================================================
;  Small GDI helpers
; =====================================================================
FillBox proc hdc:DWORD, x1:DWORD, y1:DWORD, x2:DWORD, y2:DWORD, colour:DWORD
    LOCAL rc:RECT
    LOCAL hbr:DWORD
    mov eax, x1
    mov rc.left, eax
    mov eax, y1
    mov rc.top, eax
    mov eax, x2
    mov rc.right, eax
    mov eax, y2
    mov rc.bottom, eax
    invoke CreateSolidBrush, colour
    mov hbr, eax
    invoke FillRect, hdc, addr rc, hbr
    invoke DeleteObject, hbr
    ret
FillBox endp

; select a fill brush + 2 px outline pen; call EndShape when done
BeginShape proc hdc:DWORD, fillC:DWORD, lineC:DWORD
    invoke CreatePen, PS_SOLID, 2, lineC
    mov hShapePen, eax
    invoke CreateSolidBrush, fillC
    mov hShapeBrush, eax
    invoke SelectObject, hdc, hShapePen
    mov hOldPen, eax
    invoke SelectObject, hdc, hShapeBrush
    mov hOldBrush, eax
    ret
BeginShape endp

EndShape proc hdc:DWORD
    invoke SelectObject, hdc, hOldPen
    invoke SelectObject, hdc, hOldBrush
    invoke DeleteObject, hShapePen
    invoke DeleteObject, hShapeBrush
    ret
EndShape endp

; ellipse by centre and radii
EllipseC proc uses ebx hdc:DWORD, cenX:DWORD, cenY:DWORD, rx:DWORD, ry:DWORD
    mov eax, cenX
    sub eax, rx
    mov ecx, cenY
    sub ecx, ry
    mov edx, cenX
    add edx, rx
    mov ebx, cenY
    add ebx, ry
    invoke Ellipse, hdc, eax, ecx, edx, ebx
    ret
EllipseC endp

; centred text across the window, optional drop shadow
DrawCenterText proc uses ebx hdc:DWORD, hFont:DWORD, pText:DWORD, ypos:DWORD, colour:DWORD, shadow:DWORD
    LOCAL rc:RECT
    invoke SelectObject, hdc, hFont
    mov ebx, eax
    .if shadow
        invoke SetTextColor, hdc, C_SHADOW
        mov rc.left, 3
        mov rc.right, CLIENT_W + 3
        mov eax, ypos
        add eax, 3
        mov rc.top, eax
        add eax, 100
        mov rc.bottom, eax
        invoke DrawTextA, hdc, pText, -1, addr rc, DT_CENTER or DT_SINGLELINE or DT_NOCLIP
    .endif
    invoke SetTextColor, hdc, colour
    mov rc.left, 0
    mov rc.right, CLIENT_W
    mov eax, ypos
    mov rc.top, eax
    add eax, 100
    mov rc.bottom, eax
    invoke DrawTextA, hdc, pText, -1, addr rc, DT_CENTER or DT_SINGLELINE or DT_NOCLIP
    invoke SelectObject, hdc, ebx
    ret
DrawCenterText endp

; left aligned text with drop shadow
DrawLeftText proc uses ebx hFont:DWORD, pText:DWORD, xpos:DWORD, ypos:DWORD, colour:DWORD
    LOCAL rc:RECT
    invoke SelectObject, hBackDC, hFont
    mov ebx, eax
    invoke SetTextColor, hBackDC, C_SHADOW
    mov eax, xpos
    add eax, 2
    mov rc.left, eax
    mov rc.right, CLIENT_W
    mov eax, ypos
    add eax, 2
    mov rc.top, eax
    add eax, 60
    mov rc.bottom, eax
    invoke DrawTextA, hBackDC, pText, -1, addr rc, DT_LEFT or DT_SINGLELINE or DT_NOCLIP
    invoke SetTextColor, hBackDC, colour
    mov eax, xpos
    mov rc.left, eax
    mov eax, ypos
    mov rc.top, eax
    add eax, 60
    mov rc.bottom, eax
    invoke DrawTextA, hBackDC, pText, -1, addr rc, DT_LEFT or DT_SINGLELINE or DT_NOCLIP
    invoke SelectObject, hBackDC, ebx
    ret
DrawLeftText endp

; copy a full-screen picture to the back buffer (or a fallback if missing)
DrawImage proc uses ebx esi idx:DWORD
    mov esi, idx
    mov eax, hImg[esi*4]
    .if eax
        invoke SelectObject, hImgDC, eax
        mov ebx, eax
        .if imgW[esi*4] == CLIENT_W && imgH[esi*4] == CLIENT_H
            invoke BitBlt, hBackDC, 0, 0, CLIENT_W, CLIENT_H, hImgDC, 0, 0, SRCCOPY
        .else
            invoke StretchBlt, hBackDC, 0, 0, CLIENT_W, CLIENT_H, hImgDC, 0, 0,
                               imgW[esi*4], imgH[esi*4], SRCCOPY
        .endif
        invoke SelectObject, hImgDC, ebx
    .else
        invoke FillBox, hBackDC, 0, 0, CLIENT_W, CLIENT_H, C_SKY
        mov eax, imgFiles[esi*4]
        invoke wsprintfA, addr textBuf, addr szMissingFmt, eax
        invoke DrawCenterText, hBackDC, hFontMid, addr textBuf, 110, C_WHITE, TRUE
        mov eax, imgHints[esi*4]
        invoke DrawCenterText, hBackDC, hFontSmall, eax, 180, C_YELLOW, TRUE
    .endif
    ret
DrawImage endp

; =====================================================================
;  Random numbers (simple LCG)
; =====================================================================
Rand proc
    mov eax, gSeed
    imul eax, eax, 1103515245
    add eax, 12345
    mov gSeed, eax
    shr eax, 16
    and eax, 7FFFh
    ret
Rand endp

; returns loVal..hiVal inclusive
RandRange proc loVal:DWORD, hiVal:DWORD
    invoke Rand
    mov ecx, hiVal
    sub ecx, loVal
    inc ecx
    xor edx, edx
    div ecx
    mov eax, edx
    add eax, loVal
    ret
RandRange endp

; random y for the top of a pipe gap
NewGapY proc
    mov eax, GROUND_Y - 60
    sub eax, gGap
    invoke RandRange, 60, eax
    ret
NewGapY endp

; =====================================================================
;  Sound effects (PlaySound from memory, so there is no disk delay)
; =====================================================================
LoadSounds proc uses esi
    xor esi, esi
    .while esi < NUM_SFX
        invoke LoadSoundFile, esi
        inc esi
    .endw
    ret
LoadSounds endp

; reads sfxFiles[idx] into memory (current folder first, then the .exe folder)
LoadSoundFile proc uses ebx esi edi idx:DWORD
    mov esi, idx
    mov sfxData[esi*4], 0
    invoke CreateFileA, sfxFiles[esi*4], GENERIC_READ, FILE_SHARE_READ, NULL,
                        OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL
    .if eax == INVALID_HANDLE_VALUE
        invoke BuildExePath, sfxFiles[esi*4]
        invoke CreateFileA, addr pathBuf, GENERIC_READ, FILE_SHARE_READ, NULL,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL
        .if eax == INVALID_HANDLE_VALUE
            ret                         ; missing file: that sound stays silent
        .endif
    .endif
    mov ebx, eax                        ; file handle
    invoke GetFileSize, ebx, NULL
    mov edi, eax                        ; file size
    invoke GlobalAlloc, GMEM_FIXED, edi
    .if eax
        mov sfxData[esi*4], eax
        invoke ReadFile, ebx, eax, edi, addr bytesRead, NULL
    .endif
    invoke CloseHandle, ebx
    ret
LoadSoundFile endp

FreeSounds proc uses esi
    invoke PlaySoundA, NULL, NULL, 0    ; stop anything still playing
    xor esi, esi
    .while esi < NUM_SFX
        mov eax, sfxData[esi*4]
        .if eax
            invoke GlobalFree, eax
            mov sfxData[esi*4], 0
        .endif
        inc esi
    .endw
    ret
FreeSounds endp

PlaySfx proc idx:DWORD
    .if gMute
        ret
    .endif
    mov ecx, idx
    mov eax, sfxData[ecx*4]
    .if eax == 0
        ret
    .endif
    ; skip if a more important sound is still playing
    mov edx, gTick
    .if edx < gSfxUntil
        mov edx, sfxPrio[ecx*4]
        .if edx < gSfxPrio
            ret
        .endif
    .endif
    mov edx, sfxPrio[ecx*4]
    mov gSfxPrio, edx
    mov edx, sfxLen[ecx*4]
    add edx, gTick
    mov gSfxUntil, edx
    invoke PlaySoundA, eax, NULL, SND_MEMORY or SND_ASYNC or SND_NODEFAULT
    ret
PlaySfx endp

; =====================================================================
;  High score file
;  The best score is kept in highscore.txt in the folder of the .exe,
;  as plain digits (e.g. "10"), so it survives closing the game.
; =====================================================================

; gBest = number stored in highscore.txt (0 if the file is missing)
LoadHighScore proc uses ebx
    mov gBest, 0
    invoke BuildExePath, addr szScoreFile
    invoke CreateFileA, addr pathBuf, GENERIC_READ, FILE_SHARE_READ, NULL,
                        OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL
    .if eax == INVALID_HANDLE_VALUE
        ret                             ; first run: no file yet
    .endif
    mov ebx, eax
    mov bytesRead, 0
    invoke ReadFile, ebx, addr scoreBuf, 9, addr bytesRead, NULL   ; max 9 digits
    invoke CloseHandle, ebx

    ; turn the digits into a number: eax = eax * 10 + digit
    xor eax, eax
    xor ecx, ecx
    .while ecx < bytesRead
        movzx edx, byte ptr scoreBuf[ecx]
        .break .if edx < '0' || edx > '9'   ; stop at newline or junk
        imul eax, eax, 10
        sub edx, '0'
        add eax, edx
        inc ecx
    .endw
    mov gBest, eax
    ret
LoadHighScore endp

; writes gBest to highscore.txt (replaces the old file)
SaveHighScore proc uses ebx esi
    invoke wsprintfA, addr scoreBuf, addr szNumFmt, gBest
    mov esi, eax                        ; number of characters written
    invoke BuildExePath, addr szScoreFile
    invoke CreateFileA, addr pathBuf, GENERIC_WRITE, 0, NULL,
                        CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL
    .if eax == INVALID_HANDLE_VALUE
        ret                             ; can't save (read-only folder): keep playing
    .endif
    mov ebx, eax
    invoke WriteFile, ebx, addr scoreBuf, esi, addr bytesRead, NULL
    invoke CloseHandle, ebx
    ret
SaveHighScore endp

; =====================================================================
;  Game logic
; =====================================================================

; theme picked -> go to name entry
EnterName proc
    mov gNameLen, 0
    mov byte ptr gName, 0
    mov gErrTimer, 0
    mov gSkipChar, 1            ; the SPACE/ENTER WM_CHAR is still coming
    mov gState, ST_NAME
    ret
EnterName endp

StartGame proc uses esi
    mov eax, gLevel
    mov ecx, levelSpeed[eax*4]
    mov gSpeed, ecx
    mov ecx, levelGap[eax*4]
    mov gGap, ecx

    mov gBirdY, 280*FP
    mov gBirdVel, 0
    mov gScore, 0
    mov gLives, START_LIVES
    mov gInvuln, 0

    xor esi, esi
    .while esi < NUM_PIPES
        mov eax, esi
        imul eax, eax, PIPE_SPACING
        add eax, 700
        shl eax, 4                      ; to fixed point
        mov pipeX[esi*4], eax
        invoke NewGapY
        mov pipeGap[esi*4], eax
        mov pipePassed[esi*4], 0
        inc esi
    .endw
    mov gState, ST_READY
    ret
StartGame endp

Flap proc
    invoke PlaySfx, SFX_FLAP
    mov gBirdVel, FLAP_VEL
    .if gState == ST_READY
        mov gState, ST_PLAY
    .endif
    ret
Flap endp

; called when the bird crashes
LoseLife proc
    dec gLives
    .if gLives == 0
        mov gState, ST_OVER
        mov eax, gTick
        mov gOverTick, eax
        mov gNewBest, 0
        mov eax, gScore
        .if eax > gBest
            mov gBest, eax
            mov gNewBest, 1
            invoke SaveHighScore        ; write it to highscore.txt right away
        .endif
        invoke PlaySfx, SFX_DIE
    .else
        invoke PlaySfx, SFX_HIT
        ; respawn in the middle and blink for a while (can't be hit)
        mov gInvuln, INVULN_FRAMES
        mov gBirdY, 260*FP
        mov gBirdVel, FLAP_VEL
    .endif
    ret
LoseLife endp

ScrollGround proc spd:DWORD
    mov eax, gGroundOff
    add eax, spd
    .while eax >= TUFT_GAP*FP
        sub eax, TUFT_GAP*FP
    .endw
    mov gGroundOff, eax
    ret
ScrollGround endp

UpdateGame proc uses esi
    inc gTick
    .if gErrTimer > 0
        dec gErrTimer
    .endif

    mov eax, gState
    .if eax == ST_READY
        ; bird bobs up and down while waiting for the first flap
        mov eax, gTick
        and eax, 63
        .if eax > 31
            mov ecx, 63
            sub ecx, eax
            mov eax, ecx
        .endif
        shr eax, 1
        add eax, 272
        shl eax, 4
        mov gBirdY, eax
        invoke ScrollGround, 2*FP

    .elseif eax == ST_PLAY
        ; ---- gravity ----
        mov eax, gBirdVel
        add eax, GRAVITY
        .if sdword ptr eax > MAX_FALL
            mov eax, MAX_FALL
        .endif
        mov gBirdVel, eax
        add gBirdY, eax

        ; ---- ceiling ----
        mov eax, gBirdY
        .if sdword ptr eax < CEIL_FP
            mov gBirdY, BIRD_HH*FP
            mov gBirdVel, 0
        .endif

        ; ---- move pipes, recycle, score ----
        xor esi, esi
        .while esi < NUM_PIPES
            mov eax, gSpeed
            sub pipeX[esi*4], eax
            mov eax, pipeX[esi*4]
            .if sdword ptr eax < RECYCLE_X_FP
                add eax, NUM_PIPES * PIPE_SPACING * FP
                mov pipeX[esi*4], eax
                invoke NewGapY
                mov pipeGap[esi*4], eax
                mov pipePassed[esi*4], 0
            .endif
            mov eax, pipeX[esi*4]
            sar eax, 4
            add eax, PIPE_W
            .if pipePassed[esi*4] == 0 && sdword ptr eax < BIRD_LEFT
                mov pipePassed[esi*4], 1
                inc gScore
            .endif
            inc esi
        .endw

        invoke ScrollGround, gSpeed

        ; ---- collisions ----
        .if gInvuln > 0
            dec gInvuln
            ; while blinking the bird can't die, it just rests on the ground
            mov eax, gBirdY
            .if sdword ptr eax > GROUND_REST_FP
                mov gBirdY, GROUND_REST_FP
                mov gBirdVel, 0
            .endif
        .else
            invoke CheckHit
            .if eax
                invoke LoseLife
            .endif
        .endif
    .endif
    ret
UpdateGame endp

; eax = 1 if the bird hit the ground or a pipe
CheckHit proc uses ebx esi
    mov ebx, gBirdY
    sar ebx, 4                          ; bird centre y in pixels

    lea eax, [ebx + BIRD_HH]
    .if sdword ptr eax >= GROUND_Y
        mov eax, 1
        ret
    .endif

    xor esi, esi
    .while esi < NUM_PIPES
        mov eax, pipeX[esi*4]
        sar eax, 4
        mov ecx, eax
        sub ecx, CAP_OUT                ; pipe left edge (with cap)
        mov edx, eax
        add edx, PIPE_W + CAP_OUT       ; pipe right edge (with cap)
        .if sdword ptr ecx < BIRD_RIGHT && sdword ptr edx > BIRD_LEFT
            mov ecx, pipeGap[esi*4]     ; top of gap
            lea eax, [ebx - BIRD_HH]
            .if sdword ptr eax < ecx
                mov eax, 1
                ret
            .endif
            add ecx, gGap               ; bottom of gap
            lea eax, [ebx + BIRD_HH]
            .if sdword ptr eax > ecx
                mov eax, 1
                ret
            .endif
        .endif
        inc esi
    .endw
    xor eax, eax
    ret
CheckHit endp

; =====================================================================
;  Input
; =====================================================================
OnKey proc key:DWORD
    LOCAL oldState:DWORD, oldSelL:DWORD, oldSelT:DWORD

    ; M = sound on/off (not on the name screen, where M is a letter)
    .if key == 'M' && gState != ST_NAME
        xor gMute, 1
        .if gMute
            invoke PlaySoundA, NULL, NULL, 0
        .endif
        ret
    .endif

    mov eax, gState
    mov oldState, eax
    mov eax, gSelLevel
    mov oldSelL, eax
    mov eax, gSelTheme
    mov oldSelT, eax

    mov eax, gState
    mov ecx, key

    .if eax == ST_WELCOME
        .if ecx == VK_SPACE || ecx == VK_RETURN
            mov gState, ST_INSTR
        .elseif ecx == VK_ESCAPE
            invoke DestroyWindow, hWnd
        .endif

    .elseif eax == ST_INSTR
        .if ecx == VK_SPACE || ecx == VK_RETURN
            mov gState, ST_LEVEL
        .elseif ecx == VK_ESCAPE
            mov gState, ST_WELCOME
        .endif

    .elseif eax == ST_LEVEL
        ; 1/2/3 (or LEFT/RIGHT) only highlight a card, SPACE continues
        .if ecx == '1' || ecx == VK_NUMPAD1
            mov gSelLevel, 0
        .elseif ecx == '2' || ecx == VK_NUMPAD2
            mov gSelLevel, 1
        .elseif ecx == '3' || ecx == VK_NUMPAD3
            mov gSelLevel, 2
        .elseif ecx == VK_LEFT
            .if gSelLevel > 0
                dec gSelLevel
            .endif
        .elseif ecx == VK_RIGHT
            .if gSelLevel < 2
                inc gSelLevel
            .endif
        .elseif ecx == VK_SPACE || ecx == VK_RETURN
            mov eax, gSelLevel
            mov gLevel, eax
            mov eax, gTheme
            mov gSelTheme, eax
            mov gState, ST_THEME
        .elseif ecx == VK_ESCAPE
            mov gState, ST_INSTR
        .endif

    .elseif eax == ST_THEME
        ; 1/2 (or LEFT/RIGHT) highlight a card, SPACE continues
        .if ecx == '1' || ecx == VK_NUMPAD1 || ecx == VK_LEFT
            mov gSelTheme, THEME_LIGHT
        .elseif ecx == '2' || ecx == VK_NUMPAD2 || ecx == VK_RIGHT
            mov gSelTheme, THEME_DARK
        .elseif ecx == VK_SPACE || ecx == VK_RETURN
            mov eax, gSelTheme
            mov gTheme, eax
            invoke ApplyTheme
            invoke EnterName
        .elseif ecx == VK_ESCAPE
            mov gState, ST_LEVEL
        .endif

    .elseif eax == ST_NAME
        ; letters, BACKSPACE, SPACE and ENTER are handled in OnChar
        .if ecx == VK_ESCAPE
            mov gState, ST_THEME
        .endif

    .elseif eax == ST_READY || eax == ST_PLAY
        .if ecx == VK_SPACE || ecx == VK_UP
            invoke Flap
        .elseif ecx == 'P' && eax == ST_PLAY
            mov gState, ST_PAUSE
        .elseif ecx == VK_ESCAPE
            mov gState, ST_WELCOME
        .endif

    .elseif eax == ST_PAUSE
        .if ecx == 'P' || ecx == VK_SPACE
            mov gState, ST_PLAY
        .elseif ecx == VK_ESCAPE
            mov gState, ST_WELCOME
        .endif

    .elseif eax == ST_OVER
        .if ecx == VK_ESCAPE
            mov gState, ST_WELCOME
        .elseif ecx == VK_SPACE || ecx == VK_RETURN
            mov edx, gTick
            sub edx, gOverTick
            .if edx > RESTART_DELAY
                invoke StartGame        ; same player name and level
            .endif
        .endif
    .endif

    ; menu blip when the screen or the highlighted card changed
    ; (not when the game starts moving: that one already plays the flap)
    mov eax, gState
    mov ecx, gSelLevel
    mov edx, gSelTheme
    .if eax != ST_PLAY
        .if eax != oldState || ecx != oldSelL || edx != oldSelT
            invoke PlaySfx, SFX_SELECT
        .endif
    .endif
    ret
OnKey endp

; typed characters, only used on the name screen
OnChar proc ch_:DWORD
    .if gSkipChar
        mov gSkipChar, 0
        ret
    .endif
    .if gState != ST_NAME
        ret
    .endif

    mov eax, ch_
    .if eax == 8                                ; BACKSPACE
        .if gNameLen > 0
            dec gNameLen
            mov ecx, gNameLen
            mov gName[ecx], 0
            invoke PlaySfx, SFX_SELECT
        .endif
    .elseif eax == ' ' || eax == 13             ; SPACE or ENTER = continue
        .if gNameLen == 0
            invoke ShowError, addr szErrEmpty
        .else
            invoke StartGame
            invoke PlaySfx, SFX_SELECT
        .endif
    .elseif eax == 27                           ; ESC (handled in OnKey)
        ; nothing
    .else
        ; letter test: OR 20h turns A-Z into a-z, so one range check covers both
        mov edx, eax
        or edx, 20h
        .if edx >= 'a' && edx <= 'z'
            jmp isLetter
        .endif
        invoke ShowError, addr szErrLetters      ; digit, space, symbol...
        ret
isLetter:
        .if gNameLen < MAX_NAME
            mov ecx, gNameLen
            mov gName[ecx], al
            mov gName[ecx+1], 0
            inc gNameLen
            invoke PlaySfx, SFX_SELECT
        .else
            invoke ShowError, addr szErrTooLong
        .endif
    .endif
    ret
OnChar endp

ShowError proc pMsg:DWORD
    mov eax, pMsg
    mov gErrMsg, eax
    mov gErrTimer, ERROR_FRAMES
    invoke PlaySfx, SFX_ERROR
    ret
ShowError endp

; left mouse button: flap in game, restart on game over
OnClick proc
    mov eax, gState
    .if eax == ST_READY || eax == ST_PLAY
        invoke Flap
    .elseif eax == ST_PAUSE
        mov gState, ST_PLAY
    .elseif eax == ST_OVER
        mov edx, gTick
        sub edx, gOverTick
        .if edx > RESTART_DELAY
            invoke StartGame
            invoke PlaySfx, SFX_SELECT
        .endif
    .endif
    ret
OnClick endp

; =====================================================================
;  Rendering
; =====================================================================
RenderFrame proc
    mov eax, gState
    .if eax == ST_WELCOME
        invoke ThemeImg, IMG_WELCOME
        invoke DrawImage, eax
    .elseif eax == ST_INSTR
        invoke ThemeImg, IMG_INSTR
        invoke DrawImage, eax
    .elseif eax == ST_LEVEL
        invoke ThemeImg, IMG_LEVELS
        invoke DrawImage, eax
        ; level cards: 200 wide at x = 70, 300, 530
        mov eax, gSelLevel
        imul eax, eax, 230
        add eax, 70
        lea ecx, [eax + 200]
        invoke DrawSelectRing, eax, ecx
    .elseif eax == ST_THEME
        invoke DrawImage, IMG_THEME
        ; theme cards: 260 wide at x = 110, 430
        mov eax, gSelTheme
        imul eax, eax, 320
        add eax, 110
        lea ecx, [eax + 260]
        invoke DrawSelectRing, eax, ecx
    .elseif eax == ST_NAME
        invoke DrawNameScreen
    .else
        invoke DrawGame
        mov eax, gState
        .if eax == ST_READY
            invoke DrawCenterText, hBackDC, hFontMid, addr szGetReady, 170, C_YELLOW, TRUE
            invoke DrawCenterText, hBackDC, hFontSmall, addr szTapHint, 225, C_WHITE, TRUE
        .elseif eax == ST_PLAY
            .if gInvuln > OUCH_FRAMES
                invoke DrawCenterText, hBackDC, hFontMid, addr szOuch, 190, C_RED, TRUE
            .endif
        .elseif eax == ST_PAUSE
            invoke DrawCenterText, hBackDC, hFontBig, addr szPaused, 200, C_YELLOW, TRUE
            invoke DrawCenterText, hBackDC, hFontSmall, addr szPauseHint, 275, C_WHITE, TRUE
        .elseif eax == ST_OVER
            invoke DrawGameOver
        .endif
    .endif
    ret
RenderFrame endp

; thick highlight ring around a card from x1 to x2 (cards are y = 130..440)
DrawSelectRing proc uses ebx esi edi x1:DWORD, x2:DWORD
    mov esi, x1
    sub esi, 10
    mov edi, x2
    add edi, 10

    invoke GetStockObject, NULL_BRUSH   ; hollow: outline only
    mov ebx, eax
    invoke SelectObject, hBackDC, ebx
    mov hOldBrush, eax

    ; dark outer ring
    invoke CreatePen, PS_SOLID, 12, C_OUTLINE
    mov hShapePen, eax
    invoke SelectObject, hBackDC, hShapePen
    mov hOldPen, eax
    invoke RoundRect, hBackDC, esi, 120, edi, 450, 40, 40
    invoke SelectObject, hBackDC, hOldPen
    invoke DeleteObject, hShapePen

    ; yellow inner ring
    invoke CreatePen, PS_SOLID, 6, C_SELECT
    mov hShapePen, eax
    invoke SelectObject, hBackDC, hShapePen
    mov hOldPen, eax
    invoke RoundRect, hBackDC, esi, 120, edi, 450, 40, 40
    invoke SelectObject, hBackDC, hOldPen
    invoke DeleteObject, hShapePen

    invoke SelectObject, hBackDC, hOldBrush
    ret
DrawSelectRing endp

DrawNameScreen proc
    invoke ThemeImg, IMG_NAME
    invoke DrawImage, eax

    ; chosen level, just above the box
    mov eax, gLevel
    mov eax, levelNames[eax*4]
    invoke wsprintfA, addr textBuf, addr szLevelFmt, eax
    invoke DrawCenterText, hBackDC, hFontSmall, addr textBuf, 222, C_WHITE, TRUE

    ; input box
    invoke BeginShape, hBackDC, C_WHITE, C_OUTLINE
    invoke RoundRect, hBackDC, BOX_L, BOX_T, BOX_R, BOX_B, 24, 24
    invoke EndShape, hBackDC

    ; typed name with a blinking cursor
    mov eax, gTick
    shr eax, 4
    and eax, 1
    .if eax
        invoke wsprintfA, addr textBuf, addr szNameCursor, addr gName
    .else
        invoke wsprintfA, addr textBuf, addr szNameNoCursor, addr gName
    .endif
    invoke DrawCenterText, hBackDC, hFontMid, addr textBuf, BOX_T + 18, C_TEXT_DARK, FALSE

    ; error message under the box
    .if gErrTimer > 0
        invoke DrawCenterText, hBackDC, hFontSmall, gErrMsg, BOX_B + 8, C_ERROR, FALSE
    .endif
    ret
DrawNameScreen endp

DrawGame proc uses esi
    ; static background
    invoke BitBlt, hBackDC, 0, 0, CLIENT_W, CLIENT_H, hBgDC, 0, 0, SRCCOPY

    ; pipes
    xor esi, esi
    .while esi < NUM_PIPES
        mov eax, pipeX[esi*4]
        sar eax, 4
        invoke DrawPipe, eax, pipeGap[esi*4]
        inc esi
    .endw

    invoke DrawGround

    ; bird (blinks while invincible after a crash)
    mov eax, gInvuln
    shr eax, 2
    and eax, 1
    .if eax == 0
        mov eax, gBirdY
        sar eax, 4
        invoke DrawBird, BIRD_X, eax
    .endif

    ; score in the middle
    invoke wsprintfA, addr textBuf, addr szNumFmt, gScore
    invoke DrawCenterText, hBackDC, hFontBig, addr textBuf, 20, C_WHITE, TRUE

    ; player name and level, top left
    mov eax, gLevel
    mov eax, levelNames[eax*4]
    invoke wsprintfA, addr textBuf, addr szHudFmt, addr gName, eax
    invoke DrawLeftText, hFontSmall, addr textBuf, 15, 15, C_WHITE

    ; hearts, top right
    invoke DrawHearts
    .if gMute
        invoke DrawLeftText, hFontSmall, addr szMuted, 640, 64, C_WHITE
    .endif
    ret
DrawGame endp

; one heart per life left, right to left from the top right corner
DrawHearts proc uses esi
    xor esi, esi
    .while esi < gLives
        mov eax, esi
        imul eax, eax, 42
        mov ecx, 760
        sub ecx, eax
        mov gOx, ecx
        mov gOy, 36
        invoke BeginShape, hBackDC, C_HEART, C_OUTLINE
        invoke OffPoly, addr heartPts, HEART_PTS
        invoke EndShape, hBackDC
        invoke BeginShape, hBackDC, C_WHITE, C_WHITE
        invoke OffEllipse, -10, -7, -5, -2
        invoke EndShape, hBackDC
        inc esi
    .endw
    ret
DrawHearts endp

DrawPipe proc uses ebx esi edi px:DWORD, gy:DWORD
    mov esi, px
    add esi, PIPE_W                     ; esi = right edge of pipe body
    mov ebx, gy
    sub ebx, CAP_H                      ; ebx = bottom of top pipe body
    mov edi, gy
    add edi, gGap
    add edi, CAP_H                      ; edi = top of bottom pipe body

    invoke BeginShape, hBackDC, gPipeCol, gPipeLine
    invoke Rectangle, hBackDC, px, -4, esi, ebx                 ; top body
    invoke Rectangle, hBackDC, px, edi, esi, GROUND_Y + 2       ; bottom body
    mov ecx, px
    sub ecx, CAP_OUT
    lea edx, [esi + CAP_OUT]
    invoke Rectangle, hBackDC, ecx, ebx, edx, gy                ; top cap
    mov eax, gy
    add eax, gGap
    mov ecx, px
    sub ecx, CAP_OUT
    lea edx, [esi + CAP_OUT]
    invoke Rectangle, hBackDC, ecx, eax, edx, edi               ; bottom cap
    invoke EndShape, hBackDC

    ; light shine strips
    invoke BeginShape, hBackDC, gPipeLight, gPipeLight
    mov ecx, px
    add ecx, 9
    mov edx, px
    add edx, 17
    invoke Rectangle, hBackDC, ecx, 0, edx, ebx
    mov ecx, px
    add ecx, 9
    mov edx, px
    add edx, 17
    invoke Rectangle, hBackDC, ecx, edi, edx, GROUND_Y
    invoke EndShape, hBackDC
    ret
DrawPipe endp

DrawGround proc uses esi edi
    ; same ground as the pictures, in the current theme's colours
    invoke FillBox, hBackDC, 0, GROUND_Y, CLIENT_W, CLIENT_H, gGroundCol
    invoke FillBox, hBackDC, 0, GROUND_Y, CLIENT_W, GROUND_Y + 6, gGrassCol

    ; scrolling grass tufts
    invoke BeginShape, hBackDC, gGrassCol, gGrassCol
    mov eax, gGroundOff
    sar eax, 4
    xor esi, esi
    sub esi, eax
    sub esi, TUFT_GAP
    mov edi, offset ptBuf
tuftLoop:
    mov [edi], esi
    mov dword ptr [edi+4], GROUND_Y + 3
    lea eax, [esi + 5]
    mov [edi+8], eax
    mov dword ptr [edi+12], GROUND_Y - 5
    lea eax, [esi + 9]
    mov [edi+16], eax
    mov dword ptr [edi+20], GROUND_Y + 3
    invoke Polygon, hBackDC, edi, 3
    add esi, TUFT_GAP
    cmp esi, CLIENT_W + TUFT_GAP
    jl tuftLoop
    invoke EndShape, hBackDC
    ret
DrawGround endp

; ---- the bird (original design: round purple bird with a crest) ----
DrawBird proc uses ebx px:DWORD, py:DWORD
    mov eax, px
    mov gOx, eax
    mov eax, py
    mov gOy, eax

    ; tail
    invoke BeginShape, hBackDC, C_TAIL, C_OUTLINE
    invoke OffPoly, addr tailPts, 5
    invoke EndShape, hBackDC

    ; crest
    invoke BeginShape, hBackDC, C_CREST, C_OUTLINE
    invoke OffPoly, addr crest1Pts, 3
    invoke OffPoly, addr crest2Pts, 3
    invoke OffPoly, addr crest3Pts, 3
    invoke EndShape, hBackDC

    ; body
    invoke BeginShape, hBackDC, C_BODY, C_OUTLINE
    invoke OffEllipse, -18, -16, 18, 16
    invoke EndShape, hBackDC

    ; belly
    invoke BeginShape, hBackDC, C_BELLY, C_BELLY
    invoke OffEllipse, -8, 0, 14, 14
    invoke EndShape, hBackDC

    ; wing: up while rising, down while falling (flaps by itself on Get Ready)
    .if gState == ST_READY
        mov ebx, gTick
        shr ebx, 3
        and ebx, 1
    .else
        xor ebx, ebx
        mov eax, gBirdVel
        .if sdword ptr eax < 0
            mov ebx, 1
        .endif
    .endif
    invoke BeginShape, hBackDC, C_WING, C_OUTLINE
    .if ebx
        invoke OffEllipse, -17, -9, 0, 3
    .else
        invoke OffEllipse, -17, -1, 0, 11
    .endif
    invoke EndShape, hBackDC

    ; eye
    invoke BeginShape, hBackDC, C_WHITE, C_OUTLINE
    invoke OffEllipse, 2, -13, 15, 1
    invoke EndShape, hBackDC
    invoke BeginShape, hBackDC, C_PUPIL, C_PUPIL
    invoke OffEllipse, 8, -9, 13, -3
    invoke EndShape, hBackDC

    ; cheek
    invoke BeginShape, hBackDC, C_CHEEK, C_CHEEK
    invoke OffEllipse, -1, 2, 6, 7
    invoke EndShape, hBackDC

    ; beak
    invoke BeginShape, hBackDC, C_BEAK, C_OUTLINE
    invoke OffPoly, addr beakPts, 3
    invoke EndShape, hBackDC
    ret
DrawBird endp

; ellipse given as offsets from (gOx, gOy)
OffEllipse proc uses ebx dx1:DWORD, dy1:DWORD, dx2:DWORD, dy2:DWORD
    mov eax, dx1
    add eax, gOx
    mov ecx, dy1
    add ecx, gOy
    mov edx, dx2
    add edx, gOx
    mov ebx, dy2
    add ebx, gOy
    invoke Ellipse, hBackDC, eax, ecx, edx, ebx
    ret
OffEllipse endp

; polygon given as (dx, dy) offset pairs from (gOx, gOy)
OffPoly proc uses esi edi pts:DWORD, cnt:DWORD
    mov esi, pts
    mov edi, offset ptBuf
    mov ecx, cnt
copyLoop:
    mov eax, [esi]
    add eax, gOx
    mov [edi], eax
    mov eax, [esi+4]
    add eax, gOy
    mov [edi+4], eax
    add esi, 8
    add edi, 8
    dec ecx
    jnz copyLoop
    invoke Polygon, hBackDC, addr ptBuf, cnt
    ret
OffPoly endp

DrawGameOver proc
    invoke BeginShape, hBackDC, C_CREAM, C_OUTLINE
    invoke RoundRect, hBackDC, 190, 120, 610, 450, 30, 30
    invoke EndShape, hBackDC

    invoke DrawCenterText, hBackDC, hFontBig, addr szGameOver, 135, C_RED, TRUE

    invoke wsprintfA, addr textBuf, addr szPlayerFmt, addr gName
    invoke DrawCenterText, hBackDC, hFontSmall, addr textBuf, 210, C_TEXT_BROWN, FALSE

    invoke wsprintfA, addr textBuf, addr szScoreFmt, gScore
    invoke DrawCenterText, hBackDC, hFontMid, addr textBuf, 245, C_TEXT_DARK, FALSE

    invoke wsprintfA, addr textBuf, addr szBestFmt, gBest
    invoke DrawCenterText, hBackDC, hFontMid, addr textBuf, 290, C_TEXT_DARK, FALSE

    .if gNewBest                        ; only when the old record was beaten
        invoke DrawCenterText, hBackDC, hFontSmall, addr szNewBest, 337, C_RED, FALSE
    .endif

    invoke DrawCenterText, hBackDC, hFontSmall, addr szAgain, 372, C_TEXT_BROWN, FALSE
    invoke DrawCenterText, hBackDC, hFontSmall, addr szMenuHint, 405, C_TEXT_BROWN, FALSE
    ret
DrawGameOver endp

end main