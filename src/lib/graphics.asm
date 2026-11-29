; =============================================================================
; graphics.asm - VGA mode 13h drawing (direct writes to A000:0000)
; -----------------------------------------------------------------------------
; Owner: Eusef (Graphics)   Reviewer: Marc
;
; Mode 13h: 320x200, one byte per pixel, pixel (x, y) is at offset y*320 + x
; in segment VGA_SEGMENT. Routines that point ES at the framebuffer must put
; ES back to 0 before returning (see the calling convention in the guide).
; Constants live in include/video.inc.
;
; Every routine here preserves all registers (Clobbers: none). The drawing
; routines restore ES by popping the caller's value, which is 0 under the
; Stage 2 convention. The string instructions (stosb/stosw) assume DF = 0.
; =============================================================================

; -----------------------------------------------------------------------------
; gfx_init - switch to mode 13h (INT 10h AX=0013h)
; In:       none
; Out:      screen cleared to colour 0
; Clobbers: none
; Notes:    INT 10h AH=00h clears video memory as part of the mode switch,
;           so no gfx_clear is needed afterwards.
; -----------------------------------------------------------------------------
gfx_init:
    ; Some BIOSes change registers other than AX inside INT 10h (BP and DI
    ; are common), so every register is saved, not just AX.
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    mov ax, VIDEO_MODE_GFX              ; AH = 00h (set mode), AL = 13h
    int 10h
    pop es
    pop ds
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; gfx_text_mode - go back to 80x25 text mode (INT 10h AX=0003h)
; In:       none
; Out:      none
; Clobbers: none
; Notes:    Clears the screen and puts the cursor at the top left. Use it
;           before halting so the player is not left on a graphics screen.
; -----------------------------------------------------------------------------
gfx_text_mode:
    ; Same register-saving reason as gfx_init.
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    mov ax, VIDEO_MODE_TEXT             ; AH = 00h (set mode), AL = 03h
    int 10h
    pop es
    pop ds
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------------------------------------------------------
; gfx_clear - fill the whole screen with one colour
; In:       AL = colour
; Out:      none
; Clobbers: none
; Notes:    rep stosw over 32000 words is the fast way.
; -----------------------------------------------------------------------------
gfx_clear:
    push ax
    push cx
    push di
    push es
    ; stosw writes AX, so copy the colour into both bytes to fill two
    ; pixels per store: 64000 pixels = 32000 words.
    mov ah, al
    mov cx, VGA_SEGMENT                 ; ES cannot be loaded from an immediate
    mov es, cx
    xor di, di                          ; ES:DI = pixel (0, 0)
    mov cx, (SCREEN_W * SCREEN_H) / 2
    rep stosw
    pop es                              ; back to the caller's ES (0)
    pop di
    pop cx
    pop ax
    ret

; -----------------------------------------------------------------------------
; gfx_put_pixel - plot one pixel
; In:       CX = x (0..319), DX = y (0..199), AL = colour
; Out:      none
; Clobbers: none
; Notes:    No bounds check; callers keep coordinates on screen.
;           y*320 = (y << 8) + (y << 6) avoids a slow MUL.
; -----------------------------------------------------------------------------
gfx_put_pixel:
    push bx
    push di
    push es
    mov bx, VGA_SEGMENT
    mov es, bx
    ; DI = y*256 + y*64 + x = y*320 + x. y <= 199, so y*256 fits in 16 bits.
    mov di, dx
    shl di, 8                           ; DI = y * 256
    mov bx, dx
    shl bx, 6                           ; BX = y * 64
    add di, bx                          ; DI = y * 320
    add di, cx                          ; DI = y * 320 + x
    mov [es:di], al
    pop es                              ; back to the caller's ES (0)
    pop di
    pop bx
    ret

; -----------------------------------------------------------------------------
; gfx_fill_rect - draw a filled rectangle
; In:       CX = x, DX = y, SI = width, DI = height, AL = colour
; Out:      none
; Clobbers: none
; Notes:    One rep stosb per row is much faster than gfx_put_pixel per pixel.
;           A zero width or height draws nothing. No bounds check: if
;           x + width > 320 the row spills onto the start of the next line.
;           Covers x..x+width-1 and y..y+height-1 (a 10-wide rect at x = 0
;           ends at x = 9).
; -----------------------------------------------------------------------------
gfx_fill_rect:
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    ; rep stosb with CX = 0 would do nothing, but the row loop below runs
    ; at least once and "dec bp" from 0 would wrap to 65535 rows.
    test si, si
    jz .done
    test di, di
    jz .done

    ; rep stosb needs CX (count) and DI (destination), which are also our
    ; x and height arguments, so move everything to other registers first:
    ;   BX = offset of the current row's first pixel
    ;   DX = width (pixels per row)
    ;   BP = rows left to draw
    mov bp, di
    mov bx, dx
    shl bx, 6                           ; BX = y * 64
    mov di, dx
    shl di, 8                           ; DI = y * 256
    add bx, di                          ; BX = y * 320
    add bx, cx                          ; BX = y * 320 + x
    mov dx, si
    mov cx, VGA_SEGMENT
    mov es, cx
.row:
    mov di, bx
    mov cx, dx
    rep stosb                           ; fill one row with AL
    add bx, SCREEN_W                    ; same x, one row down
    dec bp
    jnz .row
.done:
    pop es                              ; back to the caller's ES (0)
    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret

; -----------------------------------------------------------------------------
; gfx_wait_vsync - wait for the start of the next vertical retrace (~70 Hz)
; In:       none
; Out:      none
; Clobbers: none
; Notes:    Poll VGA_STATUS_PORT bit 3: wait while set, then wait while clear.
;           Drawing right after this reduces flicker.
; -----------------------------------------------------------------------------
gfx_wait_vsync:
    push ax
    push dx
    mov dx, VGA_STATUS_PORT             ; port above 0FFh must go through DX
    ; If we were called in the middle of a retrace, wait for it to end
    ; first; otherwise we would return late in a retrace with little time
    ; left to draw.
.in_retrace:
    in al, dx
    test al, 08h                        ; bit 3 = vertical retrace
    jnz .in_retrace
    ; Now wait for the next retrace to begin.
.wait_retrace:
    in al, dx
    test al, 08h
    jz .wait_retrace
    pop dx
    pop ax
    ret
