# SINGULAR | 503-byte DOS intro | GNU assembler, 386 + x87
# as --32 singular.s -o singular.o
# ld -m elf_i386 -Ttext 0x100 --oformat binary singular.o -o SINGULAR.BIN

.intel_syntax noprefix
.code16
.global _start

# Mode 13h, 320x200. Interrupt numbers below are decimal.
_start:
    mov ax,19
    int 16
    fninit
    cld
    mov dx,0x3c8
    xor ax,ax
    out dx,al
    inc dx
    mov si,offset colors
    mov cx,4

# Four 32-entry ramps. Each component stores its starting value and step.
pal:
    mov bx,32
next:
    push si
.rept 3
    lodsb
    out dx,al
    add al,[si]
    mov [si-1],al
    inc si
.endr
    pop si
    dec bx
    jnz next
    add si,6
    loop pal
    push 0x8000
    pop fs
    push 0x9000
    pop es
    mov bp,0x400
    xor di,di

# FS holds the fixed sky, ES the accumulation buffer. Correct for 4:3 pixels.
sky:
    mov ax,di
    xor dx,dx
    mov bx,320
    div bx
    sub ax,100
    imul ax,ax,19
    sar ax,4
    sub dx,160
    imul ax,ax
    imul dx,dx
    add ax,dx
    movzx eax,ax
    mov [bp],eax
    fild dword ptr [bp]
    fsqrt
    fistp word ptr [bp]
    mov bx,[bp]
    sub bx,34
    jns outside
    neg bx
    shl bx,2

# Intensity falls off faster inside the photon ring.
outside:
    add bx,4
    mov ax,480
    xor dx,dx
    div bx
    sub al,3
    jns light
    xor ax,ax
light:
    cmp word ptr [bp],40
    jb nostar
    call rand
    test dx,0xff80
    jnz nostar
    add al,dl
    shr al,1
nostar:
mov fs:[di],al
    stosb
    cmp di,64000
    jne sky
    mov dword ptr [bp+12],0

# Advance the clock and slowly roll the disk. Reset the random seed for persistent particles.
frame:
    add dword ptr [bp+12],3
    fild dword ptr [bp+12]
    fidiv word ptr [period]
    fcos
    fimul word ptr [amplitude]
    fistp word ptr [bp+10]
    mov si,123
    mov cx,5900

# Bias radii toward the inner edge. Phase = time/r + arm offset + jitter - r/16.
particle:
    call rand
    mov al,dh
    mul al
    shr ax,9
    add ax,46
    mov [bp],ax
    call rand
    mov bx,dx
    shr bx,12
    and dx,3
    imul dx,dx,25
    add dx,bx
    sub dx,ax
    mov [bp+2],dx
    fild dword ptr [bp+12]
    fidiv word ptr [bp]
    fild word ptr [bp+2]
    fidiv word ptr [scale]
    faddp
    fsincos
    fimul word ptr [bp]
    fistp word ptr [bp+2]
    fld st(0)
    fimul word ptr [bp]
    fistp word ptr [bp+4]
    cmp word ptr [bp+4],0
    jge front
    fld st(0)
    fmul st,st
    fmulp
    fimul word ptr [arch]
    jmp project

# The near side crosses the shadow. The far side above uses a cubic arch to mimic lensing.
front:
    fimul word ptr [lip]

# Add depth, roll and thickness, then accumulate light with a brightness cap.
project:
    fistp word ptr [bp+8]
    mov ax,[bp+4]
    sar ax,3
    add ax,[bp+8]
    mov bx,[bp+2]
    mov dx,bx
    imul dx,[bp+10]
    sar dx,9
    sub ax,dx
    call rand
    sar dx,14
    add ax,dx
    imul ax,ax,320
    lea di,[bx+160]
    cmp di,320
    jae skip
    add di,ax
    add di,32000
cmp byte ptr es:[di],109
    ja skip
add byte ptr es:[di],16
skip:
    dec cx
    jnz particle
    mov dx,0x3da

# Wait for retrace, then copy 64000 bytes to VGA.
sync:
    in al,dx
    test al,8
    jz sync
    push ds
    push es
    pop ds
    push 0xa000
    pop es
    xor si,si
    xor di,di
    mov cx,16000
    rep movsd
    push ds
    pop es
    xor di,di

# Diffuse and fade the trails while retaining the sky as a minimum intensity.
blur:
    movzx ax,byte ptr [di-320]
    movzx bx,byte ptr [di+320]
    add ax,bx
    mov bl,[di-1]
    add ax,bx
    mov bl,[di+1]
    add ax,bx
    shr ax,2
    sub al,2
    jb base
cmp al,fs:[di]
    ja paint
base:
mov al,fs:[di]
paint:
    stosb
    cmp di,64000
    jne blur
    pop ds
    in al,0x60
    dec al
    jnz frame
    mov ax,3
    int 16
    ret

# 16-bit linear congruential generator. SI holds the seed, DX returns the sample.
rand:
    imul si,si,25173
    add si,13849
    mov dx,si
    ret
amplitude: .word 128
period: .word 210
scale: .word 16
arch: .word 36
lip: .word 16
colors:
.byte 0,1,0,0,0,1
.byte 32,1,0,1,32,0
.byte 63,0,32,1,32,0
.byte 63,0,63,0,32,1
