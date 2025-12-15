; ---------------------------------------------------------------------------
; memtest.s - VIC-20 Memory Map Tester Tool
; https://github.com/dcgibbons/vic20_memmap.git
;

; ---------------------------------------------------------------------------
; Standard includes from CC65 package
;
.include "cbm.mac"
.include "cbm_kernal.inc"
.include "vic20.inc"

; ---------------------------------------------------------------------------
; VIC-20 Kernal Memory Locations not defined above
;
SCREEN_PAGE         := $0288    ; Location where the page # of the screen 
                                ; memory is stored by the Kernal

; ---------------------------------------------------------------------------
; Additional VIC IC constants not defined above
;
VIC_RASTER          = VIC_CR4   ; VIC control register for the current raster
VIC_COLOR_NORMAL    = $08       ; Bitmask for setting standard colors
VIC_BLACK           = $0
VIC_WHITE           = $1
VIC_RED             = $2
VIC_CYAN            = $3
VIC_PURPLE          = $4
VIC_GREEN           = $5
VIC_BLUE            = $6
VIC_YELLOW          = $7
; extended colors for auxiliary and screen
VIC_ORANGE          = $8
VIC_LIGHT_ORANGE    = $9
VIC_PINK            = $A
VIC_LIGHT_CYAN      = $B
VIC_LIGHT_PURPLE    = $C
VIC_LIGHT_GREEN     = $D
VIC_LIGHT_BLUE      = $E
VIC_LIGHT_YELLOW    = $F


; ---------------------------------------------------------------------------
; PETSCII screen codes
;
CHAR_CLR    = $93 
CHAR_DOLLAR = $24

; ---------------------------------------------------------------------------
; Zero Page Variable Allocations - Since we aren't using BASIC at all we can
; take over most of the zeropage storage for our own needs.
;
.segment "ZEROPAGE"
ptr_msg:            .res 2  ; pointer of current message text to output
ptr_screen:         .res 2  ; pointer to screen memory in this configuration
ptr_color:          .res 2  ; pointer to color memory in this configuration
ptr_lo:             .res 1  ; pointer to RAM blocks for memory probing - low
ptr_hi:             .res 1  ; pointer to RAM blocks for memory probing - high
temp:               .res 1  ; temporary storage
total_ram:          .res 2  ; total RAM found by probing, in bytes

; ---------------------------------------------------------------------------
; Cartridge Header - VIC-20 Kernal looks at $A000 for this signature. If
; found, control is transferred directly to the cold start vector address
; instead of BASIC.
;
.segment "CARTHDR"
cartridge_header:
.word cold_start            ; Cold start vector (2 bytes, little-endian)
.word warm_start            ; Warm start vector (2 bytes, little-endian)
.byte $41,$30,$C3,$C2,$CD   ; "A0" + reversed "CBM" signature (5 bytes)

.segment "CODE"
cold_start:
warm_start:
  sei               ; Disable interrupts
  cld               ; Clear decimal mode
  ldx #$FF          ; Set stack pointer to $01FF
  txs
  
  jsr clear_zeropage

  jsr RAMTAS        ; RAMTAS: Initialize RAM, test memory, set pointers
  jsr RESTOR        ; RESTOR: Restore default KERNAL vectors
  jsr IOINIT        ; IOINIT: Initialize I/O devices (CIA, VIA, etc.)
  jsr CINT          ; CINT: Initialize screen editor and VIC chip

  jsr init_pointers ; save screen and color RAM pointers
  jsr detect_ram

  cli               ; Re-enable interrupts
  jmp main          ; Jump to main code

