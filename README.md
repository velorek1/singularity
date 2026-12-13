# Singularity

**A black hole in 512 bytes of 16-bit x86 assembly.** A DOS sizecoding intro for the 80286 and VGA, with no maths coprocessor required.

![DOSBox frame showing a white-hot accretion disk bending around a dark centre against a purple starfield](286.png)

A single frame in VGA mode 13h takes **64,000 bytes**. The entire 286 executable fits into the space occupied by **1.6 scanlines**. That includes the stars, the glow, the motion of 5,900 particles and the code that gets you back to DOS.

## Run it in DOSBox

Mount the directory containing the files as drive `C:`. At the DOSBox prompt, run

```dos
C:
COPY SING286.BIN SING286.COM
CYCLES MAX
SING286.COM
```

Press **Esc** to return to text mode. The `.BIN` files are raw DOS `.COM` programs. Copying one under a new extension keeps the original intact. The PNG is only for this README.

## Two takes on the same black hole

| Target | TASM source | Binary | Size |
| --- | --- | --- | ---: |
| 286, integer arithmetic | [SING286.ASM](SING286.ASM) | [SING286.BIN](SING286.BIN) | 512 bytes |
| 386 with 387-compatible floating point | [SINGULAR.ASM](SINGULAR.ASM) | [SINGULAR.BIN](SINGULAR.BIN) | 503 bytes |

The first version used `FSINCOS`, `FCOS` and `FSQRT`. Then came the question that made this project interesting. Could we take away the 386 instructions **and** the floating-point unit, keep the effect and do it all with just nine bytes to spare?

## How the 286 version works

### Where do you keep 5,900 particles?

You don't. At the start of every frame, the program resets the pseudo-random number generator to the same seed.

```asm
    mov     si, 123
    mov     cx, 5900
```

Each pass produces the same sequence of radii and starting angles. A frame counter advances each particle along its orbit, with the inner particles moving faster. The disk turns without storing a single particle between frames.

### A quarter turn in one instruction

At startup, the program builds a 256-entry sine approximation from two parabolic arcs. One full turn fits in an unsigned byte. Once the program has read the sine, it gets the cosine from the same table.

```asm
    add     bl, 64
    mov     al, [bx+500h]
```

Adding 64 advances the angle by a quarter turn. When `BL` overflows, the angle wraps around for free.

### Bending the light

The near side of the disk passes across the shadow. On the far side, a cubic curve lifts the particles into an arch. It's a visual shortcut for gravitational lensing. A separate brightness calculation draws the narrow ring around the shadow.

After each frame, the program averages neighbouring pixels and dims the result slightly. The fixed starfield sets a lower brightness limit, so the trails fade and the stars stay put.

## Build from source

Tested with **Borland Turbo Assembler 3.1** and **Turbo Link 5.1**. With both tools on your DOS path, run

```dos
TASM SING286.ASM
TLINK /t SING286.OBJ
```

For the 386 version, substitute `SINGULAR` for `SING286`. The original [GNU assembler source](singular.s) is also included. The two assemblers use different encodings for some equivalent instructions, so their 503-byte outputs differ at the byte level.

## Hardware notes

Both versions use VGA mode 13h (320 × 200, 256 colours) and assume the 64 KiB segments at `8000h` and `9000h` are free for the background and drawing buffers. Use DOSBox or a clean DOS environment with 640 KiB of conventional memory.

The 286 build assembled with `.286` enabled and ran in DOSBox. Performance on a physical 286 remains unverified. If you try it on vintage hardware, please share your CPU, clock speed, VGA card and how smoothly it runs.

---

Created by [Raúl (velorek1)](https://github.com/velorek1) in collaboration with ChatGPT.
