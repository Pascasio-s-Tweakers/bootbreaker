; =============================================================================
; paddle.asm - the player's paddle
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
; State: [paddle_x] in game/state.asm. Size and speed in include/game.inc.
; =============================================================================

; -----------------------------------------------------------------------------
; paddle_reset - centre the paddle
; In:       none
; Out:      [paddle_x] = (SCREEN_W - PADDLE_W) / 2
; Clobbers: none
; -----------------------------------------------------------------------------
paddle_reset:
    mov word [paddle_x], (SCREEN_W - PADDLE_W) / 2
    ret

; -----------------------------------------------------------------------------
; paddle_update - move the paddle for one key press
; In:       AX = key from kbd_poll (0 = no key)
; Out:      [paddle_x] moved by PADDLE_SPEED, clamped to 0..SCREEN_W-PADDLE_W
; Clobbers: none
; Notes:    Accept KEY_LEFT/KEY_A and KEY_RIGHT/KEY_D. Compare AH (scan code).
; -----------------------------------------------------------------------------
paddle_update:
    test ax, ax
    jz .done
    cmp ah, KEY_LEFT
    je .left
    cmp ah, KEY_A
    je .left
    cmp ah, KEY_RIGHT
    je .right
    cmp ah, KEY_D
    je .right
    jmp .done
.left:
    sub word [paddle_x], PADDLE_SPEED
    jge .done                           ; signed: still on screen
    mov word [paddle_x], 0
    jmp .done
.right:
    add word [paddle_x], PADDLE_SPEED
    cmp word [paddle_x], SCREEN_W - PADDLE_W
    jle .done
    mov word [paddle_x], SCREEN_W - PADDLE_W
.done:
    ret

; -----------------------------------------------------------------------------
; paddle_draw - draw the paddle at [paddle_x], PADDLE_Y in PADDLE_COLOR
; paddle_erase - same rectangle in BG_COLOR
; In:       none
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
paddle_draw:
    push ax
    mov al, PADDLE_COLOR
    jmp paddle_erase.fill

paddle_erase:
    push ax
    mov al, BG_COLOR
.fill:                                  ; AL = colour, AX already pushed
    push cx
    push dx
    push si
    push di
    mov cx, [paddle_x]
    mov dx, PADDLE_Y
    mov si, PADDLE_W
    mov di, PADDLE_H
    call gfx_fill_rect
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret
