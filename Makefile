# Project Settings
debug ?= 1
NAME := stardewfs
SRC_DIR := src
BUILD_DIR := build
INCLUDE_DIR := include
LIB_DIR := lib
TESTS_DIR := tests
BIN_DIR := bin

.DEFAULT_GOAL := $(BIN_DIR)/$(NAME)

# libfuse build targets
FUSE_DIR := $(LIB_DIR)/libfuse
FUSE_BUILD := $(FUSE_DIR)/build
FUSE_LIB := $(FUSE_DIR)/build/lib/libfuse3.so

# libxml2 build targets
XML_DIR := $(LIB_DIR)/libxml2
XML_BUILD := $(XML_DIR)/build
XML_LIB := $(XML_DIR)/build/libxml2.so

# libexpat build targets
EXPAT_DIR := $(LIB_DIR)/libexpat/expat
EXPAT_BUILD := $(EXPAT_DIR)/build
EXPAT_LIB := $(EXPAT_DIR)/build/libexpat.a

# Main and testing build targets
MAIN_SRC := $(wildcard $(SRC_DIR)/*.c) $(wildcard $(INCLUDE_DIR)/*.h) $(wildcard $(TESTS_DIR)/*.c)
MAIN_OBJS := $(patsubst $(SRC_DIR)/%.c, $(BUILD_DIR)/$(SRC_DIR)/%.o, $(wildcard $(SRC_DIR)/*.c))
HEADERS := $(wildcard $(INCLUDE_DIR)/*.h)

TEST_OBJS := $(patsubst $(TESTS_DIR)/%.c, $(BUILD_DIR)/$(TESTS_DIR)/%.o, $(wildcard $(TESTS_DIR)/*.c))
SRC_OBJS_NO_MAIN := $(filter-out $(BUILD_DIR)/$(SRC_DIR)/$(NAME).o, $(MAIN_OBJS))

# Compiler settings
CC := clang-18
LINTER := clang-tidy-18
FORMATTER := clang-format-18

# Ensure all important directories exist
$(shell mkdir -p $(BIN_DIR) $(BUILD_DIR)/$(SRC_DIR) $(BUILD_DIR)/$(TESTS_DIR) $(LIB_DIR))

CFLAGS := -std=gnu23 -D _GNU_SOURCE -D __STDC_WANT_LIB_EXT1__ -Wall -Wextra -pedantic -MMD -MP
INCLUDEFLAGS := -I$(INCLUDE_DIR) -I$(BUILD_DIR)/$(SRC_DIR)
LDFLAGS := -lm
-include $(MAIN_OBJS:.o=.d)

# Extra FUSE flags for compilation and linking
FUSE_CFLAGS  := -I$(FUSE_DIR)/include \
								-I$(FUSE_BUILD) \
								-D_FILE_OFFSET_BITS=64
FUSE_LDFLAGS := -L$(FUSE_BUILD)/lib \
								-Wl,-rpath,$(abspath $(FUSE_BUILD)/lib) \
								-lfuse3

XML_CFLAGS 	:= -I$(XML_DIR)/include \
							 -I$(XML_BUILD)/include
XML_LDFLAGS := -L$(XML_BUILD) \
							 -Wl,-rpath,$(abspath $(XML_BUILD)) \
							 -lxml2

EXPAT_CFLAGS 	:= -I$(EXPAT_DIR)/lib \
								 -I$(EXPAT_BUILD)
EXPAT_LDFLAGS := -L$(EXPAT_BUILD) \
								 -Wl,-rpath,$(abspath $(EXPAT_BUILD)) \
								 -lexpat

ifeq ($(debug), 1)
  CFLAGS := $(CFLAGS) -g -O0
else
  CFLAGS := $(CFLAGS) -Oz
endif

# Targets

# Build executable
$(BIN_DIR)/$(NAME): $(MAIN_OBJS)
	$(CC) $(CFLAGS) -o $@ $(MAIN_OBJS) $(LDFLAGS) $(FUSE_LDFLAGS) $(XML_LDFLAGS) $(EXPAT_LDFLAGS)

# Build object files and third-party libraries
$(BUILD_DIR)/$(SRC_DIR)/%.o: $(SRC_DIR)/%.c $(HEADERS) $(FUSE_LIB) $(XML_LIB) $(EXPAT_LIB)
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(XML_CFLAGS) $(EXPAT_CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

# Run CUnit tests
test: $(BIN_DIR)/$(NAME)_test
	$(BIN_DIR)/$(NAME)_test

$(BIN_DIR)/$(NAME)_test: $(TEST_OBJS) $(SRC_OBJS_NO_MAIN) $(FUSE_LIB) $(XML_LIB) $(EXPAT_LIB)
	$(CC) $(CFLAGS) -o $@ $(TEST_OBJS) $(SRC_OBJS_NO_MAIN) -lcunit $(LDFLAGS) $(FUSE_LDFLAGS) $(XML_LDFLAGS) $(EXPAT_LDFLAGS)

$(BUILD_DIR)/$(TESTS_DIR)/%.o: $(TESTS_DIR)/%.c $(HEADERS) $(FUSE_LIB) $(XML_LIB) $(EXPAT_LIB)
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $(XML_CFLAGS) $(EXPAT_CFLAGS) $(INCLUDEFLAGS) -o $@ -c $<

# Run linter on source directories
lint:
	$(LINTER) --config-file=.clang-tidy $(MAIN_SRC) -- $(CFLAGS) $(FUSE_CFLAGS) $(XML_CFLAGS) $(EXPAT_CFLAGS) $(INCLUDEFLAGS)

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

$(FUSE_DIR)/meson.build $(XML_DIR)/meson.build $(EXPAT_DIR)/CMakeLists.txt:
	git submodule update --init --recursive

$(FUSE_LIB): $(FUSE_BUILD)/build.ninja
	ninja -C $(FUSE_BUILD)

$(FUSE_BUILD)/build.ninja: $(FUSE_DIR)/meson.build
	meson setup --reconfigure \
		--prefix=$(abspath $(FUSE_BUILD)) \
		$(FUSE_BUILD) \
		$(FUSE_DIR)

$(XML_LIB): $(XML_BUILD)/build.ninja
	ninja -C $(XML_BUILD)

$(XML_BUILD)/build.ninja: $(XML_DIR)/meson.build
	meson setup --reconfigure \
		-Dminimum=true \
		-Doutput=enabled \
		-Dreader=enabled \
		-Dregexps=enabled \
		-Dwriter=enabled \
		-Dxpath=enabled \
		--prefix=$(abspath $(XML_BUILD)) \
		$(XML_BUILD) \
		$(XML_DIR)

$(EXPAT_LIB): $(EXPAT_BUILD)/Makefile
	cmake --build $(EXPAT_BUILD)

$(EXPAT_BUILD)/Makefile: $(EXPAT_DIR)/CMakeLists.txt
	cmake -S $(EXPAT_DIR) -B $(EXPAT_BUILD) \
		-DCMAKE_BUILD_TYPE=Release \
		-DEXPAT_BUILD_TOOLS=OFF \
		-DEXPAT_BUILD_TESTS=OFF \
		-DEXPAT_BUILD_EXAMPLES=OFF \
		-DEXPAT_SHARED_LIBS=OFF

# Clean build and bin directories
clean:
	rm -rf $(BUILD_DIR) $(BIN_DIR)

clean-all: clean
	ninja -C $(XML_BUILD) clean
	ninja -C $(FUSE_BUILD) clean
	cmake --build $(EXPAT_BUILD) --target clean

# Run bear to generate compile_commands.json, have to clean to get compilation
bear:
	make clean
	bear -- make $(BIN_DIR)/$(NAME)

# Add phony target for convenience
$(NAME): $(BIN_DIR)/$(NAME)
.PHONY: test lint format check setup clean clean-all bear $(NAME)
