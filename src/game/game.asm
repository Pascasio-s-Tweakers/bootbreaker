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
%ifdef DEBUG
    mov bl, COLOR_LIGHT_RED
    PRINT_CENTERED 20, msg_debug
    PRINT_CENTERED 21, msg_debug2
%endif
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
;           Paces on tmr_wait_tick (18.2 Hz). gfx_wait_vsync (~70 Hz) would
;           be smoother but about 4x faster, so the speeds in game.inc would
;           need retuning first.
; -----------------------------------------------------------------------------
game_frame:
    push ax
    call tmr_wait_tick
%ifdef DEBUG
    call dbg_slow                       ; before erasing, or slow speeds flicker
%endif
    call paddle_erase
    call ball_erase
.keys:
    call kbd_poll                       ; drain every waiting key
    test ax, ax
    jz .move
    cmp ah, KEY_ESC
    je .quit
%ifdef DEBUG
    call dbg_key
%endif
    call paddle_update
    jmp .keys
.quit:
    mov byte [game_state], GS_QUIT
    jmp .done
.move:
%ifdef DEBUG
    call dbg_steps                      ; ball_update + collision_check, 1-8 times
    call dbg_wide_draw                  ; under the paddle, so it stays visible
%else
    call ball_update
    call collision_check
%endif
    call paddle_draw
    cmp byte [game_state], GS_LOST
    je .hud                             ; the ball fell off the bottom: keep it erased
    call ball_draw
.hud:
    call score_draw
%ifdef DEBUG
    call dbg_hud
%endif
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

%ifdef DEBUG
; -----------------------------------------------------------------------------
; dbg_key - cheat keys, debug build only (make DEBUG=1)
; In:       AX = key from kbd_poll
; Out:      W: every brick broken    L: last life lost
;           K: one life lost         T: autopilot on or off
;           F: full-width paddle on or off
;           - and =: game speed down and up (x1/4 .. x8)
; Clobbers: none
; Notes:    W, L and K go through the real code (bricks_break, then the floor
;           and win checks in collision_check), so they test those paths
;           instead of jumping straight to the end screens.
; -----------------------------------------------------------------------------
dbg_key:
    cmp ah, DBG_KEY_WIN
    je .win
    cmp ah, DBG_KEY_LOSE
    je .lose
    cmp ah, DBG_KEY_LIFE
    je .drop
    cmp ah, DBG_KEY_WIDE
    je .wide
    cmp ah, DBG_KEY_SLOWER
    je .slower
    cmp ah, DBG_KEY_FASTER
    je .faster
    cmp ah, DBG_KEY_AUTO
    jne .done
    xor byte [dbg_auto], 1
    ret
.slower:
    cmp byte [dbg_speed], 0
    je .done
    dec byte [dbg_speed]
    ret
.faster:
    cmp byte [dbg_speed], DBG_SPEED_MAX
    je .done
    inc byte [dbg_speed]
    ret
.wide:
    xor byte [dbg_wide], 1
    jnz .done                           ; turned on: drawn this frame
    push ax                             ; turned off: wipe the bar
    mov al, BG_COLOR
    call dbg_wide_fill
    pop ax
    ret
.lose:
    mov byte [lives], 1
.drop:
    mov word [ball_y], SCREEN_H         ; below the floor: lost at the next check
    ret
.win:
    push bx
    xor bx, bx
.brick:
    cmp byte [brick_map + bx], 0
    je .next
    call bricks_break
.next:
    inc bx
    cmp bx, BRICK_COUNT
    jb .brick
    pop bx
.done:
    ret

; -----------------------------------------------------------------------------
; dbg_autopilot - when on, keep the paddle under the ball (debug build only)
; In:       [dbg_auto], ball position
; Out:      [paddle_x] placed so the ball lands [dbg_aim] pixels from its left
; Clobbers: none
; Notes:    A new aim is picked from the tick counter while the ball rises,
;           so it leaves the paddle at varying angles and reaches every brick
;           instead of repeating one path.
; -----------------------------------------------------------------------------
dbg_autopilot:
    cmp byte [dbg_auto], 0
    je .done
    push ax
    cmp word [ball_dy], 0
    jg .track                           ; falling: keep the current aim
    call tmr_get_ticks
    and al, 31
    add al, (PADDLE_W - 32) / 2         ; aim 4..35 on a 40-pixel paddle
    mov [dbg_aim], al
.track:
    mov ax, [ball_x]
    add ax, BALL_SIZE / 2
    sub al, [dbg_aim]
    sbb ah, 0                           ; AX = ball centre - aim
    jge .not_left
    xor ax, ax
.not_left:
    cmp ax, SCREEN_W - PADDLE_W
    jle .set
    mov ax, SCREEN_W - PADDLE_W
.set:
    mov [paddle_x], ax
    pop ax
.done:
    ret

