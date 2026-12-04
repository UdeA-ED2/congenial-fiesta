.global _start
.text

_start:
main:
    lui  sp, 0x1
    la   s0, buffer_in
    add  s1, zero, s0           # s1 = puntero de escritura en buffer_in
    la   t0, buffer_out
    sw   zero, 0(t0)

    # Inicializar flags
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    la   t0, ultimo_fue_operador
    sw   zero, 0(t0)

    # Inicializar buffer sombra LCD línea 1 con espacios
    la   s11, lcd_line1_buf
    li   t1, 0x20202020
    sw   t1, 0(s11)
    sw   t1, 4(s11)
    sw   t1, 8(s11)
    sw   t1, 12(s11)
    sw   t1, 16(s11)
    li   s10, 0                 # cursor LCD 0..19

#=============================================================================
# Loop principal: esperar tecla
#=============================================================================
esperar:
    lui  t0, 0xFF200
    lw   t1, 128(t0)            # 0xFF200080: FLAG (bit 4) + tecla (bits 3:0)
    andi t4, t1, 0x10
    beq  t4, zero, esperar
    andi t2, t1, 0xF

    li   t3, 0xA
    beq  t2, t3, handle_A       # A = '+'
    li   t3, 0xB
    beq  t2, t3, handle_B       # B = '-'
    li   t3, 0xC
    beq  t2, t3, handle_C       # C = '*'
    li   t3, 0xD
    beq  t2, t3, handle_D       # D = '/'
    li   t3, 0xE
    beq  t2, t3, handle_E       # E = '.'
    li   t3, 0xF
    beq  t2, t3, handle_F       # F = '='

    li   t3, 10
    bge  t2, t3, esperar
    j    handle_digito

#=============================================================================
# Manejo de teclas
#=============================================================================
handle_digito:
    la   t0, ultimo_fue_operador
    sw   zero, 0(t0)
    addi t2, t2, 48
    j    escribir_lcd

handle_A:
    la   t0, ultimo_fue_operador
    lw   t1, 0(t0)
    bne  t1, zero, esperar
    li   t1, 1
    sw   t1, 0(t0)
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    li   t2, 0x2B               # '+'
    j    escribir_lcd

handle_B:
    la   t0, ultimo_fue_operador
    lw   t1, 0(t0)
    bne  t1, zero, esperar
    li   t1, 1
    sw   t1, 0(t0)
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    li   t2, 0x2D               # '-'
    j    escribir_lcd

handle_C:
    la   t0, ultimo_fue_operador
    lw   t1, 0(t0)
    bne  t1, zero, esperar
    li   t1, 1
    sw   t1, 0(t0)
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    li   t2, 0x2A               # '*'
    j    escribir_lcd

handle_D:
    la   t0, ultimo_fue_operador
    lw   t1, 0(t0)
    bne  t1, zero, esperar
    li   t1, 1
    sw   t1, 0(t0)
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    li   t2, 0x2F               # '/'
    j    escribir_lcd

# E = punto decimal (sin hold)
handle_E:
    la   t0, ya_hay_punto
    lw   t1, 0(t0)
    bne  t1, zero, wait_release

    la   t0, ultimo_fue_operador
    sw   zero, 0(t0)

    li   t1, 1
    la   t0, ya_hay_punto
    sw   t1, 0(t0)

    li   t2, 0x2E               # '.'
    j    escribir_lcd

# F = calcular '=' (sin hold)
handle_F:
    jal  do_calcular_lcd
    j    wait_release

#=============================================================================
# Escribir carácter en buffer_in y LCD línea 1 (0xFF2000C0)
#=============================================================================
escribir_lcd:
    sw   t2, 0(s1)
    addi s1, s1, 4
    sw   zero, 0(s1)

    srli t3, s10, 2
    andi t4, s10, 3
    slli t5, t3, 2
    add  s2, s11, t5
    lw   s3, 0(s2)

    beq  t4, zero, sh24_lcd
    li   t5, 1
    beq  t4, t5, sh16_lcd
    li   t5, 2
    beq  t4, t5, sh8_lcd
    li   t5, 0xFFFFFF00
    and  s3, s3, t5
    or   s3, s3, t2
    j    rmw_done_lcd
sh24_lcd:
    slli t2, t2, 24
    li   t5, 0x00FFFFFF
    and  s3, s3, t5
    or   s3, s3, t2
    j    rmw_done_lcd
sh16_lcd:
    slli t2, t2, 16
    li   t5, 0xFF00FFFF
    and  s3, s3, t5
    or   s3, s3, t2
    j    rmw_done_lcd
