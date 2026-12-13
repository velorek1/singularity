; SINGULAR - 16-bit real-mode DOS intro, 386 + 387, VGA
; TASM SINGULAR.ASM
; TLINK /t SINGULAR.OBJ
; Run SINGULAR.COM in DOSBox with cycles max. Esc exits.

.model tiny
.386
.387
.code
org 100h

start:
    mov     ax, 0013h
    int     10h
    fninit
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
    pop     fs
    push    09000h
    pop     es
    mov     bp, 0400h
    xor     di, di

; FS holds the fixed sky, ES the accumulation buffer. Correct for 4:3 pixels.
sky:
    mov     ax, di
    xor     dx, dx
    mov     bx, 320
    div     bx
    sub     ax, 100
    imul    ax, ax, 19
    sar     ax, 4
    sub     dx, 160
    imul    ax, ax
    imul    dx, dx
    add     ax, dx
    movzx   eax, ax
    mov     [bp], eax
    fild    dword ptr [bp]
    fsqrt
    fistp   word ptr [bp]
    mov     bx, [bp]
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
    cmp     word ptr [bp], 40
    jb      short nostar
    call    demo_rand
    test    dx, 0ff80h
    jnz     short nostar
    add     al, dl
    shr     al, 1
nostar:
    mov     fs:[di], al
    stosb
    cmp     di, 64000
    jne     sky
    mov     dword ptr [bp+12], 0

; Advance the clock and slowly roll the disk. Reset the random seed for persistent particles.
demo_frame:
    add     dword ptr [bp+12], 3
    fild    dword ptr [bp+12]
    fidiv   word ptr [demo_period]
    fcos
    fimul   word ptr [amplitude]
    fistp   word ptr [bp+10]
    mov     si, 123
    mov     cx, 5900

; Bias radii toward the inner edge. Phase = time/r + arm offset + jitter - r/16.
particle:
    call    demo_rand
    mov     al, dh
    mul     al
    shr     ax, 9
    add     ax, 46
    mov     [bp], ax
    call    demo_rand
    mov     bx, dx
    shr     bx, 12
    and     dx, 3
    imul    dx, dx, 25
    add     dx, bx
    sub     dx, ax
    mov     [bp+2], dx
    fild    dword ptr [bp+12]
    fidiv   word ptr [bp]
    fild    word ptr [bp+2]
    fidiv   word ptr [demo_scale]
    faddp   st(1), st
    fsincos
    fimul   word ptr [bp]
    fistp   word ptr [bp+2]
    fld     st(0)
    fimul   word ptr [bp]
    fistp   word ptr [bp+4]
    cmp     word ptr [bp+4], 0
    jge     short front
    fld     st(0)
    fmul    st, st(0)
    fmulp   st(1), st
    fimul   word ptr [arch]
    jmp     short project

; The near side crosses the shadow. The far side above uses a cubic arch to mimic lensing.
front:
    fimul   word ptr [lip]

; Add depth, roll and thickness, then accumulate demo_light with a brightness cap.
project:
    fistp   word ptr [bp+8]
    mov     ax, [bp+4]
    sar     ax, 3
    add     ax, [bp+8]
    mov     bx, [bp+2]
    mov     dx, bx
    imul    dx, word ptr [bp+10]
    sar     dx, 9
    sub     ax, dx
    call    demo_rand
    sar     dx, 14
    add     ax, dx
    imul    ax, ax, 320
    lea     di, [bx+160]
    cmp     di, 320
    jae     short demo_skip
    add     di, ax
    add     di, 32000
    cmp     byte ptr es:[di], 109
    ja      short demo_skip
    add     byte ptr es:[di], 16
demo_skip:
    dec     cx
    jnz     particle
    mov     dx, 03dah

; Wait for retrace, then copy 64000 bytes to VGA.
demo_sync:
    in      al, dx
    test    al, 8
    jz      demo_sync
    push    ds
    push    es
    pop     ds
    push    0a000h
    pop     es
    xor     si, si
    xor     di, di
    mov     cx, 16000
    rep     movsd
    push    ds
    pop     es
    xor     di, di

; Diffuse and fade the trails while retaining the sky as a minimum intensity.
blur:
    movzx   ax, byte ptr [di-320]
    movzx   bx, byte ptr [di+320]
    add     ax, bx
    mov     bl, [di-1]
    add     ax, bx
    mov     bl, [di+1]
    add     ax, bx
    shr     ax, 2
    sub     al, 2
    jb      short demo_base
    cmp     al, fs:[di]
    ja      short paint
demo_base:
    mov     al, fs:[di]
paint:
    stosb
    cmp     di, 64000
    jne     blur
    pop     ds
    in      al, 060h
    dec     al
    jnz     demo_frame
    mov     ax, 0003h
    int     10h
    ret

; 16-bit linear congruential generator. SI holds the seed, DX returns the sample.
demo_rand:
    imul    si, si, 25173
    add     si, 13849
    mov     dx, si
    ret
amplitude dw 128
demo_period dw 210
demo_scale dw 16
arch dw 36
lip dw 16
colors label byte
    db      0, 1, 0, 0, 0, 1
    db      32, 1, 0, 1, 32, 0
    db      63, 0, 32, 1, 32, 0
    db      63, 0, 63, 0, 32, 1

end start
