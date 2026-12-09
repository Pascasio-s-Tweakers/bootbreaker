; =============================================================================
; score.asm - score, lives and the HUD line
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
; State: [score], [lives] in game/state.asm. Drawn with lib/print.asm in
; text row 0 (above HUD_HEIGHT), e.g. "SCORE 120               LIVES 3".
; =============================================================================

; -----------------------------------------------------------------------------
; score_reset - score = 0, lives = START_LIVES
; In:       none
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
score_reset:
    mov word [score], 0
    mov byte [lives], START_LIVES
    ret

; -----------------------------------------------------------------------------
; score_add - add points
; In:       AX = points
; Out:      [score] += AX
; Clobbers: none
; -----------------------------------------------------------------------------
score_add:
    add [score], ax
    ret

; -----------------------------------------------------------------------------
; score_lose_life - take one life away
; In:       none
; Out:      [lives] -= 1; CF = 1 if no lives are left (game over), else CF = 0
; Clobbers: none
; -----------------------------------------------------------------------------
score_lose_life:
    dec byte [lives]
    jz .over
    clc
    ret
.over:
    stc
    ret

; -----------------------------------------------------------------------------
; score_draw - redraw the HUD (score and lives)
; In:       none
; Out:      none
; Clobbers: none
; Notes:    The score only grows during a game and the screen is cleared
;           between games, so old digits never need blanking. Lives is one
;           digit while START_LIVES <= 9.
; -----------------------------------------------------------------------------
score_draw:
    push ax
    push bx
    push dx
    push si
    mov bl, HUD_COLOR
    xor dx, dx                          ; row 0, column 0
    call print_set_cursor
    mov si, msg_hud_score
    call print_str
    mov ax, [score]
    call print_u16
    mov dl, HUD_LIVES_COL               ; DH is still row 0
    call print_set_cursor
    mov si, msg_hud_lives
    call print_str
    xor ah, ah
    mov al, [lives]
    call print_u16
    pop si
    pop dx
    pop bx
    pop ax
    ret

; --- Data --------------------------------------------------------------------
msg_hud_score   db "SCORE ", 0
msg_hud_lives   db "LIVES ", 0
