.section .text
# == FUNCTION READ_FILE == #
#Params: %rdi => *filepath 
.global read_file
read_file:
	# Open file	
	mov $2, %rax
	mov $0, %rsi		# O_RDONLY
	syscall

	# Error handling
	cmp $0, %rax
	jge 1f
	push %rax
	mov $open_file_error_msg, %rsi
	xor %rdx, %rdx
	call print
	pop %rax
	call print_rax
	ret

	1:

	# Saving FD
	mov %rax, file_fd

	# Reading file onto buffer
	mov %rax, %rdi
	mov $0, %rax
	lea file_buffer(%rip), %rsi
	mov $16384, %rdx
	syscall

	push %rax

	# Error handling
	cmp $0, %rax
	jge 2f
	push %rax
	mov $read_file_error_msg, %rsi
	xor %rdx, %rdx
	call print
	pop %rax
	call print_rax

	2:
	mov %rax, bytes_red

	# Closing file
	mov $3, %rax
	mov file_fd(%rip), %rdi
	syscall
	pop %rax
	ret

# == FUNCTION CHECK_EXISTING_FILE == #
# Params: rax => *filepath
# filepath needs cleanup to serve only files in the static dir
.global check_existing_file
check_existing_file:
	# Stat to check if it exist
	mov %rax, %rdi
	mov %rdi, filepath
	mov $4, %rax
	leaq stat_buff(%rip), %rsi 
	syscall

	cmp $-2, %rax			# Checking for ENOENT
	jne .end
	mov $404, %rax
	mov %rax, status_code

	.end:
	push %rax
	leaq stat_buff(%rip), %rdi
	mov 48(%rdi), %rax
	mov %rax, bytes_red
	pop %rax
	ret

### == SECTION DATA == ###
.section .data
.global file_fd
file_fd: 
	.quad 0
.global bytes_red
.global filepath
filepath:
	.quad 0
bytes_red:
	.quad 0
status_code:
	.quad 0

### == SECTION RODATA == ###
.section .roadata

# == ERROR MESSGES == #
open_file_error_msg:
	.asciz "Failed to open file: "
read_file_error_msg:
	.asciz "Failed to read file: "

### == SECTION BSS == ###
.section bss
.global file_buffer
.lcomm file_buffer, 16384
.lcomm stat_buff, 144
