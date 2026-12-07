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
    li s1, PUSH_BUTTON
    lw s0, 12(s1)
    sw s0, 12(s1) # Clear the captured edges

    la s1, RUN
    lw s0, 0(s1)
    xori s0, s0, 1 # Toggle RUN between 0 and 1
    sw s0, 0(s1)
    j return

TIMER_ISR:
    la s0, COUNT
    lw s1, 0(s0)
    la t0, RUN
    lw t0, 0(t0)
    add s1, s1, t0 # Increment only while RUN is 1
    andi s1, s1, 0xff # Wrap from 255 to 0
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