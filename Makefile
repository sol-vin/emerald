# =============================================================================
# Emerald - Godot LibVLC Addon Makefile
# =============================================================================

ADDON_NAME      ?= emerald
ADDON_DIR       = addons/$(ADDON_NAME)
ADDON_BIN_DIR   = $(ADDON_DIR)/bin

ifeq ($(OS),Windows_NT)
	PLATFORM        = windows
	SO_EXT          = dll
	EXE_EXT         = .exe
	GODOT           ?= $(if $(wildcard ./godot.exe),./godot.exe,$(if $(wildcard ../libgodot/godot.exe),../libgodot/godot.exe,$(if $(wildcard ../godot.exe),../godot.exe,godot.exe)))
	LINK_FLAGS      ?= /DLL /ENTRY:_DllMainCRTStartup /EXPORT:crystal_godot_init
else
	UNAME_S := $(shell uname -s 2>/dev/null)
	ifeq ($(UNAME_S),Darwin)
		PLATFORM        = macos
		SO_EXT          = dylib
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -dynamiclib
	else
		PLATFORM        = linux
		SO_EXT          = so
		EXE_EXT         =
		GODOT           ?= $(if $(wildcard ./godot),./godot,$(if $(wildcard ../godot),../godot,godot))
		LINK_FLAGS      ?= -shared
	endif
endif

ENTRY           ?= src/main.cr
LAPIS           ?= $(if $(wildcard ./bin/lapis$(EXE_EXT)),./bin/lapis$(EXE_EXT),$(if $(wildcard ../bin/lapis$(EXE_EXT)),../bin/lapis$(EXE_EXT),$(if $(wildcard ../../bin/lapis$(EXE_EXT)),../../bin/lapis$(EXE_EXT),$(if $(wildcard ./lib/lapis/bin/lapis$(EXE_EXT)),./lib/lapis/bin/lapis$(EXE_EXT),lapis$(EXE_EXT)))))
GAME_LIB        = $(ADDON_BIN_DIR)/game.$(SO_EXT)
BRIDGE_SRC      = ../bin/crystal_bridge.$(SO_EXT)
SOURCE_DIR      = $(if $(wildcard ../src),../src,lib)

CRYSTAL_FLAGS   =
ifeq ($(strip $(RELEASE)),1)
	CRYSTAL_FLAGS += --release
endif

.PHONY: all build deps bridge extension_list addons project_bindings project-bindings bindings package package_addon package-addon export export_release export-release rebuild run editor run_editor run-editor test spec clean help

all: dirs deps bridge extension_list addons project_bindings build
	@echo ===================================================================
	@echo   Emerald Godot Addon '$(ADDON_NAME)' built successfully!
	@echo   Run 'make editor' to test in editor or 'make package' to create zip.
	@echo ===================================================================

dirs:
	@$(LAPIS) dirs

deps: dirs
	@$(LAPIS) deps -t $(ADDON_BIN_DIR)
ifeq ($(OS),Windows_NT)
	@powershell -NoProfile -Command "if (Test-Path 'C:\Program Files\VideoLAN\VLC\libvlc.dll') { Copy-Item 'C:\Program Files\VideoLAN\VLC\libvlc.dll', 'C:\Program Files\VideoLAN\VLC\libvlccore.dll' -Destination '$(ADDON_BIN_DIR)' -Force; Write-Host '[Addon] Copied LibVLC runtime DLLs to $(ADDON_BIN_DIR)' }"
endif

bridge: dirs
	@$(LAPIS) sync

extension_list: dirs
	@$(LAPIS) sync

addons: dirs
	@$(LAPIS) sync --addons-only

project_bindings project-bindings: dirs
	@echo [Addon] Dumping project custom GDScript and plugin nodes...
	@$(LAPIS) bind project -p .

bindings: project_bindings

build: dirs deps bridge extension_list addons project_bindings
	@echo [Addon] Compiling $(GAME_LIB) from $(ENTRY)...
	@$(LAPIS) build -e $(ENTRY) -o $(GAME_LIB) -l '$(LINK_FLAGS)' $(if $(filter 1,$(RELEASE)),-r,) -s $(SOURCE_DIR) --flags '-Dlibgodot_addon'
	@$(LAPIS) sync

package package_addon package-addon: all
	@echo [Addon] Packaging distributable zip for '$(ADDON_NAME)'...
	@$(LAPIS) package addon -p . -n $(ADDON_NAME) $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

export: package

export_release export-release:
	@echo [Addon] Packaging release optimized distributable zip for '$(ADDON_NAME)'...
	@$(MAKE) package RELEASE=1

rebuild: clean all

editor: all
	@echo [Addon] Launching Godot Editor to test addon...
	$(GODOT) --editor --path .

run: all
	@echo [Addon] Running Godot project with addon...
	$(GODOT) --path .

run_editor run-editor: all
	@$(LAPIS) editor -p . $(if $(or $(QUIT),$(QUIT_AFTER)),--quit-after $(or $(QUIT),$(QUIT_AFTER)),)

test spec:
	crystal spec

clean:
	@$(LAPIS) clean

help:
	@echo ===================================================================
	@echo   Emerald - LibVLC Addon Build and Export Commands
	@echo ===================================================================
	@echo   make                Build addon library and sync dependencies
	@echo   make build          Compile addon Crystal library (game.$(SO_EXT))
	@echo   make project-bindings Generate typed Crystal wrappers for GDScript nodes
	@echo   make package        Create redistributable zip in dist/
	@echo   make export-release Build optimized release zip in dist/
	@echo   make editor         Launch Godot Editor with addon loaded
	@echo   make run            Run local project with Godot
	@echo   make spec           Run Crystal test suite
	@echo   make clean          Remove built binaries and distribution zips
	@echo ===================================================================

# --- Lapis WebAssembly & Android Targets ---
.PHONY: web wasm build-web package_web package-web
web wasm build-web:
	@$(LAPIS) build web -p . $(if $(filter 1,$(RELEASE)),-r,) $(if $(filter 1,$(FORCE)),-F,) $(if $(filter 1,$(THREADS)),--threads,)

package_web package-web: web
	@$(LAPIS) package addon -p . -n emerald --platform web $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)

.PHONY: android build-android package_android package-android
android build-android:
	@$(LAPIS) build android -p . --abi="$(or $(ABI),arm64-v8a,x86_64)" $(if $(filter 0,$(RELEASE)),,-r) $(if $(filter 1,$(FORCE)),-F,)

package_android package-android: android
	@$(LAPIS) package addon -p . -n emerald --platform android $(if $(TARGET_DIR),-t "$(TARGET_DIR)",)