sh8_lcd:
    slli t2, t2, 8
    li   t5, 0xFFFF00FF
    and  s3, s3, t5
    or   s3, s3, t2
rmw_done_lcd:
    sw   s3, 0(s2)

    lui  t0, 0xFF200
    slli t5, t3, 2
    addi s2, t0, 0xC0
    add  s2, s2, t5
wait_busy_w_lcd:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_w_lcd
    sw   s3, 0(s2)

    addi s10, s10, 1
    li   t5, 20
    blt  s10, t5, no_wrap_w_lcd
    li   s10, 0
no_wrap_w_lcd:
    j    wait_release

#=============================================================================
# CALCULAR: parsear y mostrar resultado en LCD línea 2 (0xFF2000D4)
#=============================================================================
do_calcular_lcd:
    addi sp, sp, -4
    sw   ra, 0(sp)

    sw   zero, 0(s1)
    la   a0, buffer_in
    lw   t0, 0(a0)
    beq  t0, zero, calc_fin_lcd

    la   t0, parse_status
    sw   zero, 0(t0)

    jal  parse_expr

    la   t0, parse_status
    lw   t1, 0(t0)
    li   t2, 1
    beq  t1, t2, calc_inf_lcd
    li   t2, 2
    beq  t1, t2, calc_error_lcd

    la   a1, bcd_out
    jal  float2Bcd

    la   a0, bcd_out
    la   a1, buffer_out
    jal  bcd2Ascii

    jal  mostrar_resultado_lcd
    j    calc_fin_lcd

calc_inf_lcd:
    lui  t0, 0xFF200
    addi s2, t0, 0xD4
    li   t1, 0x696E6620          # "inf "
wait_busy_inf1:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_inf1
    sw   t1, 0(s2)

    li   t1, 0x20202020
    addi s2, s2, 4
    li   t3, 1
clear_inf_rest:
    li   t5, 5
    beq  t3, t5, calc_fin_lcd
wait_busy_inf_r:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_inf_r
    sw   t1, 0(s2)
    addi s2, s2, 4
    addi t3, t3, 1
    j    clear_inf_rest

calc_error_lcd:
    lui  t0, 0xFF200
    addi s2, t0, 0xD4
wait_busy_err1:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_err1
    li   t1, 0x6572726F          # "erro"
    sw   t1, 0(s2)

    addi s2, s2, 4
wait_busy_err2:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_err2
    li   t1, 0x72202020          # "r   "
    sw   t1, 0(s2)

    li   t1, 0x20202020
    addi s2, s2, 4
    li   t3, 2
clear_err_rest:
    li   t5, 5
    beq  t3, t5, calc_fin_lcd
wait_busy_err_r:
    lw   t6, 0x110(t0)
    bne  t6, zero, wait_busy_err_r
    sw   t1, 0(s2)
    addi s2, s2, 4
    addi t3, t3, 1
    j    clear_err_rest

calc_fin_lcd:
    add  s1, zero, s0
    sw   zero, 0(s0)
    la   t0, ya_hay_punto
    sw   zero, 0(t0)
    la   t0, ultimo_fue_operador
    sw   zero, 0(t0)

    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

#=============================================================================
# Empaquetar buffer_out en LCD línea 2 (20 chars)
#=============================================================================
mostrar_resultado_lcd:
    lui  t0, 0xFF200
    addi s2, t0, 0xD4
    la   t2, buffer_out
    li   t3, 0

mres_word_loop:
    li   t5, 5
    beq  t3, t5, mres_done

    li   t4, 0
    li   s3, 0x20202020

mres_byte_loop:
    li   t5, 4
    beq  t4, t5, mres_write_word

    lw   t6, 0(t2)
    beq  t6, zero, mres_pad_spaces
    andi t6, t6, 0xFF
    addi t2, t2, 4
    j    mres_insert

mres_pad_spaces:
    li   t6, 0x20

mres_insert:
    beq  t4, zero, mres_sh24
    li   t5, 1
    beq  t4, t5, mres_sh16
    li   t5, 2
    beq  t4, t5, mres_sh8
    li   t5, 0xFFFFFF00
    and  s3, s3, t5
    or   s3, s3, t6
    j    mres_next_byte
mres_sh24:
    slli t6, t6, 24
    li   t5, 0x00FFFFFF
    and  s3, s3, t5
    or   s3, s3, t6
    j    mres_next_byte
mres_sh16:
    slli t6, t6, 16
    li   t5, 0xFF00FFFF
    and  s3, s3, t5
    or   s3, s3, t6
    j    mres_next_byte
