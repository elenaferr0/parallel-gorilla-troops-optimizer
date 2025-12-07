CC := mpicc
override CFLAGS := -D_GNU_SOURCE -O2 -std=gnu11 -Wall -Wextra -Iinclude -I. -fopenmp
# Ensure we pass OpenMP flags at link time as well
LDFLAGS ?=
LDFLAGS += -lm -fopenmp
# find all .c files under src recursively
SRC := $(shell find src -name '*.c' -print)

# Fail early if no source files found
ifeq ($(strip $(SRC)),)
$(error No C source files found in $(CURDIR)/src)
endif

TARGET := gto_hybrid_master_slave

# Standard layout: executable in `bin`, objects in `build` (both two levels up)
BINDIR := $(abspath $(CURDIR)/../../bin)
OBJDIR := $(abspath $(CURDIR)/../../build)
BIN_TARGET := $(BINDIR)/$(TARGET)
OBJ := $(patsubst %.c,$(OBJDIR)/%.o,$(SRC))
NUMPROCS ?= 4

.PHONY: all clean sub

all: $(BIN_TARGET)

$(BINDIR):
	mkdir -p $@

$(OBJDIR):
	mkdir -p $@

# Ensure BINDIR exists before linking (order-only prerequisite)
$(BIN_TARGET): $(OBJ) | $(BINDIR)
	mkdir -p $(dir $@)
	$(CC) -o $@ $^ $(LDFLAGS)

# Compile each object; create the object's directory if needed
$(OBJDIR)/%.o: %.c | $(OBJDIR)
	mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

sub: $(BIN_TARGET)
	rm -f out err && qsub run.sh

subw: $(BIN_TARGET)
	rm -f out err && qsub run.sh | awk -F'.' '{print $$1}' | xargs watch qstat

clean:
	rm -f $(OBJ) $(BIN_TARGET)
	rm -rf $(OBJDIR)
