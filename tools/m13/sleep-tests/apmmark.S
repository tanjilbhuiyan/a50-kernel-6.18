@ apmmark.S: TEST ONLY, progress marks of a sleep in the free second alarm of the clock chip (S2MPU09 RTC 0x13-0x19, runs from the battery).
@ They are meant to survive the key restart, which clears all memory. Runs in the APM (Cortex-M23), in memory its firmware does not use.
@ Loaded and hooked in by apmmark.py; a restart loads the firmware again and removes it.
@ Mark n = bit n%8 of register 0x13 + n/8. Bit 7 is never used: it would switch the alarm on.
	.syntax unified
	.cpu cortex-m23
	.thumb
	.equ WRITE, 0x61a4		@ pointer: write(bank << 8 | register, value)

	.macro HOOK site, old, stub
	.word \site, \old, \stub
	.endm
base:	.word (hooks_end - hooks) / 12, shadow, req, reqword, restart
hooks:	HOOK 0xbc46, 0x2807b094, h_entry
	HOOK 0xbd56, 0x000447a0, h_down
	HOOK 0xbcb4, 0x000447a0, h_light
	HOOK 0xbdb6, 0x000447a0, h_reg1
	HOOK 0xbdd6, 0x000447a0, h_reg2
	HOOK 0xbdfc, 0x000447a0, h_up2
	HOOK 0xbe46, 0x000447a0, h_up3
	HOOK 0xbe60, 0x000447a0, h_reg3
	HOOK 0xc55e, 0x21802200, h_ipch
	HOOK 0xc580, 0x4b032200, h_ipchend
	HOOK 0xc6d2, 0x05892180, h_pll0
	HOOK 0xc6dc, 0x49182280, h_pll1
	HOOK 0xc6e8, 0x48162180, h_pll2
	HOOK 0xc6f6, 0x48102310, h_pll3
	HOOK 0xca14, 0x494a2280, h_mif0
	HOOK 0xca2e, 0x48432310, h_mif1
hooks_end:
shadow:	.space 8
save:	.word 0
reqword: .word 0
restart: .word 0			@ 1: the APM restarts the phone after its report

@ mark(r0 = n): keeps r4-r11
	.thumb_func
mark:	push {r4, r5, r6, lr}
	mrs r4, primask
	cpsid i
	lsrs r5, r0, #3
	movs r6, #7
	ands r6, r0
	movs r1, #1
	lsls r1, r1, r6
	ldr r2, =shadow
	ldrb r3, [r2, r5]
	orrs r1, r3
	strb r1, [r2, r5]
	ldr r0, =0x213
	adds r0, r0, r5
	ldr r6, =WRITE
	ldr r3, [r6]
	blx r3
	ldr r0, =0x202			@ RTC_UPDATE: take over the alarm registers
	movs r1, #0x10
	ldr r3, [r6]
	blx r3
	msr primask, r4
	pop {r4, r5, r6, pc}

@ request from user space: one write (value | address << 8) at the next register read of the AP
	.thumb_func
req:	ldr r0, =reqword
	ldr r1, [r0]
	cmp r1, #0
	beq 1f
	movs r2, #0
	str r2, [r0]
	lsrs r0, r1, #8
	uxtb r1, r1
	ldr r3, =WRITE
	ldr r3, [r3]
	blx r3
1:	ldr r3, =0x4cc5
	bx r3

@ start of the sequencer handler, r0 = interrupt (7 = SoC, 4 = memory); r4-r7 are free here
	.thumb_func
h_entry: mov r5, lr
	push {r0, r1, r2, r3}
	cmp r0, #7
	bne 2f
	ldr r3, =0xa1860204
	ldr r3, [r3]
	lsls r3, r3, #8
	lsrs r3, r3, #24		@ state of the main sequencer
	movs r0, #1
	cmp r3, #0x2f
	beq 1f
	movs r0, #2
	cmp r3, #0x4f
	beq 1f
	movs r0, #3
	cmp r3, #0x82
	beq 1f
	movs r0, #4
	cmp r3, #0x84
	beq 1f
	movs r0, #5
1:	bl mark
	b 9f
2:	cmp r0, #4
	bne 9f
	ldr r3, =0xa1870404
	ldr r6, [r3]
	lsls r3, r6, #14		@ bit 17: memory up
	bpl 3f
	movs r0, #8
	bl mark
3:	lsls r3, r6, #30		@ bit 1: memory down
	bpl 9f
	movs r0, #9
	bl mark
9:	pop {r0, r1, r2, r3}
	sub sp, #0x50
	cmp r0, #7
	bx r5

@ "blx r4; movs r4, r0" with a mark before and after; the fifth argument stays at sp
	.macro CALL name, before, after
	.thumb_func
\name:	push {r0, r1, r2, r3, r4, lr}
	movs r0, #\before
	bl mark
	ldr r0, [sp, #20]
	ldr r1, =save
	str r0, [r1]
	pop {r0, r1, r2, r3, r4}
	add sp, #4
	blx r4
	movs r4, r0
	movs r0, #\after
	bl mark
	ldr r1, =save
	ldr r1, [r1]
	movs r0, r4
	bx r1
	.endm
	CALL h_down, 10, 11
	CALL h_light, 12, 13
	CALL h_reg1, 14, 16
	CALL h_reg2, 14, 17
	CALL h_up2, 18, 19
	CALL h_up3, 20, 24
	CALL h_reg3, 24, 25

@ a mark, then the replaced instructions
	.macro MARK name, n
	.thumb_func
\name:	push {r0, r1, r2, r3, r4, lr}
	movs r0, #\n
	bl mark
	pop {r0, r1, r2, r3, r4}
	.endm
	MARK h_ipch, 26
	movs r2, #0
	movs r1, #0x80
	pop {pc}

@ CPU0 gets its answer here. Then, 0.2 s later: how far did it come? Bits of registers for which the boot firmware writes another value than the
@ running kernel uses (12101848: 13/00, 12101850: 2/1, 12101048: 1/2, 10031818: 0/1), so a kept value cannot pass for a written one. CL0 watchdog and
@ the other CMU registers hold the value of the boot firmware before the sleep already and prove nothing. TOP, PERI, then FSYS: it may hang the bus.
	MARK h_ipchend, 27
	movs r2, #0
	ldr r3, =0xa190008c
	str r2, [r3]
	push {r4, r5}
	ldr r0, =200000
	ldr r3, =0x6154			@ pointer: delay in microseconds
	ldr r3, [r3]
	blx r3
	movs r0, #36
	bl mark
	.macro BITOF addr, bit, n
	ldr r3, =\addr
	ldr r3, [r3]
	lsls r3, r3, #(31 - \bit)
	bpl 1f
	movs r0, #\n
	bl mark
1:
	.endm
	.macro DONE n
	movs r0, #\n
	bl mark
	.endm
	BITOF 0xa2101848, 0, 42
	BITOF 0xa2101848, 4, 43
	BITOF 0xa2101850, 0, 44
	BITOF 0xa2101850, 1, 45
	BITOF 0xa2101048, 0, 46
	BITOF 0xa2101048, 1, 21
	DONE 48
	BITOF 0xa0031818, 0, 49
	BITOF 0xa0030800, 28, 50
	DONE 51
	BITOF 0xa3400100, 4, 28
	BITOF 0xa3400160, 4, 29
	BITOF 0xa3400800, 28, 30
	DONE 52
	BITOF 0xa0900140, 29, 6		@ PLL of the small cluster stable
	BITOF 0xa0900120, 4, 22		@ small cluster fed by CMU_TOP instead of OSCCLK
	BITOF 0xa1862004, 0, 38		@ PMU: CPU0 on
	BITOF 0xa0901000, 0, 53		@ small cluster runs from the switch clock, not its PLL
	DONE 54
	ldr r3, =restart
	ldr r3, [r3]
	cmp r3, #0
	beq 2f
	movs r0, #37
	bl mark
	ldr r3, =0xa186080c		@ INFORM3: a normal start
	ldr r2, =0x12345670
	str r2, [r3]
	ldr r3, =0xa1860400		@ SWRESET
	movs r2, #1
	str r2, [r3]
2:	pop {r4, r5}
	movs r2, #0
	ldr r3, =0xa190008c
	pop {pc}
	MARK h_pll0, 32
	movs r1, #0x80
	lsls r1, r1, #22
	pop {pc}
	MARK h_pll1, 33
	movs r2, #0x80
	ldr r1, =0xa2100140
	pop {pc}
	MARK h_pll2, 34
	movs r1, #0x80
	ldr r0, =0xa2100100
	pop {pc}
	MARK h_pll3, 35
	movs r3, #0x10
	ldr r0, =0xa2100120
	pop {pc}
	MARK h_mif0, 40
	movs r2, #0x80
	ldr r1, =0xa0400120
	pop {pc}
	MARK h_mif1, 41
	movs r3, #0x10
	ldr r0, =0xa0400120
	pop {pc}
	.ltorg
	.end
