.section .text
.global _start

_start:
	# Creation sys_socket
	mov $41, %rax
	mov $2, %rdi	# AF_INET for IPV4
	mov $1, %rsi	# TCP protocol
	mov $0, %rdx
	syscall

	# Saving fd
	mov %rax, socket_fd

	# Sock opt SO_REUSEADDR
	mov $54, %rax
	mov socket_fd(%rip), %rdi
	mov $1, %rsi
	mov $2, %rdx
	mov $optval, %r10 
	mov $4, %r8
	syscall


	# Binding socket
	mov $49, %rax
	mov socket_fd(%rip), %rdi	# FD
	mov $sockaddr_in, %rsi		# Pointer to sockaddr_in
	mov $16, %rdx			# Size of sockaddr_in
	syscall

	# Bind erorr handling
	cmp $0, %rax
	je 1f
	xor %rdx, %rdx
	mov $bind_error_msg, %rsi	
	call println
	mov $1, %rdi
	jmp close
	1:
	# Listening
	mov $50, %rax
	mov socket_fd(%rip), %rdi		# FD
	mov $5, %rsi				# Backlog
	syscall

	loop:
		# Accept
		mov $43, %rax
		mov socket_fd(%rip), %rdi		# FD
		xor %rsi, %rsi				# sockaddr
		xor %rdx, %rdx				# addrlen
		syscall
		# Accept error handling
		cmp $0, %rax
		jge .accept_ok
		cmp $-24, %rax		# EMFILE
		je .fatal_fd_exhausted
		cmp $-4, %rax		# EINTR: retry
		je loop
		cmp $-103, %rax 	# ENCONNABORTED: retry		
		je loop
		jmp .generic_error		# Other errors
		
		.fatal_fd_exhausted:
		mov $fd_exhaustion_msg, %rsi
		xor %rdx, %rdx
		call println
		call close_socket
		jmp close
		.generic_error:
		leaq generic_error_msg(%rip), %rsi
		mov generic_error_msg_len(%rip), %rdx
		push %rax
		call print
		pop %rax
		call print_rax
		call close_socket
		jmp close
		.accept_ok:
		mov %rax, client_fd
		
		# Recv timeout
		mov $54, %rax
		mov client_fd(%rip), %rdi
		mov $1, %rsi
		mov $20, %rdx
		lea timeout_struct(%rip), %r10
		mov $16, %r8
		syscall

		# Receiving
		mov $45, %rax
		mov client_fd(%rip), %rdi		# FD
		leaq msg_buffer(%rip), %rsi		# pointer to buffer
		mov $4095, %rdx				# buffer length - 1
		# Making sure flags are set
		xor %r8, %r8				
		xor %r9, %r9
		xor %r10, %r10
		syscall

		cmp $0, %rax
		jge 2f
		1:
		# Recv fail
		push %rax
		mov $failed_recv_msg, %rsi	
		xor %rdx, %rdx
		call print
		pop %rax
		call print_rax
		call send_server_error
		call close_socket
		jmp loop 
		2:
		cmp $0, %rax
		je .empty_request
		# Null terminating (\0)
		mov %rax, %rcx
		leaq msg_buffer(%rip), %rdx	# Base buffer addr
		movb $0, (%rdx, %rcx)		# Writes teminator at the end


		xor %rdx, %rdx
		leaq msg_buffer(%rip), %rsi
		call print

		call send_message
		
		.empty_request:
		call close_socket
		jmp loop

	# Ending
	mov $0, %rdi
	jmp close