; ---------------------------------------------------------------------------
; Main Program
;
main:
  ; set background & border color
  lda #((VIC_BLACK << 4) | VIC_COLOR_NORMAL | VIC_BLUE)
  sta VIC_COLOR

  ; set text color
  lda #VIC_GREEN
  sta CHARCOLOR

  ; clear screen
  lda #CHAR_CLR
  sta CHROUT

  ; print header message
  clc
  ldx #0
  ldy #0
  jsr PLOT
  lda #<msg_hello
  sta ptr_msg 
  lda #>msg_hello
  sta ptr_msg + 1
  jsr print_msg

  ; print screen address
  clc
  ldx #5
  ldy #0
  jsr PLOT
  lda #<msg_screen
  sta ptr_msg
  lda #>msg_screen
  sta ptr_msg + 1
  jsr print_msg

  ldy #16
  jsr PLOT
  lda #CHAR_DOLLAR
  jsr CHROUT
  lda ptr_screen + 1
  jsr print_hex
  lda ptr_screen 
  jsr print_hex
  
  ; print color address
  clc
  ldx #7
  ldy #0
  jsr PLOT
  lda #<msg_color
  sta ptr_msg 
  lda #>msg_color
  sta ptr_msg + 1
  jsr print_msg

  ldy #16
  jsr PLOT
  lda #CHAR_DOLLAR
  jsr CHROUT
  lda ptr_color + 1
  jsr print_hex
  lda ptr_color 
  jsr print_hex 

  ; print total ram
  clc
  ldx #9
  ldy #0
  jsr PLOT
  lda #<msg_total_ram
  sta ptr_msg
  lda #>msg_total_ram
  sta ptr_msg+1
  jsr print_msg

  ldy #16
  jsr PLOT
  lda #CHAR_DOLLAR
  jsr CHROUT
  lda total_ram + 1
  jsr print_hex
  lda total_ram
  jsr print_hex

  ; print decimal KB
  clc
  ldx #11          ; Row 11
  ldy #16          ; Column 16
  jsr PLOT
  
  lda total_ram + 1 ; Get High Byte
  lsr               ; Divide by 4 to get KB (High Byte / 4)
  lsr
  jsr print_decimal
  
  lda #'k'         ; Print "KB"
  jsr CHROUT
  lda #'b'
  jsr CHROUT

main_loop:
  jsr wait_for_frame
  jmp main_loop

; ---------------------------------------------------------------------------
; Print a null-terminated string from memory
;
print_msg:
    ldy #0
print_msg_loop:
    lda (ptr_msg),y
    beq print_msg_done    ; Exit on null terminator
    jsr CHROUT            ; Output char via CHROUT
    iny
    jmp print_msg_loop
print_msg_done:
    rts

; ---------------------------------------------------------------------------
; Print the value of the accumulator as a 2-digit hex value
;
print_hex:
    pha             ; Save A for lower nibble
    lsr             ; Shift high nibble to low nibble
    lsr
    lsr
    lsr
    jsr print_hex_nibble
    pla             ; Restore A for lower nibble
    and #$0F        ; Mask out high nibble
    jsr print_hex_nibble
    rts

print_hex_nibble:
    cmp #$0A
    bcc :+
    adc #$06        ; Add offset for A-F
:   adc #$30        ; Add '0' base
    jmp CHROUT

; ---------------------------------------------------------------------------
; Print the value in A as decimal (0-99).
; Suppresses leading zero.
;
print_decimal:
    ldx #0          ; Tens counter
div10_loop:
    cmp #10
    bcc div10_done
    sec
    sbc #10
    inx
    jmp div10_loop
div10_done:
    pha             ; Save ones digit
    txa             ; Get tens digit
    beq skip_tens   ; Skip leading zero
    ora #$30        ; Convert to ASCII/PETSCII
    jsr CHROUT
skip_tens:
    pla             ; Restore ones digit
    ora #$30
    jsr CHROUT
    rts

; ---------------------------------------------------------------------------
; Initialize Zero Page pointers to Screen and Color RAM based upon the
; hardware configuration.
;
init_pointers:
    ; --- 1. SET LOW BYTES ---
    ; On VIC-20, Screen and Color blocks always start at xx00.
    lda #0
    sta ptr_screen
    sta ptr_color

    ; --- Load Screen Page # directly from Kernal's storage ---
    lda SCREEN_PAGE
    sta ptr_screen + 1

