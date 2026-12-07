.global _start
_start:
.equ LEDs, 0xFF200000
.equ TIMER, 0xFF202000
.equ PUSH_BUTTON, 0xFF200050
.equ TOP_COUNT, 25000000
#*Set up the stack pointer
li sp, 0x20000
csrw mstatus, zero #* Turn interrupts off during setup process
jal CONFIG_TIMER #*configure the Timer
jal CONFIG_KEYS #*configure the KEYs port
#!/*Enable Interrupts in the NIOS V processor, and set up the address handling
#!location to be the interrupt_handler subroutine*/
#*Your code goes below here:
li t0, 0x50000 #* Enable IRQ16 and IRQ18
csrw mie, t0
la t0, interrupt_handler
csrw mtvec, t0 #* Set address of inerrupt handler
li t0, 0b1000
csrw mstatus, t0 #* Turn interrupts back on
#*Your code should:
#*Turn off interrupts in case an interrupt is called before correct set up
#*Activate interrupts from IRQ18 (Pushbuttons) and IRQ16 (Timer)
#*set IRQ on
#*set the mtvec register to be the interrupt_handler location
#*Turn the interrupts back on
li s0, LEDs
la s1, COUNT
LOOP:
    lw s2, 0(s1) # Get current count
    sw s2, 0(s0) # Store count in LEDs
    j LOOP
END: j END
.balign 4
interrupt_handler:
    addi sp, sp, -16
    sw s0, 0(sp) #* save s0 on the stack
    sw s1, 4(sp) #* save s1 on the stack
    sw t0, 8(sp)

    csrr s0, mcause

    li s1, 0x80000010
    beq s0, s1, TIMER_ISR #* If interrupt caused by timer, then execute TIMER_ISR

    li s1, 0x80000012
    beq s0, s1, KEYs_ISR #* If interrupt caused by KEYs, then execute KEYs_ISR

return:
    lw s0, 0(sp) #* Pop s0 from the stack and restore s0
    lw s1, 4(sp) #* Pop s1 from the stack and restore s1
    lw t0, 8(sp)
    addi sp, sp, 16 #* Restore stack pointer
    mret
KEYs_ISR:
    addi sp, sp, -32
    sw a0, 0(sp)
    sw a1, 4(sp)
    sw t1, 8(sp)
    sw t4, 12(sp)
    sw t5, 16(sp)
    sw t6, 20(sp)

    li s1, PUSH_BUTTON
    lw s0, 12(s1)
    add a0, zero, s0
    sw s0, 12(s1) #* Clear the captured edges
    addi a1, zero, 0

    li t6, 1
    and a1, a0, t6
    beq a1, t6, TOGGLE

    li t6, 2
    and a1, a0, t6
    beq a1, t6, DOUBLE

    li t6, 4
    and a1, a0, t6
    beq a1, t6, HALF

    j return_keys

TOGGLE:
    la s1, RUN
    lw s0, 0(s1)
    xori s0, s0, 1 #* Toggle RUN between 0 and 1
    sw s0, 0(s1)
    j return_keys
DOUBLE:
    li s1, TIMER
    li t5, 0b1000
    sw t5, 4(s1)
    lw t0, 8(s1) #* Read the low 16 bits
    lw t1, 12(s1) #* Read the high 16 bits
    slli t1, t1, 16 #* Move the high half into place
    or t0, t0, t1 #* t0 now holds the full period
    li t4, 2
    bgeu t0, t4, Divide
    j restart_timer
Divide:
    srli t0, t0, 1 #* Divide the period by 2
    j write_period
HALF:
    li s1, TIMER
    li t5, 0b1000
    sw t5, 4(s1)
    lw t0, 8(s1) #* Read the low 16 bits
    lw t1, 12(s1) #* Read the high 16 bits
    slli t1, t1, 16 #* Move the high half into place
    or t0, t0, t1 #* t0 now holds the full period
    li t4, 0x7FFFFFFF
    bltu t4, t0, restart_timer
Multiply:
    slli t0, t0, 1 #* Multiply the period by 2
    j write_period
write_period:
    srli t1, t0, 16 #* Extract the high 16 bits
    sw t1, 12(s1) #* Write the high half to the timer
    slli t1, t0, 16
    srli t1, t1, 16 #* Keep only the low 16 bits
    sw t1, 8(s1) #* Write the low half to the timer
restart_timer:
    li t5, 0b0111
    sw t5, 4(s1)
    j return_keys
return_keys:
    lw a0, 0(sp)
    lw a1, 4(sp)
    lw t1, 8(sp)
    lw t4, 12(sp)
    lw t5, 16(sp)
    lw t6, 20(sp)
    addi sp, sp, 32
    j return

TIMER_ISR:
    la s0, COUNT
    lw s1, 0(s0)
    la t0, RUN
    lw t0, 0(t0)
    add s1, s1, t0 #* Increment only while RUN is 1
    andi s1, s1, 0xff #* Wrap from 255 to 0
    sw s1, 0(s0) #* Store updated value back
    li s0, TIMER
    sw zero, 0(s0) #* Clear Interrupt
    j return

CONFIG_TIMER:
    li t1, TIMER

    li t2, (TOP_COUNT & 0xffff)
    sw t2, 8(t1)         #!Low 16 bits

    li t2, (TOP_COUNT >> 16)
    sw t2, 12(t1)        #!High 16 bits

    sw zero, 0(t1)       #!Clear any old timeout

    li t0, 0b111 #* Start, Cont, Interrupt
    sw t0, 4(t1) #* Timer starts running
    jr ra

CONFIG_KEYS:
    li t1, PUSH_BUTTON
    li t0, 0b1111 #* Configure all 4 keys to interrupt
    sw t0, 8(t1) #* Setup interrupt bits for all keys
    sw t0, 12(t1) #* Write 1 to each bit to clear edgecapture register
    jr ra

.data
/* Global variables */
.global COUNT
COUNT: .word 0x0 # used by timer
.global RUN # used by pushbutton KEYs
RUN: .word 0x1 # initial value to increment COUNT
.end