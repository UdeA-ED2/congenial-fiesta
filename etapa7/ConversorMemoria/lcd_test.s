.global _start
_start:
    lui   t0, 0xFF200

    # --- Esperar a que el LCD termine de inicializar ---
w0:
    lw    t2, 0x110(t0)        # lcd_busy @ 0xFF200110
    beq   t2, x0, ready        # si busy==0, listo
    jal   x0, w0               # si no, repetir
ready:

    # ---------- Línea 1: "HOLA" ----------
    li    t1, 0x484F4C41
    sw    t1, 0xC0(t0)
    1:
      lw    t2, 0x110(t0)        # lcd_busy @ 0xFF200110
      beq   t2, x0, ready        # si busy==0, listo
      jal   x0, 1b               # si no, repetir

    # ---------- Línea 2: "MUND" ----------
    li    t1, 0x4D554E44
    sw    t1, 0xD4(t0)
    1:
      lw    t2, 0x110(t0)        # lcd_busy @ 0xFF200110
      beq   t2, x0, ready        # si busy==0, listo
      jal   x0, 1b               # si no, repetir


    # ---------- Línea 3: "PRUE" ----------
    li    t1, 0x50525545
    sw    t1, 0xE8(t0)
    1:
      lw    t2, 0x110(t0)        # lcd_busy @ 0xFF200110
      beq   t2, x0, ready        # si busy==0, listo
      jal   x0, 1b               # si no, repetir


    # ---------- Línea 4: "FUNC" ----------
    li    t1, 0x46554E43
    sw    t1, 0xFC(t0)
    1:
      lw    t2, 0x110(t0)        # lcd_busy @ 0xFF200110
      beq   t2, x0, ready        # si busy==0, listo
      jal   x0, 1b               # si no, repetir


    # ---------- LEDs: patrón 01_0101_0101 ----------
    li    t2, 0x155
    sw    t2, 0x000(t0)

done:
    jal   x0, done
