# ============================================================
#                         ARITHMETIC
# ============================================================
@ADD
@ADDI
@LUI
@LB
@LH
@LW
@LBU
@LHU
@SB
@SH
@SW
    TMP0
    IMMI TMP0                           # negate IMMI   | TMP0 - IMMI = 0 - mem[IMMI]
    NEXT RVPC                           # increment RISC-V pc
    TMP0 SRC1  END                      # SRC2 - -(TMP0)

@SUB
    NEXT RVPC                           # increment RISC-V pc
    IMMI SRC1  END

@AUIPC
    TMP0
    RVPC TMP0                           # -RVPC => TMP0
    NEXT RVPC                           # increment RISC-V pc
    TMP0 IMMI  END                      # IMMI - (-RVPC) = RVPC + IMMI

# ============================================================
#                         JUMPS
# ============================================================
@JAL
    TMP0
    TMP1
    SRC2                                # reset SRC2
    IMMI TMP0                           # negate IMMI
    RVPC TMP1                           # -pc => TMP1
    TMP0 RVPC                           # RVPC - -TMP0
    TMP1 SRC2                           # pc => SRC2
    NEXT SRC2  END                      # add link address +4

@JALR
    TMP1                                # reset TMP1
    SRC1 TMP1                           # -SRC1 => TMP1
    TMP1 IMMI                           # IMMI = IMMI + SRC1 = sum
    TMP3                                # reset TMP3
    IMMI TMP3                           # -sum => TMP3 (kept for target)
    TMP3 IMMI                           # IMMI = 2*sum (pre-shift one position)
    TMP2                                # reset TMP2
    NEXT RVPC                           # RVPC + 4 = link
    RVPC TMP2                           # -link => TMP2
    TMP0                                # reset TMP0
    WORD TMP0                           # TMP0 = -(XLEN-1)
    INCR TMP0                           # TMP0 = -(XLEN-2)
    INCR TMP0                           # TMP0 = -(XLEN-3): loop runs XLEN-2 times
    TMP1                                # reset TMP1 (loop temp)
jlr-loop:
    IMMI TMP1                           # -IMMI => TMP1
    TMP1 IMMI                           # IMMI = 2*IMMI
    TMP1                                # reset TMP1 (stays 0 on loop exit)
    INCR TMP0 jlr-loop                  # count shifts
    INCR IMMI jlr-set                   # u+1 <= 0 iff bit0(sum)=1; TMP1 stays 0
    RVPC                                # bit0 = 0: target = sum
    TMP3 RVPC                           # sum => RVPC
    TMP2 TMP1 END                       # link => TMP1, result = link
jlr-set:
    INCR TMP3                           # TMP3 = -sum + 1 = -target
    RVPC
    TMP3 RVPC                           # target => RVPC
    TMP2 TMP1 END                       # link => TMP1, result = link

# ============================================================
#                         BRANCHES
# ============================================================
@BEQ
beq:
    SRC2 SRC1 beq-le                    # SRC1 := r = SRC1 - SRC2; br if r <= 0 (exact)
    NEXT RVPC  END                      # r > 0: not equal -> next instruction
beq-le:
    TMP0                                # TMP0 = 0
    TMP0 SRC1 beq-nonpos                # br if truncated r <= 0
    NEXT RVPC  END                      # truncated r > 0: r wrapped, r < 0 -> no jump
beq-nonpos:
    SRC1 TMP0 beq-jump                  # TMP0 := -r; br if r >= 0, i.e. r == 0 (equal)
    NEXT RVPC  END                      # r < 0: not equal -> next instruction
beq-jump:
    IMMI TMP0                           # TMP0 = -IMMI (TMP0 is 0 on this path)
    TMP0 RVPC  END                      # pc + B_imm

@BNE
bne:
    SRC2 SRC1 bne-le                    # SRC1 := r = SRC1 - SRC2; br if r <= 0 (exact)
    TMP0                                # r > 0: not equal -> jump
    IMMI TMP0                           # TMP0 = -IMMI
    TMP0 RVPC  END                      # RVPC += IMMI
bne-le:                                 # exact r <= 0, SRC1 = truncated r
    TMP0                                # TMP0 = 0
    TMP0 SRC1 bne-nonpos                # br if truncated r <= 0 (TMP0 stays 0)
    IMMI TMP0                           # truncated r > 0: r wrapped negative -> jump
    TMP0 RVPC  END                      # RVPC += IMMI
bne-nonpos:                             # truncated r <= 0
    INCR SRC1 bne-neg                   # br iff r+1 <= 0, i.e. truncated r < 0
    NEXT RVPC  END                      # r == 0: equal -> next instruction
