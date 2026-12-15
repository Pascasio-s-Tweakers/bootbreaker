; =============================================================================
; collision.asm - ball against walls, paddle, bricks and the floor
; -----------------------------------------------------------------------------
; Owner: JP (Game logic)    Reviewer: Eusef
;
; Everything is axis-aligned rectangles (AABB): two rectangles overlap when
;   ax < bx + bw  and  bx < ax + aw  and  ay < by + bh  and  by < ay + ah
; Bounce = negate dx (side hit) or dy (top/bottom hit). Watch signed compares:
; use jl/jg for positions that can go negative, not jb/ja.
;
; Walls and the paddle set the sign of the velocity (never just flip it) and
; push the ball back inside, so the ball cannot get stuck in a wall.
; =============================================================================

; -----------------------------------------------------------------------------
; collision_check - run every collision test for this frame
; In:       ball and paddle state after ball_update (both already erased)
; Out:      velocities flipped as needed, bricks broken, and on a floor hit
;           a life lost (GS_LOST when none left); GS_WON when bricks_left = 0
; Clobbers: none
; Notes:    After a lost life the paddle and ball are reset, drawn, and the
;           game pauses for LIFE_PAUSE_TICKS so the player can get ready.
; -----------------------------------------------------------------------------
collision_check:
    call col_walls
    jnc .in_play
    call score_lose_life
    jc .game_over
    call paddle_reset
    call ball_reset
    call score_draw
    call paddle_draw
    call ball_draw
    push cx
    mov cx, LIFE_PAUSE_TICKS
    call tmr_wait_ticks
    pop cx
    call kbd_flush                      ; drop keys pressed during the pause
    ret
.game_over:
    mov byte [game_state], GS_LOST
    ret
.in_play:
    call col_paddle
    call col_bricks
    cmp word [bricks_left], 0
    jne .done
    mov byte [game_state], GS_WON
.done:
    ret

; -----------------------------------------------------------------------------
; col_ball_vs_rect - does the ball overlap a rectangle?
; In:       CX = x, DX = y, SI = width, DI = height
; Out:      CF = 1 if the ball overlaps, CF = 0 if not
; Clobbers: none
; -----------------------------------------------------------------------------
col_ball_vs_rect:
    push ax
    mov ax, cx                          ; ball_x < x + w
    add ax, si
    cmp [ball_x], ax
    jge .miss
    mov ax, [ball_x]                    ; x < ball_x + BALL_SIZE
    add ax, BALL_SIZE
    cmp cx, ax
    jge .miss
    mov ax, dx                          ; ball_y < y + h
    add ax, di
    cmp [ball_y], ax
    jge .miss
    mov ax, [ball_y]                    ; y < ball_y + BALL_SIZE
    add ax, BALL_SIZE
    cmp dx, ax
    jge .miss
    pop ax
    stc
    ret
.miss:
    pop ax
    clc
    ret

; -----------------------------------------------------------------------------
; col_walls - bounce off the left, right and top walls (top = HUD_HEIGHT)
; In:       none
; Out:      CF = 1 if the ball went below the paddle (floor), else CF = 0
; Clobbers: none
; Notes:    The floor is the bottom of the screen, so a ball that slips past
;           the paddle's edge is lost a few frames later, not instantly.
; -----------------------------------------------------------------------------
col_walls:
    cmp word [ball_x], 0                ; left wall
    jge .right
    mov word [ball_x], 0
    cmp word [ball_dx], 0
    jge .right
    neg word [ball_dx]                  ; dx = +|dx|
.right:
    cmp word [ball_x], SCREEN_W - BALL_SIZE
    jle .top
    mov word [ball_x], SCREEN_W - BALL_SIZE
    cmp word [ball_dx], 0
    jle .top
    neg word [ball_dx]                  ; dx = -|dx|
.top:
    cmp word [ball_y], HUD_HEIGHT
    jge .floor
    mov word [ball_y], HUD_HEIGHT
    cmp word [ball_dy], 0
    jge .floor
    neg word [ball_dy]                  ; dy = +|dy|
.floor:
    cmp word [ball_y], SCREEN_H - BALL_SIZE
    jl .no_floor
    stc
    ret
.no_floor:
    clc
    ret

; -----------------------------------------------------------------------------
; col_paddle - bounce off the paddle (force dy negative)
; In:       none
; Out:      none
; Clobbers: none
; Notes:    Only while the ball moves down. Where the ball's centre lands
;           sets dx: outer quarters BALL_DX_FAST, inner quarters BALL_DX_SLOW,
;           left half to the left, right half to the right.
; -----------------------------------------------------------------------------
col_paddle:
    cmp word [ball_dy], 0
    jle .done
    push ax
    push cx
    push dx
    push si
    push di
    mov cx, [paddle_x]
    mov dx, PADDLE_Y
    mov si, PADDLE_W
    mov di, PADDLE_H
    call col_ball_vs_rect
    jnc .pop
    mov word [ball_y], PADDLE_Y - BALL_SIZE
    neg word [ball_dy]                  ; dy > 0 here, so now dy < 0
    mov ax, [ball_x]                    ; AX = ball centre - paddle left
    add ax, BALL_SIZE / 2
    sub ax, cx
    mov word [ball_dx], -BALL_DX_FAST
    cmp ax, PADDLE_W / 4
    jl .pop
    mov word [ball_dx], -BALL_DX_SLOW
    cmp ax, PADDLE_W / 2
    jl .pop
    mov word [ball_dx], BALL_DX_SLOW
    cmp ax, PADDLE_W * 3 / 4
    jl .pop
    mov word [ball_dx], BALL_DX_FAST
.pop:
    pop di
    pop si
    pop dx
    pop cx
    pop ax
.done:
    ret

; -----------------------------------------------------------------------------
; col_bricks - break at most one brick the ball touches and bounce
; In:       none
; Out:      none
; Clobbers: none
; Notes:    Bounce axis: if the ball's previous x range (x - dx) already
;           overlapped the brick, it came from above or below, so flip dy;
;           otherwise it came from the side, so flip dx.
; -----------------------------------------------------------------------------
col_bricks:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    xor bx, bx
.loop:
    cmp byte [brick_map + bx], 0
    je .next
    call bricks_rect
    call col_ball_vs_rect
    jc .hit
.next:
    inc bx
    cmp bx, BRICK_COUNT
    jb .loop
    jmp .done
.hit:
    mov ax, [ball_x]
    sub ax, [ball_dx]                   ; AX = previous ball_x
    mov dx, cx                          ; DX = brick right edge (y not needed)
    add dx, si
    cmp ax, dx                          ; prev_x < x + w ?
    jge .side
    add ax, BALL_SIZE                   ; x < prev_x + BALL_SIZE ?
    cmp cx, ax
    jge .side
    neg word [ball_dy]                  ; came from above or below
    jmp .break
.side:
    neg word [ball_dx]                  ; came from the left or right
.break:
    call bricks_break
.done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
