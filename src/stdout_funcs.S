### === SECTION DATA === ###
.section .text
# == FUNCTION PRINT == #
# ARGS: *msg [rsi], len [rdx]
# MANDATORY STRING TERMINATOR OR ARBITRATY LENGTH
.global print
print:
	cmp $0, %rdx
	jle get_length

	push %rax
	push %rdi
	push %rdx
	push %rsi
	# sys_write to stdout
	mov $1, %rax
	mov $1, %rdi
	syscall


	pop %rsi
	pop %rdx
	pop %rdi
	pop %rax
	ret

get_length:
	push %rsi
	mov $0, %rcx
	
	1:
	movb (%rsi, %rcx, 1), %al
	cmp $0, %al
	je 2f
	inc %rcx
	jmp 1b
	
	2:
	mov %rcx, %rdx
	pop %rsi
	test %rdx, %rdx
	jz 3f
	jmp print

	3:
	ret

# == FUNCTION PRINTLN == #
# ARGS: *msg [rsi], len [rdx]
# MANDATORY STRING TERMINATOR OR ARBITRATY LENGTH
.global println
println:
	call print
	
	push %rax

	# Printing newline
	mov $1, %rax
	mov $1, %rdi
	mov $newline_symbol, %rsi
	mov $1, %rdx	
	syscall
	
	pop %rax
	ret
# == FUNCTION PRINT_RAX == #
# ARGS: None
.global print_rax
print_rax:
	# Negative checking
	cmp $0, %rax
	jge 1f
	neg %rax

	push %rax
	push $'-'			# Pushing '-' to stack
	mov %rsp, %rsi			# Pointing to char in stack
	mov $1, %rdx
	call print
	add $8, %rsp			# Cleans up stack from '-'
	pop %rax
	
	1:
	mov %rax, rax_buffer
	leaq rax_buffer+20(%rip), %rsi 	# End of buffer
	xorq %rcx, %rcx			# Counter
	movq $10, %rbx			# One digit at a time
	
	.loop_div:
	xorq %rdx, %rdx			# Zeros out higher size of RDX:RAX
	divq %rbx			# RAX = quotient, RDX = remainder
	addb $'0', %dl
	dec %rsi
	movb %dl, (%rsi)
	inc %rcx
	testq %rax, %rax
	jnz .loop_div

	mov %rcx, %rdx
	call println

	ret
### === SECTION RODATA === ###
.section .rodata
newline_symbol:
	.ascii "\n"

### === SECTION BSS === ###
.section .bss
.lcomm rax_buffer, 20
