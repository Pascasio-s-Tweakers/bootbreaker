; =============================================================================
; graphics.asm - VGA mode 13h drawing (direct writes to A000:0000)
; -----------------------------------------------------------------------------
; Owner: Eusef (Graphics)   Reviewer: Marc
;
; Mode 13h: 320x200, one byte per pixel, pixel (x, y) is at offset y*320 + x
; in segment VGA_SEGMENT. Routines that point ES at the framebuffer must put
; ES back to 0 before returning (see the calling convention in the guide).
; Constants live in include/video.inc.
; =============================================================================

; -----------------------------------------------------------------------------
; gfx_init - switch to mode 13h (INT 10h AX=0013h)
; In:       none
; Out:      screen cleared to colour 0
; Clobbers: none
; -----------------------------------------------------------------------------
gfx_init:
    ; Set mode 13h; the BIOS clears the framebuffer to colour 0.
    ; Some BIOSes clobber extra registers in INT 10h, so save them all.
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    mov ax, VIDEO_MODE_GFX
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
; -----------------------------------------------------------------------------
gfx_text_mode:
    ; Set mode 03h, saving every register around the BIOS call.
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    mov ax, VIDEO_MODE_TEXT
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
    ; Duplicate the colour into AH and store 32000 words (64000 pixels).
    push ax
    push cx
    push di
    push es
    mov ah, al
    mov cx, VGA_SEGMENT
    mov es, cx
    xor di, di
    mov cx, (SCREEN_W * SCREEN_H) / 2
    rep stosw
    pop es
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
    ; Offset = (y << 8) + (y << 6) + x, written through ES = VGA_SEGMENT.
    push bx
    push di
    push es
    mov bx, VGA_SEGMENT
    mov es, bx
    mov di, dx
    shl di, 8
    mov bx, dx
    shl bx, 6
    add di, bx
    add di, cx
    mov [es:di], al
    pop es
    pop di
    pop bx
    ret

; -----------------------------------------------------------------------------
; gfx_fill_rect - draw a filled rectangle
; In:       CX = x, DX = y, SI = width, DI = height, AL = colour
; Out:      none
; Clobbers: none
; Notes:    One rep stosb per row is much faster than gfx_put_pixel per pixel.
;           A zero width or height draws nothing. No bounds check.
; -----------------------------------------------------------------------------
gfx_fill_rect:
    ; Fill DI rows of SI bytes, starting at offset y*320 + x.
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push es
    test si, si
    jz .done
    test di, di
    jz .done

    mov bp, di                  ; BP = rows left
    mov bx, dx
    shl bx, 6
    mov di, dx
    shl di, 8
    add bx, di
    add bx, cx                  ; BX = offset of the top-left pixel
    mov dx, si                  ; DX = width
    mov cx, VGA_SEGMENT
    mov es, cx
.row:
    mov di, bx
    mov cx, dx
    rep stosb
    add bx, SCREEN_W
    dec bp
    jnz .row
.done:
    pop es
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
    ; Skip any retrace already in progress, then wait for the next one.
    push ax
    push dx
    mov dx, VGA_STATUS_PORT
.in_retrace:
    in al, dx
    test al, 08h
    jnz .in_retrace
.wait_retrace:
    in al, dx
    test al, 08h
    jz .wait_retrace
    pop dx
    pop ax
    ret
