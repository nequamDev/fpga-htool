# Makefile for Heart Monitor C Driver

# Compiler settings
CC = aarch64-linux-gnu-gcc
CFLAGS = -Wall -Wextra -O2 -std=c11
LDFLAGS = 

# For native compilation on Zynq board, use:
# CC = gcc

# Target
TARGET = heart_monitor_test
LIB = libheartmonitor.a

# Source files
SRCS = heart_monitor.c
OBJS = $(SRCS:.c=.o)
TEST_SRC = heart_monitor.c
TEST_OBJ = heart_monitor_test.o

# Build rules
all: $(LIB) $(TARGET)

# Static library
$(LIB): $(OBJS)
	ar rcs $@ $^
	@echo "Built static library: $(LIB)"

# Test executable
$(TARGET): $(TEST_OBJ)
	$(CC) $(CFLAGS) -DSTANDALONE_TEST -o $@ heart_monitor.c $(LDFLAGS)
	@echo "Built test program: $(TARGET)"

%.o: %.c heart_monitor.h
	$(CC) $(CFLAGS) -c $< -o $@

$(TEST_OBJ): $(TEST_SRC) heart_monitor.h
	$(CC) $(CFLAGS) -DSTANDALONE_TEST -c $< -o $@

# Clean
clean:
	rm -f $(OBJS) $(TEST_OBJ) $(LIB) $(TARGET)
	@echo "Cleaned build files"

# Install (copy to board)
install: $(TARGET)
	@echo "To install on Zynq board, run:"
	@echo "scp $(TARGET) root@<board-ip>:/root/"

# Help
help:
	@echo "Heart Monitor Driver Makefile"
	@echo "============================="
	@echo "Targets:"
	@echo "  all        - Build library and test program (default)"
	@echo "  $(LIB)     - Build static library"
	@echo "  $(TARGET)  - Build standalone test program"
	@echo "  clean      - Remove build files"
	@echo "  install    - Show install command"
	@echo ""
	@echo "Cross-compilation:"
	@echo "  By default uses aarch64-linux-gnu-gcc"
	@echo "  For native compilation on board: make CC=gcc"

.PHONY: all clean install help

