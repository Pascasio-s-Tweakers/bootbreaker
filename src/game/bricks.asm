; =============================================================================
; bricks.asm - the brick wall
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
; State: brick_map and [bricks_left] in game/state.asm.
; Brick i is at row = i / BRICK_COLS, col = i % BRICK_COLS:
;   x = BRICK_LEFT + col * (BRICK_W + BRICK_GAP)
;   y = BRICK_TOP  + row * (BRICK_H + BRICK_GAP)
; =============================================================================

; -----------------------------------------------------------------------------
; bricks_init - fill brick_map with one colour per row, set bricks_left
; In:       none
; Out:      every brick alive, [bricks_left] = BRICK_COUNT
; Clobbers: none
; Notes:    Colours come from brick_row_colors, top row first.
; -----------------------------------------------------------------------------
bricks_init:
    push ax
    push bx
    push cx
    push di
    mov di, brick_map                   ; ES:DI = brick_map (ES = 0)
    xor bx, bx                          ; BX = row
.row:
    mov al, [brick_row_colors + bx]
    mov cx, BRICK_COLS
    rep stosb
    inc bx
    cmp bx, BRICK_ROWS
    jb .row
    mov word [bricks_left], BRICK_COUNT
    pop di
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; bricks_rect - screen rectangle of one brick
; In:       BX = brick index (0..BRICK_COUNT-1)
; Out:      CX = x, DX = y, SI = BRICK_W, DI = BRICK_H
; Clobbers: none (besides the outputs)
; -----------------------------------------------------------------------------
bricks_rect:
    push ax
    mov ax, bx
    mov cl, BRICK_COLS
    div cl                              ; AL = row, AH = col
    mov dl, ah                          ; keep col
    mov cl, BRICK_H + BRICK_GAP
    mul cl                              ; AX = row * (BRICK_H + BRICK_GAP)
    add ax, BRICK_TOP
    xchg ax, dx                         ; DX = y, AL = col
    mov cl, BRICK_W + BRICK_GAP
    mul cl                              ; AX = col * (BRICK_W + BRICK_GAP)
    add ax, BRICK_LEFT
    mov cx, ax                          ; CX = x
    mov si, BRICK_W
    mov di, BRICK_H
    pop ax
    ret

; -----------------------------------------------------------------------------
; bricks_draw_all - draw every live brick
; In:       none
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
bricks_draw_all:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    xor bx, bx
.loop:
    mov al, [brick_map + bx]            ; colour, 0 = broken
    test al, al
    jz .next
    call bricks_rect
    call gfx_fill_rect
.next:
    inc bx
    cmp bx, BRICK_COUNT
    jb .loop
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; bricks_break - destroy one brick
; In:       BX = brick index (must be alive)
; Out:      brick_map[BX] = 0, brick erased, [bricks_left] -= 1,
;           score += POINTS_PER_BRICK
; Clobbers: none
; -----------------------------------------------------------------------------
bricks_break:
    push ax
    push cx
    push dx
    push si
    push di
    mov byte [brick_map + bx], 0
    call bricks_rect
    mov al, BG_COLOR
    call gfx_fill_rect
    dec word [bricks_left]
    mov ax, POINTS_PER_BRICK
    call score_add
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret

; --- Data --------------------------------------------------------------------
brick_row_colors:
    db COLOR_LIGHT_RED, COLOR_LIGHT_MAGENTA, COLOR_YELLOW
    db COLOR_LIGHT_GREEN, COLOR_LIGHT_CYAN
%if ($ - brick_row_colors) != BRICK_ROWS
    %error "brick_row_colors needs exactly BRICK_ROWS entries"
%endif