bne-neg:                                # truncated r < 0: not equal -> jump (TMP0 still 0)
    IMMI TMP0                           # TMP0 = -IMMI
    TMP0 RVPC  END                      # RVPC += IMMI

@BLTU
    TMP0
    IMMI TMP0                           # TMP0 = -IMMI (for the jump tail)
    TMP1
    SRC2 TMP1 bltu-b0                   # br iff SRC2 >= 0 (MSB clear); TMP1 := -SRC2
    SRC1 SRC2 bltu-b1le                 # (SRC2 < 0) br iff SRC2 <= SRC1
bltu-jump:                              # (SRC2 < 0, SRC1 < SRC2): jump
    TMP0 RVPC  END                      # RVPC += IMMI
bltu-b1le:                              # SRC2 < 0 and SRC2 <= SRC1
    INCR SRC1 bltu-no                   # br iff SRC1 < 0: both negative, SRC2 <= SRC1 -> no jump
    TMP0 RVPC  END                      # SRC1 >= 0: SRC1 small < SRC2 large unsigned -> jump
bltu-b0:                                # SRC2 >= 0
    SRC1 SRC2 bltu-no                   # br iff SRC2 <= SRC1 -> no jump
    INCR SRC1 bltu-no                   # br iff SRC1 < 0: SRC1 large unsigned -> no jump
    TMP0 RVPC  END                      # both >= 0 and SRC1 < SRC2: jump
bltu-no:
    NEXT RVPC  END

@BLT                                    # 68 // 1000100
blt:
# check src2 <= src1
    SRC1 SRC2 blt-no-jump
blt-jump:
    TMP0
# no jump src2 >= src1
    IMMI TMP0
    TMP0 RVPC  END
blt-no-jump:
# src1 < src2 jump
    NEXT RVPC  END

@BGEU
    TMP0
    IMMI TMP0                           # TMP0 = -IMMI (for the jump tail)
    TMP1
    SRC2 TMP1 bgeu-b0                   # br iff SRC2 >= 0 (MSB clear); TMP1 := -SRC2
    SRC1 SRC2 bgeu-b1le                 # (SRC2 < 0) br iff SRC2 <= SRC1
    NEXT RVPC  END                      # SRC2<0, SRC1<SRC2: both neg -> SRC1<SRC2 unsigned -> no jump
bgeu-b1le:                              # SRC2 < 0 and SRC2 <= SRC1
    INCR SRC1 bgeu-jump                 # br iff SRC1 < 0: both negative, SRC2<=SRC1 -> jump
    NEXT RVPC  END                      # SRC1 >= 0: small < large unsigned -> no jump
bgeu-b0:                                # SRC2 >= 0
    SRC1 SRC2 bgeu-jump                 # br iff SRC2 <= SRC1 (SRC1 >= SRC2 >= 0) -> jump
    INCR SRC1 bgeu-jump                 # br iff SRC1 < 0: SRC1 large unsigned -> jump
    NEXT RVPC  END                      # both >= 0 and SRC1 < SRC2 -> no jump
bgeu-jump:
    TMP0 RVPC  END                      # RVPC += IMMI

@BGE
bge:                                    # check src2 <= src1
    SRC1 SRC2 bge-jump
bge-no-jump:                            # no jump src2 >= src1
    NEXT RVPC  END
bge-jump:                               # src1 < src2 jump
    TMP0
    IMMI TMP0
    TMP0 RVPC  END

# ============================================================
#                         BIT LOGIC
# ============================================================
@XORI
@XOR
    TMP2
    WORD TMP2
    TMP1 TMP1 xor-loop
xor-loop:
    TMP0
    TMP1 TMP0
    TMP0 TMP1                 # double TMP1
    TMP0
    SRC1 TMP0 xor-src-zero    # TMP0=-SRC1, branch if SRC1 MSB clear
    TMP0 SRC1                 # SRC1 MSB set: SRC1 <<= 1
    TMP0
    IMMI TMP0 xor-set-one     # TMP0=-IMMI, branch if IMMI MSB clear
    TMP0 IMMI                 # IMMI MSB set: XOR bit 0, IMMI <<= 1
    INCR TMP2 xor-loop
xor-clean:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END
xor-set-one:                  # SRC1 MSB 1, IMMI MSB 0: XOR bit 1
    INCR TMP1
    TMP0 IMMI                 # IMMI <<= 1 (TMP0=-IMMI from check)
    INCR TMP2 xor-loop