calc_color:
    ; The screen memory location is spread across VIC_CR2 and VIC_CR5. The
    ; 9th bit of the location is at bit 7 in VIC_CR2, and bits 10-12 of the
    ; screen address are at bits 4-6 of VIC_CR5; bit 7 of VIC_CR5 must always
    ; be 1.
    ;
    ; Color RAM can either be at $9400 or $9600, depending upon where screen
    ; RAM has been located. We check bit 9 (aka bit of VIC_CR2) and if it is
    ; 1 then color RAM is at $9600, otherwise it is at $9400.
    ;
    ; See pages 83, 116, 174, 177, 214-15 of the VIC-20 Programmer's Reference
    ; Manual.
    ;

    ; Calculate Color RAM high byte
    ; Default to $94 (Lower Half)
    lda #$94
    sta ptr_color + 1

    lda VIC_CR2
    bpl done_init       ; If Bit 7 is 0, Color RAM is $9400. Done.

    ; Otherwise, color RAM must be at $9600, so increment the high byte by 2.
    inc ptr_color + 1   ; $94 -> $95
    inc ptr_color + 1   ; $95 -> $96

done_init:
    rts

; ---------------------------------------------------------------------------
; Wait for the Vertical Blank (~60 fps on NTSC, ~50 fps on PAL)
;
wait_for_frame:
  lda VIC_RASTER
  cmp #130 ; 130 is near the bottom of the screen
  beq wait_for_frame
wait_step2:
  lda VIC_RASTER
  cmp #130
  bne wait_step2
  rts

; ---------------------------------------------------------------------------
; Memory Prober - Determine exactly how much RAM is available in the current
; hardware configuration.
;

; Block table: test addr (word), size (word)
BLOCK_TABLE:
.word $0400, 3072
.word $2000, 8192
.word $4000, 8192
.word $6000, 8192
.word $A000, 8192   ; $A000 will always be ROM in this test, but...
NUM_BLOCKS = 5

; Probe single address for writability
is_ram:
    ldy #0
    lda (ptr_lo),y   ; Save original
    sta temp
    lda #$55         ; Pattern 1
    sta (ptr_lo),y
    cmp (ptr_lo),y
    bne not_ram
    lda #$AA         ; Pattern 2
    sta (ptr_lo),y
    cmp (ptr_lo),y
    bne not_ram
    lda temp         ; Restore
    sta (ptr_lo),y
    sec              ; Is RAM
    rts
not_ram:
    lda temp
    sta (ptr_lo),y
    clc              ; Not RAM
    rts

; Main detection
detect_ram:
    lda #<5120       ; Base 5KB
    sta total_ram
    lda #>5120
    sta total_ram+1

    ldx #0           ; Table index
detect_ram_loop:
    lda BLOCK_TABLE,x
    sta ptr_lo
    inx
    lda BLOCK_TABLE,x
    sta ptr_hi
    inx
    jsr is_ram
    bcc detect_ram_next
    lda BLOCK_TABLE,x   ; Size low
    clc
    adc total_ram
    sta total_ram
    inx
    lda BLOCK_TABLE,x   ; Size high
    adc total_ram+1
    sta total_ram+1
    dex                 ; Adjust index for next
detect_ram_next:
    inx
    cpx #(NUM_BLOCKS * 4)
    bcc detect_ram_loop 
    rts

; ---------------------------------------------------------------------------
; Clear out the Zero Page before we use it.
;
clear_zeropage:
    ldx #$02     ; Start at $02 - skipping boot vector
    lda #$00
clear_zeropage_loop:
    sta $0000,X 
    inx
    bne clear_zeropage_loop; Continues until X wraps (clears $02-$FF)
    rts
    
; --- Read-only DATA ---
.segment "RODATA"

msg_hello: 
  .byte "vic-20 memory map test",0

msg_screen:
  .byte "screen address:",0

msg_color:
  .byte "color address:",0

msg_total_ram:
  .byte "total ram:",0
