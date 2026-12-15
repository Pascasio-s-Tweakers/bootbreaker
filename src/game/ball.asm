; =============================================================================
; ball.asm - ball position and movement
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
; State: [ball_x], [ball_y], [ball_dx], [ball_dy] in game/state.asm.
; Bouncing is decided in collision.asm; this file only moves and draws.
; =============================================================================

; -----------------------------------------------------------------------------
; ball_reset - place the ball just above the paddle centre, moving up
; In:       [paddle_x]
; Out:      ball position and velocity set (BALL_START_DX, BALL_START_DY)
; Clobbers: none
; Notes:    The sign of dx comes from the low bit of the tick counter, so the
;           first bounce is not always the same way.
; -----------------------------------------------------------------------------
ball_reset:
    push ax
    mov ax, [paddle_x]
    add ax, (PADDLE_W - BALL_SIZE) / 2
    mov [ball_x], ax
    mov word [ball_y], PADDLE_Y - BALL_SIZE - 1
    mov word [ball_dy], BALL_START_DY
    mov word [ball_dx], BALL_START_DX
    call tmr_get_ticks
    test al, 1
    jz .done
    neg word [ball_dx]
.done:
    pop ax
    ret

; -----------------------------------------------------------------------------
; ball_update - add velocity to position
; In:       none
; Out:      [ball_x] += [ball_dx], [ball_y] += [ball_dy]
; Clobbers: none
; -----------------------------------------------------------------------------
ball_update:
    push ax
    mov ax, [ball_dx]
    add [ball_x], ax
    mov ax, [ball_dy]
    add [ball_y], ax
    pop ax
    ret

; -----------------------------------------------------------------------------
; ball_draw - draw the ball (BALL_SIZE square, BALL_COLOR)
; ball_erase - same square in BG_COLOR
; In:       none
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
ball_draw:
    push ax
    mov al, BALL_COLOR
    jmp ball_erase.fill

ball_erase:
    push ax
    mov al, BG_COLOR
.fill:                                  ; AL = colour, AX already pushed
    push cx
    push dx
    push si
    push di
    mov cx, [ball_x]
    mov dx, [ball_y]
    mov si, BALL_SIZE
    mov di, BALL_SIZE
    call gfx_fill_rect
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret
