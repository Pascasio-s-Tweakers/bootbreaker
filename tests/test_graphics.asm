; =============================================================================
; test_graphics.asm - standalone check for lib/graphics.asm
; -----------------------------------------------------------------------------
; Owner: Eusef   Reviewer: Marc         Run: make test T=graphics
;
; Expect, all on one screen:
;   - solid blue background with a white dot in each of the four corners
;   - a strip of 16 bars (colours 0..15, left to right) across the top half
;   - a yellow 10x10 square near the bottom and "edges ok" under it
;   - a white 10x10 square sliding left and right without tearing
; Uses lib/print.asm for the edge-check result, so print must work first.
; =============================================================================

%include "include/config.inc"
%include "include/stage2_env.inc"
%include "include/video.inc"

[bits 16]
[org STAGE2_ADDR]

BAR_Y       equ 40
BAR_H       equ 60
BAR_W       equ SCREEN_W / 16
EDGE_X      equ 150
EDGE_Y      equ 150
ANIM_Y      equ 110
SQUARE      equ 10

test_entry:
    STAGE2_ENV_SETUP

    ; 1. Mode 13h, then a solid blue screen.
    call gfx_init
    mov al, COLOR_BLUE
    call gfx_clear

    ; 2. One white pixel in each corner.
    mov al, COLOR_WHITE
    xor cx, cx
    xor dx, dx
    call gfx_put_pixel
    mov cx, SCREEN_W - 1
    call gfx_put_pixel
    mov dx, SCREEN_H - 1
    call gfx_put_pixel
    xor cx, cx
    call gfx_put_pixel

    ; 3. Palette strip: bar i is BAR_W wide at x = i * BAR_W, colour i.
    xor ax, ax
    xor cx, cx
    mov dx, BAR_Y
    mov si, BAR_W
    mov di, BAR_H
.bar:
    call gfx_fill_rect
    add cx, BAR_W
    inc al
    cmp al, 16
    jb .bar

    ; 4. Off-by-one check: a 10x10 square at (EDGE_X, EDGE_Y) must cover
    ;    x = EDGE_X..EDGE_X+9 and y = EDGE_Y..EDGE_Y+9 and nothing else.
    mov al, COLOR_YELLOW
    mov cx, EDGE_X
    mov dx, EDGE_Y
    mov si, SQUARE
    mov di, SQUARE
    call gfx_fill_rect

    mov ax, VGA_SEGMENT
    mov es, ax
    xor bp, bp                              ; BP = number of failed probes
%macro EXPECT 3                             ; x, y, colour
    cmp byte [es:(%2) * SCREEN_W + (%1)], %3
    je %%ok
    inc bp
%%ok:
%endmacro
    EXPECT EDGE_X,              EDGE_Y,              COLOR_YELLOW
    EXPECT EDGE_X + SQUARE - 1, EDGE_Y + SQUARE - 1, COLOR_YELLOW
    EXPECT EDGE_X - 1,          EDGE_Y,              COLOR_BLUE
    EXPECT EDGE_X + SQUARE,     EDGE_Y,              COLOR_BLUE
    EXPECT EDGE_X,              EDGE_Y - 1,          COLOR_BLUE
    EXPECT EDGE_X,              EDGE_Y + SQUARE,     COLOR_BLUE
    EXPECT 0,                   0,                   COLOR_WHITE
    EXPECT SCREEN_W - 1,        SCREEN_H - 1,        COLOR_WHITE
    xor ax, ax
    mov es, ax

    mov dh, 21                              ; text row (40x25 grid)
    mov dl, 17
    call print_set_cursor
    mov bl, COLOR_WHITE
    mov si, msg_ok
    test bp, bp
    jz .report
    mov si, msg_fail
.report:
    call print_str

    ; 5. Animate a white square across row ANIM_Y: erase, move, redraw
    ;    once per vertical retrace. BX = step (+1 or -1).
    xor cx, cx
    mov dx, ANIM_Y
    mov si, SQUARE
    mov di, SQUARE
    mov bx, 1
.frame:
    call gfx_wait_vsync
    mov al, COLOR_BLUE
    call gfx_fill_rect
    add cx, bx
    jz .turn
    cmp cx, SCREEN_W - SQUARE
    jne .draw
.turn:
    neg bx
.draw:
    mov al, COLOR_WHITE
    call gfx_fill_rect
    jmp .frame

%include "lib/graphics.asm"
%include "lib/print.asm"

msg_ok      db "edges ok", 0
msg_fail    db "edges FAIL", 0

%include "include/stage2_pad.inc"
