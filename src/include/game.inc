; =============================================================================
; game.inc - game layout and tuning constants
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
; Constants only. Tweak freely while play-testing; these are starting values.
; All positions are in pixels, origin (0,0) at the top-left of the screen.
; =============================================================================
%ifndef GAME_INC
%define GAME_INC

%include "include/video.inc"

; --- Text (BIOS 8x8 font; mode 13h has 40 x 25 text cells) ------------------
TEXT_COLS           equ 40

; --- HUD (score and lives, drawn with BIOS text in row 0) --------------------
HUD_HEIGHT          equ 10              ; playfield starts below this line
HUD_COLOR           equ COLOR_WHITE
HUD_LIVES_COL       equ 30              ; text column of "LIVES n"

; --- Paddle ------------------------------------------------------------------
PADDLE_W            equ 40
PADDLE_H            equ 4
PADDLE_Y            equ 185             ; top edge, fixed
PADDLE_SPEED        equ 6               ; pixels per key press / frame
PADDLE_COLOR        equ COLOR_WHITE

; --- Ball --------------------------------------------------------------------
BALL_SIZE           equ 4               ; square ball, BALL_SIZE x BALL_SIZE
BALL_START_DX       equ 2               ; signed pixels per frame
BALL_START_DY       equ -2
BALL_COLOR          equ COLOR_YELLOW
; Paddle steering: dx after a paddle hit, by where the ball lands on it.
; Outer quarters send it off at BALL_DX_FAST, inner quarters at BALL_DX_SLOW.
BALL_DX_SLOW        equ 1
BALL_DX_FAST        equ 2

; --- Bricks ------------------------------------------------------------------
BRICK_ROWS          equ 5
BRICK_COLS          equ 10
BRICK_COUNT         equ BRICK_ROWS * BRICK_COLS
BRICK_W             equ 30
BRICK_H             equ 8
BRICK_GAP           equ 2
BRICK_TOP           equ 20              ; y of the first row
BRICK_LEFT          equ (SCREEN_W - (BRICK_COLS * (BRICK_W + BRICK_GAP) - BRICK_GAP)) / 2

; --- Rules -------------------------------------------------------------------
START_LIVES         equ 3
POINTS_PER_BRICK    equ 10
BG_COLOR            equ COLOR_BLACK
LIFE_PAUSE_TICKS    equ 18              ; ~1 s pause after losing a life
END_PAUSE_TICKS     equ 9               ; ~0.5 s before the end screen takes keys

; --- Game states (value of [game_state]) -------------------------------------
GS_TITLE            equ 0
GS_PLAYING          equ 1
GS_WON              equ 2
GS_LOST             equ 3
GS_QUIT             equ 4

; --- Debug build only (make DEBUG=1 assembles with -dDEBUG) ------------------
; Cheat keys handled by dbg_key in game/game.asm. Scan codes, like keys.inc.
%ifdef DEBUG
DBG_KEY_WIN         equ 0x11            ; W: break every brick
DBG_KEY_LOSE        equ 0x26            ; L: lose the last life
DBG_KEY_LIFE        equ 0x25            ; K: lose one life
DBG_KEY_AUTO        equ 0x14            ; T: autopilot on/off
DBG_KEY_WIDE        equ 0x21            ; F: full-width paddle on/off
DBG_WIDE_COLOR      equ COLOR_LIGHT_RED ; the full-width bar behind the paddle
DBG_KEY_SLOWER      equ 0x0C            ; -: game speed down
DBG_KEY_FASTER      equ 0x0D            ; = (the + key): game speed up
; Speed levels index dbg_tick_count / dbg_step_count in game.asm:
; 0 = x1/4, 1 = x1/2, 2 = x1, 3 = x2, 4 = x4, 5 = x8.
DBG_SPEED_NORMAL    equ 2
DBG_SPEED_MAX       equ 5
DBG_SPEED_LABEL     equ 5               ; bytes per label, "x1/4" + 0
DBG_SPEED_COL       equ 15              ; HUD text column of "SPEED x.."
%endif

%endif
