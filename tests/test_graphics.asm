; =============================================================================
; test_graphics.asm - standalone check for lib/graphics.asm
; -----------------------------------------------------------------------------
; Owner: Eusef   Reviewer: Marc         Run: make test T=graphics
;
; Expect, all on one screen:
;   - solid blue background with a white dot in each of the four corners
;   - a strip of 16 bars (colours 0..15, left to right) across the top half;
;     the second bar is colour 1 (blue), so it blends into the background
;   - a yellow 10x10 square near the bottom and "edges ok" under it
;   - a white 10x10 square sliding left and right without tearing
; Uses lib/print.asm for the edge-check result, so print must work first.
; gfx_text_mode is not exercised here (the test never leaves mode 13h).
; =============================================================================

%include "include/config.inc"
%include "include/stage2_env.inc"
%include "include/video.inc"

[bits 16]
[org STAGE2_ADDR]

; --- Layout (pixels) ---------------------------------------------------------
BAR_Y       equ 40                      ; top of the palette strip
BAR_H       equ 60                      ; strip height
BAR_W       equ SCREEN_W / 16           ; 20 px per bar, 16 bars fill the width
EDGE_X      equ 150                     ; top-left of the off-by-one square
EDGE_Y      equ 150
ANIM_Y      equ 110                     ; row the moving square travels along
SQUARE      equ 10                      ; side of both squares

test_entry:
    STAGE2_ENV_SETUP

    ; 1. Mode 13h, then a solid blue screen.
    call gfx_init
    mov al, COLOR_BLUE
    call gfx_clear

    ; 2. One white pixel in each corner, visiting them clockwise:
    ;    (0,0) -> (319,0) -> (319,199) -> (0,199). Only one of CX/DX
    ;    changes between calls, which works because gfx_put_pixel
    ;    preserves its inputs.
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
    ;    AL doubles as the colour and the loop counter (0..15).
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
    ;    Read pixels back from video memory: the square's own corners must
    ;    be yellow, and the pixel just outside each edge must still be blue.
    ;    The two screen corners re-check gfx_put_pixel at the extremes.
    mov al, COLOR_YELLOW
    mov cx, EDGE_X
    mov dx, EDGE_Y
    mov si, SQUARE
    mov di, SQUARE
    call gfx_fill_rect

    mov ax, VGA_SEGMENT
    mov es, ax                          ; ES = framebuffer for the probes
    xor bp, bp                          ; BP = number of failed probes
; EXPECT x, y, colour: count a failure if pixel (x, y) is not that colour.
; The offset is worked out by NASM, so this only takes constants.
%macro EXPECT 3
    cmp byte [es:(%2) * SCREEN_W + (%1)], %3
    je %%ok
    inc bp
%%ok:
%endmacro
    EXPECT EDGE_X,              EDGE_Y,              COLOR_YELLOW ; top-left in
    EXPECT EDGE_X + SQUARE - 1, EDGE_Y + SQUARE - 1, COLOR_YELLOW ; bottom-right in
    EXPECT EDGE_X - 1,          EDGE_Y,              COLOR_BLUE   ; left of square
    EXPECT EDGE_X + SQUARE,     EDGE_Y,              COLOR_BLUE   ; right of square
    EXPECT EDGE_X,              EDGE_Y - 1,          COLOR_BLUE   ; above square
    EXPECT EDGE_X,              EDGE_Y + SQUARE,     COLOR_BLUE   ; below square
    EXPECT 0,                   0,                   COLOR_WHITE  ; screen top-left
    EXPECT SCREEN_W - 1,        SCREEN_H - 1,        COLOR_WHITE  ; screen bottom-right
    xor ax, ax
    mov es, ax                          ; ES back to 0 before calling libraries

    ; Print the result under the yellow square. In mode 13h the BIOS text
    ; grid is 40x25 (8x8 cells), so row 21 is y = 168 and column 17 is x = 136.
    mov dh, 21
    mov dl, 17
    call print_set_cursor
    mov bl, COLOR_WHITE                 ; teletype colour in graphics modes
    mov si, msg_ok
    test bp, bp
    jz .report
    mov si, msg_fail
.report:
    call print_str

    ; 5. Animate a white square along row ANIM_Y, bouncing between x = 0 and
    ;    x = 310 (its right edge then touches x = 319). Each frame: wait for
    ;    retrace, erase the square with the background, move it one pixel,
    ;    draw it again. CX = x, BX = step (+1 or -1). Never returns.
    xor cx, cx
    mov dx, ANIM_Y
    mov si, SQUARE
    mov di, SQUARE
    mov bx, 1
.frame:
    call gfx_wait_vsync
    mov al, COLOR_BLUE
    call gfx_fill_rect                  ; erase at the old x
    add cx, bx
    jz .turn                            ; reached the left edge
    cmp cx, SCREEN_W - SQUARE
    jne .draw                           ; not yet at the right edge
.turn:
    neg bx
.draw:
    mov al, COLOR_WHITE
    call gfx_fill_rect                  ; draw at the new x
    jmp .frame

%include "lib/graphics.asm"
%include "lib/print.asm"

msg_ok      db "edges ok", 0
msg_fail    db "edges FAIL", 0

%include "include/stage2_pad.inc"