mres_sh8:
    slli t6, t6, 8
    li   t5, 0xFFFF00FF
    and  s3, s3, t5
    or   s3, s3, t6

mres_next_byte:
    addi t4, t4, 1
    j    mres_byte_loop

mres_write_word:
wait_busy_mostrar:
    lw   t5, 0x110(t0)
    bne  t5, zero, wait_busy_mostrar
    sw   s3, 0(s2)
    addi s2, s2, 4
    addi t3, t3, 1
    j    mres_word_loop

mres_done:
    ret

wait_release:
    lui  t0, 0xFF200
    lw   t1, 128(t0)
    andi t3, t1, 0x10
    bne  t3, zero, wait_release
    j    esperar

#=============================================================================
# PARSER
#=============================================================================
parse_expr:
    addi sp, sp, -8
    sw   ra, 0(sp)
    la   t0, parse_ptr
    sw   a0, 0(t0)
    jal  parse_term

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pe_error

    fmv.x.w t0, fa0
    sw   t0, 4(sp)

pe_loop:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    lw   t1, 0(a0)
    andi t1, t1, 0xFF

    beq  t1, zero, pe_end

    li   t2, 0x2B
    beq  t1, t2, pe_op_add
    li   t2, 0x2D
    beq  t1, t2, pe_op_sub

    li   t1, 2
    la   t0, parse_status
    sw   t1, 0(t0)
    j    pe_error

pe_op_add:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    addi a0, a0, 4
    sw   a0, 0(t1)
    jal  parse_term

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pe_error

    lw   t0, 4(sp)
    fmv.w.x ft0, t0
    fadd.s ft0, ft0, fa0

    fmv.x.w t0, ft0
    slli t0, t0, 1
    srli t0, t0, 1
    lui  t1, 0x4F000
    bge  t0, t1, pe_ovf_err

    fmv.x.w t0, ft0
    sw   t0, 4(sp)
    j    pe_loop

pe_op_sub:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    addi a0, a0, 4
    sw   a0, 0(t1)
    jal  parse_term

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pe_error

    lw   t0, 4(sp)
    fmv.w.x ft0, t0
    fsub.s ft0, ft0, fa0

    fmv.x.w t0, ft0
    slli t0, t0, 1
    srli t0, t0, 1
    lui  t1, 0x4F000
    bge  t0, t1, pe_ovf_err

    fmv.x.w t0, ft0
    sw   t0, 4(sp)
    j    pe_loop

pe_ovf_err:
    li   t1, 1
    la   t0, parse_status
    sw   t1, 0(t0)

pe_error:
    lw   ra, 0(sp)
    addi sp, sp, 8
    jr   ra

pe_end:
    lw   t0, 4(sp)
    fmv.w.x fa0, t0
    lw   ra, 0(sp)
    addi sp, sp, 8
    jr   ra

parse_term:
    addi sp, sp, -8
    sw   ra, 0(sp)
    jal  parse_num

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pt_error

    fmv.x.w t0, fa0
    sw   t0, 4(sp)

pt_loop:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    lw   t1, 0(a0)
    andi t1, t1, 0xFF

    beq  t1, zero, pt_end

    li   t2, 0x2A
    beq  t1, t2, pt_op_mul
    li   t2, 0x2F
    beq  t1, t2, pt_op_div

    # li   t1, 2
    # la   t0, parse_status
    # sw   t1, 0(t0)
    # j    pt_error
    j    pt_end

pt_op_mul:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    addi a0, a0, 4
    sw   a0, 0(t1)
    jal  parse_num

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pt_error

    lw   t0, 4(sp)
    fmv.w.x ft0, t0
    fmul.s ft0, ft0, fa0

    fmv.x.w t0, ft0
    slli t0, t0, 1
    srli t0, t0, 1
    lui  t1, 0x4F000
    bge  t0, t1, pt_ovf_err

    fmv.x.w t0, ft0
    sw   t0, 4(sp)
    j    pt_loop

pt_op_div:
    la   t1, parse_ptr
    lw   a0, 0(t1)
    addi a0, a0, 4
    sw   a0, 0(t1)
    jal  parse_num

    la   t1, parse_status
    lw   t1, 0(t1)
    bne  t1, zero, pt_error

    fmv.x.w t1, fa0
    beq  t1, zero, pt_div_zero

    lw   t0, 4(sp)
    fmv.w.x ft0, t0
    fdiv.s ft0, ft0, fa0

    fmv.x.w t0, ft0
    slli t0, t0, 1
    srli t0, t0, 1
    lui  t1, 0x4F000
    bge  t0, t1, pt_ovf_err

    fmv.x.w t0, ft0
    sw   t0, 4(sp)
    j    pt_loop

