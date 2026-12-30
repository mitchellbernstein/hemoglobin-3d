PATH := $(HOME)/.local/blood:$(PATH)

BLOOD ?= blood
CC ?= cc
CFLAGS ?= -std=c11 -O2 -Wall -Wextra -Werror
LDFLAGS ?= -lm -lpthread -ldl
WASM_TARGET ?= wasm32-unknown-unknown
BUILD_DIR := build

.PHONY: all check test codegen staticlib c-host wasm render bench mac-demo clean

all: check test staticlib c-host wasm

check:
	$(BLOOD) check

test:
	$(BLOOD) test --release

codegen:
	$(BLOOD) run --release -- codegen --out-dir generated

staticlib:
	@mkdir -p $(BUILD_DIR)
	$(BLOOD) build --release --emit staticlib --emit-header generated/hemo.h -o $(BUILD_DIR)/libhemoglobin.a

c-host: staticlib
	$(CC) $(CFLAGS) -Igenerated c-host/smoke_host.c $(BUILD_DIR)/libhemoglobin.a $(LDFLAGS) -o $(BUILD_DIR)/smoke_host
	./$(BUILD_DIR)/smoke_host

wasm:
	@mkdir -p web
	$(BLOOD) build --release --emit cdylib --target $(WASM_TARGET) -o web/hemoglobin.wasm
	@echo "web/hemoglobin.wasm gzipped bytes: $$(gzip -c web/hemoglobin.wasm | wc -c)"

render:
	@mkdir -p docs/assets
	$(BLOOD) run --release -- render --out docs/assets/meadow_hero.png --width 1280 --height 720
	$(BLOOD) run --release -- avatar-grid --out docs/assets/avatar_grid.png --width 1280 --height 720 --seed 1337

bench:
	$(BLOOD) run --release -- bench

mac-demo:
	./scripts/run-mac-demo.sh

clean:
	rm -rf $(BUILD_DIR) tmp apple/.build apple/Frameworks
