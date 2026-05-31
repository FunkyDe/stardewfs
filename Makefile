# Project Settings
debug ?= 1
NAME := stardewfs
SRC_DIR := src
BUILD_DIR := build
INCLUDE_DIR := include
LIB_DIR := lib
TESTS_DIR := tests
BIN_DIR := bin

# libfuse build targets
FUSE_DIR := $(LIB_DIR)/libfuse
FUSE_BUILD := $(FUSE_DIR)/build
FUSE_LIB := $(FUSE_DIR)/build/lib/libfuse3.so

# xml.c build targets
XML_DIR := $(LIB_DIR)/xml.c
XML_BUILD := $(XML_DIR)/build
XML_LIB := $(XML_DIR)/build/libxml.a

MAIN_SRC := $(wildcard $(SRC_DIR)/*.c) $(wildcard $(INCLUDE_DIR)/*.h) $(wildcard $(TESTS_DIR)/*.c)
MAIN_OBJS := $(patsubst $(SRC_DIR)/%.c, $(BUILD_DIR)/$(SRC_DIR)/%.o, $(wildcard $(SRC_DIR)/*.c))

# Compiler settings
CC := clang-18
LINTER := clang-tidy-18
FORMATTER := clang-format-18

CFLAGS := -std=gnu23 -D _GNU_SOURCE -D __STDC_WANT_LIB_EXT1__ -Wall -Wextra -pedantic
INCLUDEFLAGS := -I$(INCLUDE_DIR) -I$(BUILD_DIR)/$(SRC_DIR)
LDFLAGS := -lm

# Extra FUSE flags for compilation and linking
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
$(BIN_DIR)/$(NAME): $(MAIN_OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) $(FUSE_LDFLAGS) -o $@ $(MAIN_OBJS)

# Build object files and third-party libraries
$(BUILD_DIR)/$(SRC_DIR)/%.o: $(SRC_DIR)/%.c $(FUSE_LIB) $(XML_LIB) | dir
	@mkdir -p $(@D)
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

# Run CUnit tests
$(BIN_DIR)/$(NAME)_test: $(FUSE_LIB) $(wildcard $(TESTS_DIR)/*.c) $(wildcard $(SRC_DIR)/*.c) | dir
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS) -lcunit $(LDFLAGS) $(FUSE_LDFLAGS) \
		-o $@ \
		$(TESTS_DIR)/*.c $(filter-out $(SRC_DIR)/$(NAME).c, $(wildcard $(SRC_DIR)/*.c))

test: $(BIN_DIR)/$(NAME)_test
	$(BIN_DIR)/$(NAME)_test

# Run linter on source directories
lint:
	$(LINTER) --config-file=.clang-tidy $(MAIN_SRC) -- $(CFLAGS) $(FUSE_CFLAGS) $(INCLUDEFLAGS)

# Run formatter on source directories
format:
	$(FORMATTER) -style=file -i $(MAIN_SRC)

# Run valgrind memory checker on executable
check: $(BIN_DIR)/$(NAME)
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $< --help
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $< --version
	sudo valgrind -s --leak-check=full --show-leak-kinds=all $< -v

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

$(FUSE_DIR)/meson.build $(XML_BUILD)/CMakeLists.txt:
	git submodule update --init --recursive

$(FUSE_LIB): $(FUSE_BUILD)/build.ninja
	ninja -C $(FUSE_BUILD)

$(FUSE_BUILD)/build.ninja: $(FUSE_DIR)/meson.build | dir
	meson setup --reconfigure \
		--prefix=$(abspath $(FUSE_BUILD)) \
		--libdir=$(abspath $(FUSE_BUILD))/lib \
		$(FUSE_BUILD) \
		$(FUSE_DIR)

$(XML_LIB): $(XML_BUILD)
	cmake -B $(XML_BUILD) -S $(XML_DIR)
	cmake --build $(XML_BUILD)

# Setup build and bin directories
dir:
	@mkdir -p $(BIN_DIR)
	@mkdir -p $(FUSE_BUILD)
	@mkdir -p $(XML_BUILD)

# Clean build and bin directories
clean:
	rm -rf $(BUILD_DIR) $(BIN_DIR)

clean-all: clean
	cmake --build $(XML_BUILD) --target clean
	ninja -C $(FUSE_BUILD) -t clean

# Run bear to generate compile_commands.json, have to clean to get compilation
bear:
	make clean
	bear -- make $(BIN_DIR)/$(NAME)

# Add phony target for convenience
$(NAME): $(BIN_DIR)/$(NAME)
.PHONY: test lint format check setup dir clean clean-all bear $(NAME)