pt_ovf_err:
    li   t1, 1
    la   t0, parse_status
    sw   t1, 0(t0)

pt_error:
    lw   ra, 0(sp)
    addi sp, sp, 8
    jr   ra

pt_div_zero:
    li   t1, 2
    la   t0, parse_status
    sw   t1, 0(t0)
    lw   ra, 0(sp)
    addi sp, sp, 8
    jr   ra

pt_end:
    lw   t0, 4(sp)
    fmv.w.x fa0, t0
    lw   ra, 0(sp)
    addi sp, sp, 8
    jr   ra

parse_num:
    la   t0, parse_ptr
    lw   a0, 0(t0)

pn_skip:
    lw   t1, 0(a0)
    andi t1, t1, 0xFF
    li   t2, 0x20
    bne  t1, t2, pn_sign
    addi a0, a0, 4
    j    pn_skip

pn_sign:
    li   t3, 0
    li   t2, 0x2B
    beq  t1, t2, pn_plus_unario
    li   t2, 0x2D
    beq  t1, t2, pn_minus
    j    pn_nosign

pn_plus_unario:
    addi a0, a0, 4
    lw   t1, 0(a0)
    andi t1, t1, 0xFF
    j    pn_nosign

pn_minus:
    li   t3, 1
    addi a0, a0, 4
    lw   t1, 0(a0)
    andi t1, t1, 0xFF

pn_nosign:
    li   t2, 48
    blt  t1, t2, pn_check_punto
    li   t2, 57
    blt  t2, t1, pn_check_punto
    j    pn_int_start

pn_check_punto:
    li   t2, 0x2E
    bne  t1, t2, pn_error_num
    li   t4, 0
    j    pn_frac_start

pn_int_start:
    li   t4, 0
pn_int_loop:
    lw   t1, 0(a0)
    andi t1, t1, 0xFF
    li   t2, 48
    blt  t1, t2, pn_int_done
    li   t2, 57
    blt  t2, t1, pn_int_done

    addi t2, t1, -48
    li   t5, 214748364
    blt  t5, t4, pn_overflow
    bne  t5, t4, pn_int_build
    li   t5, 7
    blt  t5, t2, pn_overflow

pn_int_build:
    add  t5, t4, t4
    add  t6, t5, t5
    add  t6, t6, t6
    add  t4, t6, t5
    add  t4, t4, t2
    addi a0, a0, 4
    j    pn_int_loop

pn_overflow:
    li   t5, 1
    la   t6, parse_status
    sw   t5, 0(t6)
    jr   ra

pn_int_done:
    fcvt.s.w fa0, t4

    lw   t1, 0(a0)
    andi t1, t1, 0xFF
    li   t2, 0x2E
    bne  t1, t2, pn_sign_apply

pn_frac_start:
    fcvt.s.w fa0, t4
    addi a0, a0, 4
    li   t4, 0
    li   t5, 0

pn_frac_loop:
    lw   t1, 0(a0)
    andi t1, t1, 0xFF
    li   t2, 48
    blt  t1, t2, pn_frac_done
    li   t2, 57
    blt  t2, t1, pn_frac_done

    add  t2, t4, t4
    add  t6, t2, t2
    add  t6, t6, t6
    add  t4, t6, t2
    addi t2, t1, -48
    add  t4, t4, t2
    addi a0, a0, 4
    addi t5, t5, 1
    j    pn_frac_loop

pn_frac_done:
    fcvt.s.w ft0, t4
    li   t4, 1
    add  t6, zero, t5

pn_pow_loop:
    beq  t6, zero, pn_pow_done
    add  t2, t4, t4
    add  t1, t2, t2
    add  t1, t1, t1
    add  t4, t1, t2
    addi t6, t6, -1
    j    pn_pow_loop

pn_pow_done:
    fcvt.s.w ft1, t4
    fdiv.s ft0, ft0, ft1
    fadd.s fa0, fa0, ft0

pn_sign_apply:
    beq  t3, zero, pn_save
    lui  t0, 0x80000
    fmv.x.w t1, fa0
    xor  t1, t1, t0
    fmv.w.x fa0, t1

pn_save:
    la   t0, parse_ptr
    sw   a0, 0(t0)
    jr   ra

pn_error_num:
    li   t1, 2
    la   t0, parse_status
    sw   t1, 0(t0)
    jr   ra