; -----------------------------------------------------------------------------
; dbg_wide_bounce - full-width paddle: bounce the ball anywhere along the
;                   paddle line (debug build only)
; In:       [dbg_wide], ball position and velocity
; Out:      a falling ball at the paddle line goes back up with a new dx
; Clobbers: none
; Notes:    Only a ball at the paddle line bounces, so K and L (which put the
;           ball below the screen) still lose a life. dx is +-1 or +-2 from the
;           tick counter, so the ball keeps reaching new bricks.
; -----------------------------------------------------------------------------
dbg_wide_bounce:
    cmp byte [dbg_wide], 0
    je .done
    cmp word [ball_dy], 0
    jle .done                           ; rising: nothing to catch
    cmp word [ball_y], PADDLE_Y - BALL_SIZE
    jl .done                            ; not down at the paddle yet
    cmp word [ball_y], PADDLE_Y + PADDLE_H
    jge .done                           ; already far below (K, L)
    mov word [ball_y], PADDLE_Y - BALL_SIZE
    neg word [ball_dy]
    push ax
    call tmr_get_ticks
    mov ah, al
    and ax, 0x0201                      ; AL bit 0 = speed, AH bit 1 = direction
    inc al                              ; 1 or 2
    test ah, ah
    mov ah, 0
    jz .right
    neg ax
.right:
    mov [ball_dx], ax
    pop ax
.done:
    ret

; -----------------------------------------------------------------------------
; dbg_wide_draw - draw the full-width bar when it is on (debug build only)
; dbg_wide_fill - fill the paddle line across the screen
; In:       dbg_wide_fill: AL = colour
; Out:      none
; Clobbers: none
; -----------------------------------------------------------------------------
dbg_wide_draw:
    cmp byte [dbg_wide], 0
    je .done
    push ax
    mov al, DBG_WIDE_COLOR
    call dbg_wide_fill
    pop ax
.done:
    ret

dbg_wide_fill:
    push cx
    push dx
    push si
    push di
    xor cx, cx
    mov dx, PADDLE_Y
    mov si, SCREEN_W
    mov di, PADDLE_H
    call gfx_fill_rect
    pop di
    pop si
    pop dx
    pop cx
    ret

; -----------------------------------------------------------------------------
; dbg_steps - move and collide once per speed step (debug build only)
; In:       [dbg_speed]
; Out:      ball_update, autopilot, wide bounce and collision_check run 1, 2,
;           4 or 8 times
; Clobbers: none
; Notes:    Every step runs the full collision check, so a fast game cannot
;           tunnel through bricks. Stops early when the game ends or a life is
;           lost: collision_check has then drawn the reset ball, and moving it
;           again would leave that drawing behind on screen.
; -----------------------------------------------------------------------------
dbg_steps:
    push ax
    push bx
    push cx
    mov bl, [dbg_speed]
    xor bh, bh
    mov cl, [dbg_step_count + bx]
    xor ch, ch
.step:
    mov al, [lives]
    call ball_update
    call dbg_autopilot                  ; after the move, before the paddle test
    call dbg_wide_bounce
    call collision_check
    cmp byte [game_state], GS_PLAYING
    jne .done
    cmp al, [lives]
    jne .done
    loop .step
.done:
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; dbg_slow - wait the extra ticks of a slow speed (debug build only)
; In:       [dbg_speed]
; Out:      waited 0, 1 or 3 more ticks
; Clobbers: none
; -----------------------------------------------------------------------------
dbg_slow:
    push bx
    push cx
    mov bl, [dbg_speed]
    xor bh, bh
    mov cl, [dbg_tick_count + bx]
    xor ch, ch
    dec cx                              ; game_frame already waited one
    call tmr_wait_ticks                 ; CX = 0 returns at once
    pop cx
    pop bx
    ret

; -----------------------------------------------------------------------------
; dbg_hud - show the game speed in the HUD row (debug build only)
; In:       [dbg_speed]
; Out:      "SPEED x.." drawn at DBG_SPEED_COL
; Clobbers: none
; -----------------------------------------------------------------------------
dbg_hud:
    push ax
    push bx
    push dx
    push si
    mov bl, HUD_COLOR
    mov dh, 0
    mov dl, DBG_SPEED_COL
    mov si, msg_dbg_speed
    call game_print_at
    mov al, [dbg_speed]
    mov ah, DBG_SPEED_LABEL
    mul ah                              ; AX = index * label size
    mov si, dbg_speed_labels
    add si, ax
    call print_str                      ; continues after "SPEED "
    pop si
    pop dx
    pop bx
    pop ax
    ret
%endif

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
%ifdef DEBUG
msg_debug       db "DEBUG W win L lose K life T auto F wide", 0
.len            equ $ - msg_debug - 1
msg_debug2      db "- slower   = faster", 0
.len            equ $ - msg_debug2 - 1
msg_dbg_speed   db "SPEED ", 0
; One entry per speed level, slowest first. Labels are padded to one size so
; a short one fully covers a longer one in the HUD.
dbg_tick_count  db 4, 2, 1, 1, 1, 1     ; ticks per frame
dbg_step_count  db 1, 1, 1, 2, 4, 8     ; game steps per frame
dbg_speed_labels:
                db "x1/4", 0
                db "x1/2", 0
                db "x1  ", 0
                db "x2  ", 0
                db "x4  ", 0
                db "x8  ", 0
%endif
