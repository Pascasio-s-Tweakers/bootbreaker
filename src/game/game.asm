; =============================================================================
; game.asm - top-level game flow: title, main loop, win/lose screens
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
;
; Flow:
;   game_main
;     gfx_init
;     loop:
;       game_title_screen        (wait for ENTER, ESC quits)
;       game_reset               (score, lives, bricks, paddle, ball)
;       repeat game_frame until [game_state] != GS_PLAYING
;       game_end_screen          (win or lose message, wait for a key)
;
; One frame (game_frame), in this order so nothing flickers or skips:
;   1. tmr_wait_tick                      pace the loop
;   2. erase paddle and ball at old spots (before anything moves them)
;   3. kbd_poll -> paddle_update          every waiting key; ESC sets GS_QUIT
;   4. ball_update                        move by (dx, dy)
;   5. collision_check                    walls, paddle, bricks, floor
;   6. draw paddle, ball, HUD
; =============================================================================

; Print a message centred on a text row of the mode 13h screen.
; %1 = row, %2 = message label (with a matching %2.len). Needs BL = colour.
%macro PRINT_CENTERED 2
    mov dh, %1
    mov dl, (TEXT_COLS - %{2}.len) / 2
    mov si, %2
    call game_print_at
%endmacro

; -----------------------------------------------------------------------------
; game_main - run the game forever
; In:       none (Stage 2 environment set up by stage2_entry)
; Out:      does not return (halts after GS_QUIT)
; -----------------------------------------------------------------------------
game_main:
    call gfx_init
.title:
    mov byte [game_state], GS_TITLE
    call game_title_screen
    cmp byte [game_state], GS_QUIT
    je .quit
    call game_reset
.play:
    call game_frame
    cmp byte [game_state], GS_PLAYING
    je .play
    cmp byte [game_state], GS_QUIT
    je .quit
    call game_end_screen
    cmp byte [game_state], GS_QUIT
    jne .title
.quit:
    call gfx_text_mode
    mov bl, COLOR_LIGHT_GRAY
    mov si, msg_bye
    call print_str
.halt:
    hlt                                 ; interrupts stay on (rule 7)
    jmp .halt

; -----------------------------------------------------------------------------
; game_title_screen - draw the title and wait for the player
; In:       none
; Out:      [game_state] = GS_PLAYING (ENTER) or GS_QUIT (ESC)
; Clobbers: none
; -----------------------------------------------------------------------------
game_title_screen:
    push ax
    push bx
    push dx
    push si
    mov al, BG_COLOR
    call gfx_clear
    mov bl, COLOR_LIGHT_CYAN
    PRINT_CENTERED 8, msg_title
    mov bl, COLOR_WHITE
    PRINT_CENTERED 12, msg_start
    PRINT_CENTERED 13, msg_quit
    mov bl, COLOR_LIGHT_GRAY
    PRINT_CENTERED 16, msg_controls
    call kbd_flush
.wait:
    call kbd_wait
    cmp ah, KEY_ENTER
    je .start
    cmp ah, KEY_ESC
    jne .wait
    mov byte [game_state], GS_QUIT
    jmp .done
.start:
    mov byte [game_state], GS_PLAYING
.done:
    pop si
    pop dx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; game_reset - start a new game
; In:       none
; Out:      score = 0, lives = START_LIVES, bricks rebuilt, paddle and ball
;           reset, screen redrawn, [game_state] = GS_PLAYING
; Clobbers: none
; -----------------------------------------------------------------------------
game_reset:
    push ax
    mov al, BG_COLOR
    call gfx_clear
    call score_reset
    call bricks_init
    call paddle_reset
    call ball_reset
    call bricks_draw_all
    call paddle_draw
    call ball_draw
    call score_draw
    mov byte [game_state], GS_PLAYING
    call kbd_flush
    pop ax
    ret

; -----------------------------------------------------------------------------
; game_frame - advance the game by one frame (see the order above)
; In:       none
; Out:      [game_state] may change to GS_WON, GS_LOST or GS_QUIT
; Clobbers: none
; Notes:    Erasing comes before paddle_update: erasing after it would wipe
;           the paddle at its new spot and leave the old one on screen.
;           Paces on tmr_wait_tick (18.2 Hz); switch to gfx_wait_vsync once
;           graphics lands if the ball looks choppy.
; -----------------------------------------------------------------------------
game_frame:
    push ax
    call tmr_wait_tick
    call paddle_erase
    call ball_erase
.keys:
    call kbd_poll                       ; drain every waiting key
    test ax, ax
    jz .move
    cmp ah, KEY_ESC
    je .quit
    call paddle_update
    jmp .keys
.quit:
    mov byte [game_state], GS_QUIT
    jmp .done
.move:
    call ball_update
    call collision_check
    call paddle_draw
    cmp byte [game_state], GS_LOST
    je .hud                             ; the ball fell off the bottom: keep it erased
    call ball_draw
.hud:
    call score_draw
.done:
    pop ax
    ret

; -----------------------------------------------------------------------------
; game_end_screen - show "YOU WIN" or "GAME OVER" with the final score
; In:       [game_state] = GS_WON or GS_LOST
; Out:      waits for a key; ESC sets GS_QUIT, anything else GS_TITLE
; Clobbers: none
; Notes:    Drawn over the playfield. Waits END_PAUSE_TICKS and flushes the
;           keyboard first, so a key held during play does not skip it.
; -----------------------------------------------------------------------------
game_end_screen:
    push ax
    push bx
    push cx
    push dx
    push si
    cmp byte [game_state], GS_WON
    jne .lost
    mov bl, COLOR_YELLOW
    PRINT_CENTERED 11, msg_win
    jmp .score
.lost:
    mov bl, COLOR_LIGHT_RED
    PRINT_CENTERED 11, msg_lose
.score:
    mov bl, COLOR_WHITE
    mov dh, 13
    mov dl, (TEXT_COLS - msg_final.len - 3) / 2     ; room for ~3 digits
    mov si, msg_final
    call game_print_at
    mov ax, [score]
    call print_u16
    mov bl, COLOR_LIGHT_GRAY
    PRINT_CENTERED 15, msg_again
    mov cx, END_PAUSE_TICKS
    call tmr_wait_ticks
    call kbd_flush
    call kbd_wait
    cmp ah, KEY_ESC
    jne .title
    mov byte [game_state], GS_QUIT
    jmp .done
.title:
    mov byte [game_state], GS_TITLE
.done:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; game_print_at - print a string at a text position
; In:       DH = row, DL = column, DS:SI = string, BL = colour
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
game_print_at:
    call print_set_cursor
    call print_str
    ret


; --- Data --------------------------------------------------------------------
msg_title       db "B O O T B R E A K E R", 0
.len            equ $ - msg_title - 1
msg_start       db "ENTER   start", 0
.len            equ $ - msg_start - 1
msg_quit        db "ESC     quit ", 0
.len            equ $ - msg_quit - 1
msg_controls    db "LEFT/RIGHT or A/D to move", 0
.len            equ $ - msg_controls - 1
msg_win         db "YOU WIN!", 0
.len            equ $ - msg_win - 1
msg_lose        db "GAME OVER", 0
.len            equ $ - msg_lose - 1
msg_final       db "SCORE ", 0
.len            equ $ - msg_final - 1
msg_again       db "Any key: title   ESC: quit", 0
.len            equ $ - msg_again - 1
msg_bye         db "BootBreaker halted. Thanks for playing!", 0
