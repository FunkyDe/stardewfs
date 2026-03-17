# Project Settings
debug ?= 1
NAME := stardewfs
SRC_DIR := src
BUILD_DIR := build
INCLUDE_DIR := include
LIB_DIR := lib
TESTS_DIR := tests
BIN_DIR := bin

MAIN_SRC := $(wildcard $(SRC_DIR)/*.c) $(wildcard $(INCLUDE_DIR)/*.h) $(wildcard $(TESTS_DIR)/*.c)
MAIN_OBJS := $(patsubst %.c,%.o, $(wildcard $(SRC_DIR)/*.c))

# Hardcoded parser path
FLEX_SRC := $(SRC_DIR)/parser.l
BISON_SRC := $(SRC_DIR)/parser.y
FLEX_C := $(BUILD_DIR)/$(SRC_DIR)/parser.yy.c
BISON_C := $(BUILD_DIR)/$(SRC_DIR)/parser.tab.c
BISON_H := $(BUILD_DIR)/$(SRC_DIR)/parser.tab.h
PARSER_OBJS := $(BUILD_DIR)/$(SRC_DIR)/parser.yy.o $(BUILD_DIR)/$(SRC_DIR)/parser.tab.o

# Compiler settings
CC := clang-18
LEX := flex
YACC := bison
LINTER := clang-tidy-18
FORMATTER := clang-format-18

CFLAGS := -std=gnu23 -D _GNU_SOURCE -D __STDC_WANT_LIB_EXT1__ -Wall -Wextra -pedantic
INCLUDEFLAGS := -I$(INCLUDE_DIR) -I$(BUILD_DIR)/$(SRC_DIR)
LDFLAGS := -lm -lfl

# Extra FUSE flags for compilation and linking
FUSE_LIB_DIR := $(LIB_DIR)/libfuse \
FUSE_CFLAGS  := -I$(FUSE_LIB_DIR)/include \
                -I$(FUSE_LIB_DIR)/build \
                -D_FILE_OFFSET_BITS=64
FUSE_LDFLAGS := -L$(FUSE_LIB_DIR)/build/lib \
                -Wl,-rpath,$(abspath $(FUSE_LIB_DIR)/build/lib) \
                -lfuse3

ifeq ($(debug), 1)
  CFLAGS := $(CFLAGS) -g -O0
else
  CFLAGS := $(CFLAGS) -Oz
endif

# Targets

# Build executable
$(NAME): $(MAIN_OBJS) $(PARSER_OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) $(FUSE_LDFLAGS) -o $(BIN_DIR)/$@ $(patsubst %, $(BUILD_DIR)/%, $(MAIN_OBJS)) $(PARSER_OBJS)

# Build object files and third-party libraries
$(MAIN_OBJS): $(PARSER_OBJS) | dir
	@mkdir -p $(BUILD_DIR)/$(@D)
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS) -o $(BUILD_DIR)/$@ -c $*.c

# Build flex/bison parser
$(BISON_C) $(BISON_H): $(BISON_SRC) | dir
	@mkdir -p $(BUILD_DIR)/$(<D)
	$(YACC) -d -Wcounterexamples -o $(BISON_C) $(BISON_SRC)

$(FLEX_C): $(FLEX_SRC) $(BISON_H) | dir
	$(LEX) -o $(FLEX_C) $(FLEX_SRC)

$(BUILD_DIR)/$(SRC_DIR)/parser.yy.o: $(FLEX_C)
	$(CC) $(CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

$(BUILD_DIR)/$(SRC_DIR)/parser.tab.o: $(BISON_C)
	$(CC) $(CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

# Run CUnit tests
test: dir
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) -lcunit -o $(BIN_DIR)/$(NAME)_test $(TESTS_DIR)/*.c
	$(BIN_DIR)/$(NAME)_test

# Run linter on source directories
lint:
	$(LINTER) --config-file=.clang-tidy $(MAIN_SRC) -- $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS)

# Run formatter on source directories
format:
	$(FORMATTER) -style=file -i $(MAIN_SRC)

# Run valgrind memory checker on executable
check: $(NAME)
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $(BIN_DIR)/$< --help
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $(BIN_DIR)/$< --version
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $(BIN_DIR)/$< -v

# Setup dependencies for build and development
setup:
	@# Update apt and upgrade packages
	sudo apt update
	sudo DEBIAN_FRONTEND=noninteractive apt upgrade -y

	@# Install OS dependencies
	sudo apt install -y bash libarchive-tools lsb-release wget software-properties-common gnupg

	@# Install LLVM tools required for building the project
	wget https://apt.llvm.org/llvm.sh
	@chmod +x llvm.sh
	sudo ./llvm.sh 18
	@rm llvm.sh

	@# Install Clang development tools
	sudo apt install -y clang-tools-18 clang-format-18 clang-tidy-18 valgrind bear
	sudo apt install -y libcunit1 libcunit1-doc libcunit1-dev
	sudo apt autoremove -y

	@# TODO Add build

# Setup build and bin directories
dir:
	@mkdir -p $(BUILD_DIR) $(BIN_DIR)

# Clean build and bin directories
clean:
	rm -rf $(BUILD_DIR) $(BIN_DIR)

# Run bear to generate compile_commands.json
bear:
	bear -- make $(NAME)

.PHONY: test lint format check setup dir clean bear