send_message:
	# Passes the pointer to the request to check_existing_file
	#leaq msg_buffer(%rip), %rax
	leaq index_filepath(%rip), %rax
	call check_existing_file
	
	cmp $0, %rax
	jge .cont_200
	cmp $404, %rax
	je .err_404
	jmp .err_500
	
	.err_500:
	mov $1, %rax	
	mov client_fd(%rip), %rdi
	leaq http_server_error_res(%rip), %rdi
	leaq http_server_error_res_len(%rip), %rdx	
	syscall
	ret

	.err_404:
	mov $1, %rax
	mov client_fd(%rip), %rdi
	leaq http_server_error_not_found_msg(%rip), %rdi
	leaq http_server_error_not_found_msg_len(%rip), %rdx
	syscall
	ret

	.cont_200:
	# Send static headers
	mov $1, %rax
	mov client_fd(%rip), %rdi
	mov $http_res, %rsi
	mov $http_res_len, %rdx 
	syscall

	# Send terminator
	mov $1, %rax
	mov client_fd(%rip), %rdi
	mov $http_terminator, %rsi
	mov $2, %rdx
	syscall

	# WILL BE CHANGED WITH SENDFILE
	# FILE LEN WILL BE IN bytes_red
	# Send content length and body 
	#mov $1, %rax
	#mov client_fd(%rip), %rdi
	#mov $file_buffer, %rsi
	#mov content_length(%rip), %rdx 
	#syscall


	# Open source file
	mov $2, %rax
	leaq index_filepath(%rip), %rdi
	mov $0, %rsi 
	syscall

	cmp $0, %rax
	jl .end

	mov %rax, file_fd
	mov %rax, %rsi			# IN_FD
	# Sendfile syscall
	mov $40, %rax
	mov client_fd(%rip), %rdi	# OUT_FD
	xor %rdx, %rdx
	mov bytes_red(%rip), %r10	# count
	syscall

	cmp $0, %rax
	jge .close
	push %rax
	leaq send_file_error_msg(%rip), %rdi
	xor %rdx, %rdx
	call print
	pop %rax
	call print_rax
	.close:
	mov $3, %rax
	mov file_fd(%rip), %rdi
	syscall
	.end:
	ret
	
send_server_error:
	mov $1, %rax
	mov client_fd(%rip), %rdi
	mov $http_server_error_res, %rsi
	mov $http_server_error_res_len, %rdx
	syscall
	ret

close_socket:
	pushq %rax
	pushq %rdi

	mov $48, %rax
	mov client_fd(%rip), %rdi
	cmp $0, %rdi
	jl 1f
	mov $3, %rsi
	syscall

	mov $3, %rax
	mov client_fd(%rip), %rdi
	syscall

	# Marking client fd invalid
	movq $-1, client_fd(%rip)
	1:
	popq %rdi
	popq %rax
	ret
close:
	mov $60, %rax
	syscall

# - FILE FUNCTIONS - #
read_index:
	mov $index_filepath, %rdi 	# Filepath
	call read_file
	mov bytes_red(%rip), %rax
	mov %rax, content_length(%rip)
	ret

# -- SECTION DATA -- #		
.section .data
socket_fd:
	.quad 0
client_fd:
	.quad 0
content_length:
	.quad 0
optval:
	.word 1

.section .rodata
# STRINGS #
failed_recv_msg:
	.ascii "Recv failed:\0"
bind_error_msg:
	.ascii "Failed to bind address\0"
fd_exhaustion_msg:
	.ascii "Too many file descriptors, quitting\0"
sending_message_msg:
	.ascii "Sending out response\0"
generic_error_msg:
	.ascii "An error occured: \0"
generic_error_msg_len = . - generic_error_msg
send_file_error_msg:
	.ascii "Failed to send file to socket: \0"

# sockaddr_in data structure
sockaddr_in:
	.word 2			# sin_family = AF_INET (2)
	.word 0x901f		# sin_port = htons(8080)
	.long 0x0100007f	# sin_addr = 127.0.0.1
	.quad 0			# sin_zero = 8 bytes padding

timeout_struct:
	.quad 5			# tv_sec = 5 sec
	.quad 0			# tv_usec = 0

http_res:
	.ascii "HTTP/1.1 200 OK\r\n"
	.ascii "Content-Type: text/html; charset=utf-8\r\n"
	.ascii "Connection: close\r\n"
http_res_len = . - http_res
http_terminator:
	.ascii "\r\n"

http_server_error_res:
	.ascii "HTTP/1.1 500 Internal Server Error\r\n"
	.ascii "Content-Type: text/html;\r\n"
	.ascii "Conection: close\r\n"
	.ascii "Content-Length: 32\r\n"
	.ascii "\r\n"
	.ascii "<h1>Internal Server Error</h1>"
http_server_error_res_len = . - http_server_error_res

http_server_error_not_found_msg:
	.ascii "HTTP/1.1 404 Not Found\r\n"
	.ascii "Content-Type: text/html\r\n"
	.ascii "Connection: close\r\n"
	.ascii "Content-Length: 19\r\n"
	.ascii "\r\n"
	.ascii "<h1>Not found</h1>"
http_server_error_not_found_msg_len = . - http_server_error_not_found_msg

index_filepath:
	.asciz "static/index.html"

.section bss
# msg req buffer
.lcomm msg_buffer, 4096
