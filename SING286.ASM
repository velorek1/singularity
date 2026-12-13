; SING286 - 80286, VGA, no coprocessor
; TASM SING286.ASM
; TLINK /t SING286.OBJ
.model tiny
.286
.code
org 100h
start:
    mov     ax, 13h
    int     10h
    cld
    mov     dx, 03c8h
    xor     ax, ax
    out     dx, al
    inc     dx
    mov     si, offset colors
    mov     cx, 4

; Four 32-entry ramps. Each component stores its starting value and step.
pal:
    mov     bx, 32
demo_next:
    push    si
    rept    3
    lodsb
    out     dx, al
    add     al, [si]
    mov     [si-1], al
    inc     si
    endm
    pop     si
    dec     bx
    jnz     demo_next
    add     si, 6
    loop    pal
    push    08000h
    pop     ds
    push    9000h
    pop     es
    mov     bp, 400h   ; SS scratch area. DS:0500h holds the sine table.
    xor     di, di
; DS = fixed background, ES = particle buffer.
sky:
    mov     ax, di
    xor     dx, dx
    mov     bx, 320
    div     bx
    sub     ax, 100
    imul    ax, ax, 19
    sar     ax, 4
    sub     dx, 160
    mov     bx, dx
    imul    ax
    xchg    ax, bx
    imul    ax
    add     ax, bx
; Subtract successive odd numbers to find the integer square root.
    xor     bx, bx
root:
    inc     bx
    sub     ax, bx
    jc      short gotroot
    inc     bx
    jmp     short root
gotroot:
    shr     bx, 1
    mov     cx, bx
    sub     bx, 34
    jns     short outside
    neg     bx
    shl     bx, 2

; Intensity falls off faster inside the photon ring.
outside:
    add     bx, 4
    mov     ax, 480
    xor     dx, dx
    div     bx
    sub     al, 3
    jns     short demo_light
    xor     ax, ax
demo_light:
    cmp     cx, 40
    jb      short nostar
    call    demo_rand
    test    dx, 0ff80h
    jnz     short nostar
    add     al, dl
    shr     al, 1
nostar:
    mov     [di], al
    stosb
    cmp     di, 64000
    jne     sky
    push    cs
    pop     ds

; Signed parabolic sine approximation. A turn is 256 steps.
    xor     bx, bx
wave:
    mov     al, bl
    and     al, 127
    mov     ah, 128
    sub     ah, al
    mul     ah
    shr     ax, 5
    dec     al
    test    bl, bl
    jns     short positive
    neg     al
positive:
    mov     [bx+500h], al
    inc     bl
    jnz     wave
    mov     [bp+12], bx
demo_frame:
    inc     word ptr [bp+12]
    mov     bx, [bp+12]
    shr     bx, 1
    xor     bh, bh
    mov     al, [bx+500h]
    cbw
    mov     [bp+10], ax
    mov     si, 123
    mov     cx, 5900

; Bias radii toward the inner edge. Four arms with random spread and a radial twist.
particle:
    call    demo_rand
    mov     al, dh
    mul     al
    shr     ax, 9
    add     ax, 46
    mov     [bp], ax
; Per-radius fixed point angular velocity, wrapping on every turn.
    xchg    ax, bx
    mov     ax, 8192
    cwd
    div     bx
    imul    word ptr [bp+12]
    shr     ax, 6
    call    demo_rand
    and     dl, 0dfh
    add     al, dl
    shl     bx, 1
    sub     al, bl
    xor     ah, ah
    xchg    ax, bx
    mov     al, [bx+500h]
    cbw
    xchg    ax, di
    add     bl, 64
    mov     al, [bx+500h]
    cbw
    imul    word ptr [bp]
    sar     ax, 7
    xchg    ax, bx
; DI = sine scaled by 128, BX = screen x relative to centre.
    mov     ax, di
    imul    word ptr [bp]
    sar     ax, 10
    xchg    ax, di
    test    ax, ax
    jns     short front
    ; Negative sine: cube it to arch the far side of the disk.
    mov     [bp+2], al
    imul    al
    mov     al, ah
    imul    byte ptr [bp+2]
    mov     al, ah
    cbw
    jmp     short project
front:
    sar     ax, 3
project:
    add     ax, di
    xchg    ax, di
    mov     ax, bx
    imul    word ptr [bp+10]
    sar     ax, 9
    sub     di, ax
    xchg    ax, di
    call    demo_rand
    sar     dx, 14
    add     ax, dx
    imul    ax, ax, 320
    lea     di, [bx+160]
    cmp     di, 320
    jae     short demo_skip
    add     ax, 32000
    add     di, ax
    cmp     byte ptr es:[di], 109
    ja      short demo_skip
    add     byte ptr es:[di], 16
demo_skip:
    dec     cx
    jz      short copyframe
    jmp     particle
copyframe:
    mov     dx, 03dah

; Wait for retrace, then copy 64000 bytes to VGA.
demo_sync:
    in      al, dx
    test    al, 8
    jz      demo_sync
    push    es
    pop     ds
    push    0a000h
    pop     es
    xor     si, si
    xor     di, di
    mov     cx, 32000
    rep     movsw
    push    8000h
    pop     es
    xor     bx, bx
    mov     di, 320

; Diffuse and fade the trails while retaining the sky as a minimum intensity.
blur:
    xor     ax, ax
    mov     al, [di-320]
    mov     bl, [di+320]
    add     ax, bx
    mov     bl, [di-1]
    add     ax, bx
    mov     bl, [di+1]
    add     ax, bx
    shr     ax, 2
    sub     al, 2
    jb      short demo_base
    cmp     al, es:[di]
    ja      short paint
demo_base:
    mov     al, es:[di]
paint:
    mov     [di], al
    inc     di
    cmp     di, 63680
    jne     blur
    push    ds
    pop     es
    push    cs
    pop     ds
    in      al, 060h
    dec     al
    jz      short done
    jmp     demo_frame
done:
    mov     ax, 0003h
    int     10h
    ret

; 16-bit linear congruential generator. SI holds the seed, DX returns the sample.
demo_rand:
    imul    si, si, 25173
    add     si, 13849
    mov     dx, si
    ret
colors label byte
    db      0, 1, 0, 0, 0, 1
    db      32, 1, 0, 1, 32, 0
    db      63, 0, 32, 1, 32, 0
    db      63, 0, 63, 0, 32, 1

end start