xor-clean-two:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END
xor-src-zero:                 # SRC1 MSB clear: XOR bit = IMMI MSB
    TMP0 SRC1                 # SRC1 <<= 1 (TMP0=-SRC1 from check)
    TMP0
    IMMI TMP0 xor-shift       # TMP0=-IMMI, branch if IMMI MSB clear
    INCR TMP1                 # IMMI MSB set: XOR bit 1
xor-shift:
    TMP0 IMMI                 # IMMI <<= 1 (TMP0=-IMMI from check)
    INCR TMP2 xor-loop
xor-clean-three:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END

@ORI
@OR
    TMP2
    WORD TMP2
    TMP1 TMP1 or-loop
or-loop:
    TMP0
    TMP1 TMP0
    TMP0 TMP1
    TMP0
    SRC1 TMP0 or-immi
    INCR TMP1
    TMP0 SRC1
    TMP0
    IMMI TMP0
    TMP0 IMMI
    INCR TMP2 or-loop
or-clean:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END
or-immi:
    TMP0 SRC1
    TMP0
    IMMI TMP0 or-shift
    INCR TMP1
or-shift:
    TMP0 IMMI
    INCR TMP2 or-loop
or-clean-two:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END

@ANDI
@AND
    TMP2
    WORD TMP2
    TMP1 TMP1 and-loop
and-loop:
    TMP0
    TMP1 TMP0
    TMP0 TMP1                 # double TMP1
    TMP0
    SRC1 TMP0 and-src-zero    # TMP0=-SRC1, branch if SRC1 MSB clear
    TMP0 SRC1                 # SRC1 MSB set: SRC1 <<= 1
    TMP0
    IMMI TMP0 and-shift       # TMP0=-IMMI, branch if IMMI MSB clear
    INCR TMP1                 # IMMI MSB set: AND bit 1
and-shift:
    TMP0 IMMI                 # IMMI <<= 1 (TMP0=-IMMI from check)
    INCR TMP2 and-loop
and-clean:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END
and-src-zero:                 # SRC1 MSB clear: AND bit 0, skip IMMI check
    TMP0 SRC1                 # SRC1 <<= 1 (TMP0=-SRC1 from check)
    TMP0
    IMMI TMP0
    TMP0 IMMI                 # IMMI <<= 1 (no check)
    INCR TMP2 and-loop
and-clean-two:
    NEXT RVPC
    TMP0
    TMP0 TMP1  END

# ============================================================
#                         SHIFTING
# ============================================================
@SLLI
@SLL
    TMP0
    TMP1
    IMMI TMP0 sll-check                 # -IMMI -> TMP0, enter loop check
sll-regen:
    SRC1 TMP1                           # TMP1 = -SRC1 (TMP1 is 0 here)
sll-loop:
    TMP1 SRC1                           # SRC1 = 2*SRC1
    TMP1                                # reset TMP1 (0 on loop exit)
sll-check:
    INCR TMP0 sll-regen                 # loop while TMP0 <= 0
sll-clean:
    NEXT RVPC                           # next RISC-V
    TMP1 SRC1  END                      # result = SRC1 - 0 = SRC1 << IMMI

@SRAI
@SRA
    TMP0
    SRC2
    SRC1 TMP0 sra-is-pos
sra-is-neg:                             # set SRC2 to -1 to sign extend
    CONE SRC2
    TMP0 TMP0  srl
sra-is-pos:

@SRLI
@SRL
srl-setup:
    TMP0
    SRC2
srl:
    TMP5
    WORD TMP5
    IMMI TMP0
    TMP0 TMP5 srl-loop                 # TMP5 = IMMI-(XLEN-1) < 0, enter loop
srl-loop:
    TMP0
    TMP1
    SRC2 TMP1                           # TMP1 = -SRC2
    SRC1 TMP0 srl-clear                 # TMP0 = -SRC1; branch if MSB clear
    TMP1 SRC2                           # SRC2 = 2*SRC2
    INCR SRC2                           # set bit of SRC2
    TMP0 SRC1                           # SRC1 = 2*SRC1
    INCR TMP5 srl-loop                  # counter, loop while TMP5 <= 0
srl-end:
    NEXT RVPC
    TMP0
    TMP0 SRC2  END                      # result = SRC2 - 0 = SRC1 >> IMMI
srl-clear:
    TMP1 SRC2                           # SRC2 = 2*SRC2 (MSB was clear)
    TMP0 SRC1                           # SRC1 = 2*SRC1
    INCR TMP5 srl-loop                  # counter, loop while TMP5 <= 0
srl-end-two:
    NEXT RVPC
    TMP0
    TMP0 SRC2  END                      # result = SRC2 - 0 = SRC1 >> IMMI



