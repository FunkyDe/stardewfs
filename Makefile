# Project Settings
debug ?= 1
NAME := stardewfs
SRC_DIR := src
BUILD_DIR := build
INCLUDE_DIR := include
LIB_DIR := lib
TESTS_DIR := tests
BIN_DIR := bin

# Libfuse build targets
FUSE_BUILD := $(LIB_DIR)/libfuse/build
FUSE_LIB := $(FUSE_BUILD)/lib/libfuse3.so

MAIN_SRC := $(wildcard $(SRC_DIR)/*.c) $(wildcard $(INCLUDE_DIR)/*.h) $(wildcard $(TESTS_DIR)/*.c)
MAIN_OBJS := $(patsubst $(SRC_DIR)/%.c, $(BUILD_DIR)/$(SRC_DIR)/%.o, $(wildcard $(SRC_DIR)/*.c))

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
FUSE_DIR := $(LIB_DIR)/libfuse
FUSE_CFLAGS  := -I$(FUSE_DIR)/include \
                -I$(FUSE_BUILD) \
                -D_FILE_OFFSET_BITS=64
FUSE_LDFLAGS := -L$(FUSE_BUILD)/lib \
                -Wl,-rpath,$(abspath $(FUSE_BUILD)/lib) \
                -lfuse3

ifeq ($(debug), 1)
  CFLAGS := $(CFLAGS) -g -O0
else
  CFLAGS := $(CFLAGS) -Oz
endif

# Targets

# Build executable
$(NAME): $(MAIN_OBJS) $(PARSER_OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) $(FUSE_LDFLAGS) -o $(BIN_DIR)/$@ $(MAIN_OBJS) $(PARSER_OBJS)

# Build object files and third-party libraries
$(BUILD_DIR)/$(SRC_DIR)/%.o: $(SRC_DIR)/%.c $(PARSER_OBJS) $(FUSE_LIB) | dir
	@mkdir -p $(@D)
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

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
test: $(FUSE_LIB) $(PARSER_OBJS) | dir
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS) -lcunit $(LDFLAGS) $(FUSE_LDFLAGS) \
		-o $(BIN_DIR)/$(NAME)_test \
		$(TESTS_DIR)/*.c $(filter-out $(SRC_DIR)/$(NAME).c, $(wildcard $(SRC_DIR)/*.c)) $(PARSER_OBJS)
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
setup: $(FUSE_LIB)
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

$(FUSE_LIB): $(FUSE_BUILD)/build.ninja
	ninja -C $(FUSE_BUILD)

$(FUSE_BUILD)/build.ninja: $(FUSE_DIR)/meson.build | dir
	meson setup --reconfigure \
		--prefix=$(abspath $(FUSE_BUILD)) \
		--libdir=$(abspath $(FUSE_BUILD))/lib \
		$(FUSE_BUILD) \
		$(FUSE_DIR)

$(FUSE_DIR)/meson.build:
	git submodule update --init --recursive

# Setup build and bin directories
dir:
	@mkdir -p $(BIN_DIR)
	@mkdir -p $(FUSE_BUILD)

# Clean build and bin directories
clean:
	rm -rf $(BUILD_DIR) $(BIN_DIR)

cleanfuse:
	rm -rf $(FUSE_BUILD)

# Run bear to generate compile_commands.json, have to clean to get compilation
bear:
	make clean
	bear -- make $(NAME)

.PHONY: test lint format check setup dir clean cleanfuse bear
