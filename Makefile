AS = as
TARGET=web
DESTDIR=/usr/bin
SRCS = $(wildcard src/*.S)
OBJS = $(patsubst src/%.S, src/%.o, $(SRCS))

.PHONY: clean link build install

all: $(TARGET)

build: $(OBJS)

src/%.o: src/%.S
	$(AS) $< -o $@

link: build
	ld $(OBJS) -o $(TARGET) -e _start

$(TARGET): link

install:
	mkdir -p $(DESTDIR)
	install -m 755 $(TARGET) $(DESTDIR)/$(TARGET)

uninstall:
	rm -f $(DESTDIR)/$(TARGET)

clean:
	rm -rf src/*.o $(TARGET)
