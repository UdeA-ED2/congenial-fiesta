.global _start
_start:
    lui   t0, 0xFF200          # base periféricos
    li    s11, 0x300           # buffer línea 1 (5 palabras = 20 chars)
    li    s0, 0                # cursor 0..19

    # Inicializar buffer con espacios (0x20)
    li    t1, 0x20202020
    sw    t1, 0(s11)
    sw    t1, 4(s11)
    sw    t1, 8(s11)
    sw    t1, 12(s11)
    sw    t1, 16(s11)

# ---------- Esperar tecla ----------
esperar:
    lw    t1, 128(t0)          # FLAG (bit4) + tecla (bits3:0)
    andi  t4, t1, 0x10
    beq   t4, zero, esperar    # espera FLAG=1
    andi  t2, t1, 0xF          # código de tecla

    li    t3, 14
    beq   t2, t3, handle_E     # tecla E -> clear
    li    t3, 15
    beq   t2, t3, handle_F     # tecla F -> copiar

    # Convertir código a ASCII
    li    t3, 10
    blt   t2, t3, es_numero
    addi  t2, t2, 55           # 10..15 -> 'A'..'F'
    j     escribir
es_numero:
    addi  t2, t2, 48           # 0..9 -> '0'..'9'

# ---------- Insertar ASCII en línea 1 ----------
escribir:
    srli  t3, s0, 2            # índice de palabra 0..4
    andi  t4, s0, 3            # offset de byte 0..3
    slli  t5, t3, 2
    add   s1, s11, t5          # dirección en buffer
    lw    s2, 0(s1)            # palabra actual

    beq   t4, zero, sh24
    li    t5, 1
    beq   t4, t5, sh16
    li    t5, 2
    beq   t4, t5, sh8
    # offset 3 (byte bajo)
    li    t5, 0xFFFFFF00
    and   s2, s2, t5
    or    s2, s2, t2
    j     rmw_done
sh24:
    slli  t2, t2, 24
    li    t5, 0x00FFFFFF
    and   s2, s2, t5
    or    s2, s2, t2
    j     rmw_done
sh16:
    slli  t2, t2, 16
    li    t5, 0xFF00FFFF
    and   s2, s2, t5
    or    s2, s2, t2
    j     rmw_done
sh8:
    slli  t2, t2, 8
    li    t5, 0xFFFF00FF
    and   s2, s2, t5
    or    s2, s2, t2
rmw_done:
    sw    s2, 0(s1)            # actualizar buffer

    # Escribir palabra actualizada en LCD línea 1 (0xC0 + idx*4)
    slli  t5, t3, 2
    li    t6, 0xC0
    add   s1, t0, t6
    add   s1, s1, t5
wait_busy_w:
    lw    t6, 0x110(t0)
    beq   t6, x0, busy_ok_w
    j     wait_busy_w
busy_ok_w:
    sw    s2, 0(s1)

    # cursor = (cursor + 1) % 20
    addi  s0, s0, 1
    li    t5, 20
    blt   s0, t5, no_wrap_w
    li    s0, 0
no_wrap_w:
    j     wait_release

# ---------- E: clear pantalla ----------
handle_E:
    li    t1, 0x20202020
    sw    t1, 0(s11)
    sw    t1, 4(s11)
    sw    t1, 8(s11)
    sw    t1, 12(s11)
    sw    t1, 16(s11)

    li    s1, 0xC0             # línea 1
    add   s1, t0, s1
    li    t3, 0
clear_l1:
    li    t5, 5
    beq   t3, t5, clear_l2_start
wait_busy_E1:
    lw    t6, 0x110(t0)
    beq   t6, x0, busy_ok_E1
    j     wait_busy_E1
busy_ok_E1:
    sw    t1, 0(s1)
    addi  s1, s1, 4
    addi  t3, t3, 1
    j     clear_l1

clear_l2_start:
    li    s1, 0xD4             # línea 2
    add   s1, t0, s1
    li    t3, 0
clear_l2:
    li    t5, 5
    beq   t3, t5, clear_done
wait_busy_E2:
    lw    t6, 0x110(t0)
    beq   t6, x0, busy_ok_E2
    j     wait_busy_E2
busy_ok_E2:
    sw    t1, 0(s1)
    addi  s1, s1, 4
    addi  t3, t3, 1
    j     clear_l2

clear_done:
    li    s0, 0                # reset cursor
    j     wait_release

# ---------- F: copiar línea 1 -> línea 2 ----------
handle_F:
    li    s1, 0xD4             # destino línea 2
    add   s1, t0, s1
    li    t3, 0
copy_loop:
    li    t5, 5
    beq   t3, t5, copy_done
    slli  t4, t3, 2
    add   t4, s11, t4          # origen buffer
    lw    t6, 0(t4)
wait_busy_F:
    lw    t5, 0x110(t0)
    beq   t5, x0, busy_ok_F
    j     wait_busy_F
busy_ok_F:
    sw    t6, 0(s1)
    addi  s1, s1, 4
    addi  t3, t3, 1
    j     copy_loop
copy_done:
    j     wait_release

# ---------- Esperar liberación ----------
wait_release:
    lw    t1, 128(t0)
    andi  t3, t1, 0x10
    bne   t3, zero, wait_release
    j     esperar
