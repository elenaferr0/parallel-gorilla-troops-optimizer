# Simple Makefile for the serial GTO program
# Builds bin/gto_serial from sources under src/ and lib/libcsv/

CC ?= gcc
SRCDIR := src
BINDIR := $(abspath $(CURDIR)/../bin)
OBJDIR := $(abspath $(CURDIR)/../build)

# Add missing variables so 'sub' can depend on the real binary and sources from lib/ are included
BIN_TARGET := $(BINDIR)/gto_serial

CFLAGS := -O2 -std=gnu11 -Wall -Wextra -Iinclude
LDFLAGS := -lm

# Collect source files (recursive search)
SRCS := $(shell find $(SRCDIR) -name '*.c')
# Map .c -> $(OBJDIR)/%.o path
OBJS := $(patsubst %.c,$(OBJDIR)/%.o,$(SRCS))

.PHONY: all clean
all: $(BIN_TARGET)

# Ensure bin folder exists (now in repository root)
$(BINDIR):
	@mkdir -p $(BINDIR)

# Generic rule to compile c files into $(OBJDIR)/... .o
$(OBJDIR)/%.o: %.c | $(OBJDIR)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

# Ensure OBJDIR exists
$(OBJDIR):
	@mkdir -p $(OBJDIR)

# Link the final binary
$(BIN_TARGET): $(OBJS) | $(BINDIR)
	$(CC) $(CFLAGS) $(OBJS) -o $@ $(LDFLAGS)

sub: $(BIN_TARGET)
	 rm -f out err && qsub run.sh | awk -F'.' '{print $$1}' | xargs watch qstat

clean:
	rm -rf $(OBJDIR) $(BIN_TARGET)