# ============================================================
#                         SET BIT
# ============================================================
@SLTIU
@SLTU
    TMP0
    TMP1
    IMMI TMP0 sltu-one-small            # check if IMMI >= 0
    TMP0
    SRC1 TMP0 slt-set                   # check if SRC1 >= 0, if so result is 1 (IMMI < 0 is large unsigned)
@SLTI
@SLT
slt-check-one:                          # both operands negative: signed compare equals unsigned
    SRC1 IMMI slt-no-set                # IMMI -= SRC1; br if SRC1 >= IMMI (result 0)
    TMP1                                # SRC1 < IMMI: TMP1 = 0
slt-set:                                # SLT set path and SLTU entry (TMP1 = 0): result 1
    NEXT RVPC                           # increment RISC-V pc
    INCR TMP1  END                      # result = TMP1 - INCR = 0 - (-1) = 1
slt-no-set:                             # result 0
    NEXT RVPC
    TMP1 TMP1  END                      # result = TMP1 - TMP1 = 0
sltu-one-small:                         # IMMI >= 0 (small unsigned)
    TMP0
    SRC1 TMP0 slt-check-one             # check if SRC1 >= 0, if so signed compare equals unsigned
    TMP0 TMP0 slt-no-set                # SRC1 < 0 (large unsigned): result 0

# ============================================================
#                  SYSTEM (Zicsr, traps, fence)
# ============================================================
# In: SRC1 = rs1, SRC2 = zimm, IMMI = the CSR (traps: mtvec, MRET: mepc).
# Out: IMMI is written to the CSR; for traps SRC2 to mepc.

@CSRRWI
    SRC1
    TMP0
    SRC2 TMP0
    TMP0 SRC1
@CSRRW
    TMP3
    IMMI TMP3
    IMMI
    TMP0
    SRC1 TMP0
    TMP0 IMMI
    NEXT RVPC
    TMP0
    TMP3 TMP0  END

@CSRRSI
    SRC1
    TMP0
    SRC2 TMP0
    TMP0 SRC1
@CSRRS
    TMP3
    IMMI TMP3
    TMP2
    WORD TMP2
    TMP1 TMP1 csrrs-get-msb-src-two
csrrs-loop:
    TMP0
    TMP1 TMP0
    TMP0 TMP1
csrrs-get-msb-src-two:
    TMP0
    SRC1 TMP0 csrrs-get-msb-immi
csrrs-set-bit:
    INCR TMP1
    TMP0 TMP0 csrrs-shift-two
csrrs-get-msb-immi:
    TMP0
    IMMI TMP0 csrrs-shift
csrrs-set-bit-two:
    INCR TMP1
csrrs-shift:
    TMP0
csrrs-shift-two:
    SRC1 TMP0
    TMP0 SRC1
    TMP0
    IMMI TMP0
    TMP0 IMMI
    INCR TMP2 csrrs-loop
    IMMI
    TMP0
    TMP1 TMP0
    TMP0 IMMI
    NEXT RVPC
    TMP0
    TMP3 TMP0  END

@CSRRCI
    SRC1
    TMP0
    SRC2 TMP0
    TMP0 SRC1
@CSRRC
    TMP3
    IMMI TMP3
    TMP0
    SRC1 TMP0
    ONE TMP0
    SRC1
    TMP4
    TMP0 TMP4
    TMP4 SRC1
    TMP2
    WORD TMP2
    TMP1 TMP1 csrrc-get-msb-src-two
csrrc-loop:
    TMP0
    TMP1 TMP0
    TMP0 TMP1
csrrc-get-msb-src-two:
    TMP0
    SRC1 TMP0 csrrc-shift
csrrc-get-msb-immi:
    TMP0
    IMMI TMP0 csrrc-shift
csrrc-set-bit:
    INCR TMP1
csrrc-shift:
    TMP0
    SRC1 TMP0
    TMP0 SRC1
    TMP0
    IMMI TMP0
    TMP0 IMMI
    INCR TMP2 csrrc-loop
    IMMI
    TMP0
    TMP1 TMP0
    TMP0 IMMI
    NEXT RVPC
    TMP0
    TMP3 TMP0  END

@ECALL
@EBREAK
@ILLEGAL
    SRC2
    TMP0
    RVPC TMP0
    TMP0 SRC2
    RVPC
    TMP0
    IMMI TMP0
    TMP0 RVPC  END

@MRET
    RVPC
    TMP0
    IMMI TMP0
    TMP0 RVPC  END

@FENCE
    NEXT RVPC  END