#=============================================================================
# CONVERSIONES
#=============================================================================
float2Bcd:
    addi sp, sp, -12
    sw   ra, 0(sp)
    sw   a1, 4(sp)
    sw   s0, 8(sp)

    fmv.x.w t0, fa0
    li   t2, 0x2D
    blt  t0, zero, 1f
    li   t2, 0x2B
1:
    sw   t2, 0(a1)

    lui  t1, 0x80000
    addi t1, t1, -1
    and  t0, t0, t1
    fmv.w.x fa0, t0

    fcvt.w.s t3, fa0, rtz
    add  s0, zero, t3
    lw   a1, 4(sp)
    addi a0, a1, 4
    add  a1, zero, s0
    addi a2, zero, 10
    jal  ra, bin2Bcd

    lw   a1, 4(sp)
    li   t0, 0x2E
    sw   t0, 44(a1)

    fcvt.s.w ft0, s0
    fsub.s ft1, fa0, ft0
    la   t0, const_100
    lw   t1, 0(t0)
    fmv.w.x ft2, t1
    fmul.s ft3, ft1, ft2
    fcvt.w.s t6, ft3, rtz
    lw   a1, 4(sp)
    addi a0, a1, 48
    add  a1, zero, t6
    addi a2, zero, 5
    jal  ra, bin2Bcd

    lw   a1, 4(sp)
    addi t0, zero, 0x20
    sw   t0, 68(a1)

    lw   ra, 0(sp)
    lw   s0, 8(sp)
    addi sp, sp, 12
    jr   ra

bin2Bcd:
    lui  t3, %hi(DIVISOR)
    addi t3, t3, %lo(DIVISOR)
    li   t6, 5
    bne  a2, t6, bcd_div_ok
    addi t3, t3, 20
bcd_div_ok:
    add  t0, a2, zero
    lui  t4, 0x80000

bcd_loop:
    beq  t0, zero, bcd_done
    add  t1, zero, zero
    lw   t2, 0(t3)

bcd_sub_loop:
    xor  t5, a1, t4
    xor  t6, t2, t4
    blt  t5, t6, bcd_store
    addi t1, t1, 1
    sub  a1, a1, t2
    j    bcd_sub_loop

bcd_store:
    sw   t1, 0(a0)
    addi a0, a0, 4
    addi t3, t3, 4
    addi t0, t0, -1
    j    bcd_loop

bcd_done:
    jr   ra

bcd2Ascii:
    add  t0, a0, zero
    add  t1, a1, zero

    lw   t2, 0(t0)
    sw   t2, 0(t1)
    addi t0, t0, 4
    addi t1, t1, 4

    li   t3, 0
    li   t4, 10

bcd_ascii_int_loop:
    beq  t4, zero, bcd_ascii_int_done
    lw   t2, 0(t0)
    bne  t2, zero, bcd_ascii_print_digit
    beq  t3, zero, bcd_ascii_skip

bcd_ascii_print_digit:
    li   t3, 1
    addi t2, t2, 48
    sw   t2, 0(t1)
    addi t1, t1, 4

bcd_ascii_skip:
    addi t0, t0, 4
    addi t4, t4, -1
    j    bcd_ascii_int_loop

bcd_ascii_int_done:
    bne  t3, zero, bcd_ascii_dot
    li   t2, 0x30
    sw   t2, 0(t1)
    addi t1, t1, 4

bcd_ascii_dot:
    lw   t2, 0(t0)
    sw   t2, 0(t1)
    addi t0, t0, 4
    addi t1, t1, 4

    li   t4, 5

bcd_ascii_frac_loop:
    beq  t4, zero, bcd_ascii_done
    lw   t2, 0(t0)
    addi t2, t2, 48
    sw   t2, 0(t1)
    addi t0, t0, 4
    addi t1, t1, 4
    addi t4, t4, -1
    j    bcd_ascii_frac_loop

bcd_ascii_done:
    sw   zero, 0(t1)
    jr   ra

#=============================================================================
# Datos
#=============================================================================
.data
buffer_in:              .space 1024
buffer_out:             .space 1024
bcd_out:                .space 84
lcd_line1_buf:          .space 24
parse_ptr:              .word 0
parse_status:           .word 0
ya_hay_punto:           .word 0
ultimo_fue_operador:    .word 0
DIVISOR:
    .word 1000000000, 100000000, 10000000, 1000000, 100000
    .word 10000, 1000, 100, 10, 1
const_100:              .float 100000
const_max:              .float 2147483647.0
