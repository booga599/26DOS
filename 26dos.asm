[BITS 16]
[ORG 0x7C00]

; ==========================================================
; STAGE 1: BOOTLOADER (Sector 1 - Must fit in 512 bytes)
; ==========================================================
start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    ; Load Stage 2 (the OS) from disk into memory
    mov ah, 0x02    ; BIOS Read Sectors function
    mov al, 0x04    ; Read 4 sectors (2048 bytes, plenty of room)
    mov ch, 0x00    ; Cylinder 0
    mov cl, 0x02    ; Start reading at Sector 2 (right after bootloader)
    mov dh, 0x00    ; Head 0
    mov bx, 0x7E00  ; Load OS into memory right after the bootloader
    int 0x13

    ; Jump to the OS!
    jmp 0x7E00

times 510-($-$$) db 0
dw 0xAA55

; ==========================================================
; STAGE 2: 26dos KERNEL (Sector 2+)
; ==========================================================
os_start:
    call clear_screen

    ; --- 26dos Boot Sequence ---
    mov si, msg_boot
    call print_string

    ; --- MS-DOS 1.25 Style Date/Time Prompt ---
    mov si, msg_date
    call print_string
    call read_line

    mov si, msg_time
    call print_string
    call read_line

    mov si, msg_crlf
    call print_string

main_loop:
    ; Print the 26dos prompt
    mov si, msg_prompt
    call print_string
    
    ; Wait for user input
    call read_line

    ; Ignore empty commands
    cmp byte [buffer], 0x00
    je main_loop

    ; --- Command Parsing ---
    mov si, buffer
    mov di, cmd_ver
    call strcmp
    je do_ver

    mov si, buffer
    mov di, cmd_dir
    call strcmp
    je do_dir

    mov si, buffer
    mov di, cmd_cls
    call strcmp
    je do_cls

    mov si, buffer
    mov di, cmd_help
    call strcmp
    je do_help

    ; If no commands matched, it's a bad command
    mov si, msg_bad
    call print_string
    jmp main_loop

do_ver:
    mov si, msg_ver
    call print_string
    jmp main_loop

do_dir:
    mov si, msg_dir
    call print_string
    jmp main_loop

do_cls:
    call clear_screen
    jmp main_loop

do_help:
    mov si, msg_help
    call print_string
    jmp main_loop

; ------------------ Subroutines ------------------

clear_screen:
    mov ax, 0x0003  ; BIOS video mode 3 (80x25 text, clears screen)
    int 0x10
    ret

print_string:
    lodsb           ; Load byte at SI into AL, increment SI
    test al, al     ; Check if null terminator
    jz print_string_done
    mov ah, 0x0E    ; BIOS teletype function
    mov bx, 0x0007  ; Page 0, White on Black
    int 0x10
    jmp print_string
print_string_done:
    ret

read_line:
    mov di, buffer
    xor cx, cx      ; Character counter
read_line_loop:
    xor ax, ax
    int 0x16        ; BIOS keyboard interrupt (wait for key)
    
    ; Convert lowercase to uppercase (MS-DOS behavior)
    cmp al, 'a'
    jl read_line_check
    cmp al, 'z'
    jg read_line_check
    sub al, 32       ; Convert to uppercase
    
read_line_check:
    cmp al, 0x0D    ; Enter key?
    je read_line_enter
    cmp al, 0x08    ; Backspace key?
    je read_line_backspace
    
    ; Check buffer limit (30 chars)
    cmp cx, 30
    je read_line_loop
    
    ; Store and echo character
    mov [di], al
    inc di
    inc cx
    mov ah, 0x0E
    mov bx, 0x0007
    int 0x10
    jmp read_line_loop
    
read_line_backspace:
    cmp cx, 0
    je read_line_loop
    dec di
    dec cx
    mov byte [di], 0x00
    ; Erase character from screen visually
    mov ah, 0x0E
    mov bx, 0x0007
    mov al, 0x08
    int 0x10
    mov al, ' '
    int 0x10
    mov al, 0x08
    int 0x10
    jmp read_line_loop
    
read_line_enter:
    ; Print newline
    mov ah, 0x0E
    mov al, 0x0D
    int 0x10
    mov al, 0x0A
    int 0x10
    ; Null terminate the string
    mov byte [di], 0x00
    ret

strcmp:
strcmp_loop:
    lodsb           ; Load byte from SI
    mov bl, [di]    ; Load byte from DI
    inc di
    cmp al, bl
    jne strcmp_noteq
    test al, al     ; Did we reach the null terminator?
    jnz strcmp_loop
    ret             ; Strings match (ZF is set)
strcmp_noteq:
    or al, 1        ; Clear Zero Flag (ZF=0)
    ret

; ------------------ Data & Strings ------------------
msg_boot db "Starting 26dos v0.01...", 0x0D, 0x0A, 0x0D, 0x0A, 0
msg_date db "Current date is Tue 1-01-1980", 0x0D, 0x0A, "Enter new date: ", 0
msg_time db "Current time is  0:00:00.00", 0x0D, 0x0A, "Enter new time: ", 0
msg_crlf db 0x0D, 0x0A, 0
msg_prompt db "26> ", 0
msg_bad db "Bad command or file name", 0x0D, 0x0A, 0
msg_ver db "26dos Version 0.01", 0x0D, 0x0A, 0
msg_dir db "COMMAND  COM     17664", 0x0D, 0x0A
        db "   1 File(s)   184320 bytes free", 0x0D, 0x0A, 0
msg_help db "Supported: VER, DIR, CLS, HELP", 0x0D, 0x0A, 0

cmd_ver db "VER", 0
cmd_dir db "DIR", 0
cmd_cls db "CLS", 0
cmd_help db "HELP", 0

buffer times 32 db 0

; ------------------ Disk Padding ------------------
; Pad the entire image to exactly 1.44MB so it acts like a standard floppy disk
times 1474560-($-$$) db 0