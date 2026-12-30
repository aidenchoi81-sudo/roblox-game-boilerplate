#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
types="${GLOBAL_TYPES:-../../globalTypes.d.luau}"
stylua --config-path ../../.stylua.toml src tests scripts
rojo sourcemap default.project.json --output sourcemap.json
luau-lsp analyze --definitions="$types" --sourcemap=sourcemap.json --base-luaurc=../../.luaurc src
mkdir -p build
rojo build default.project.json --output build/FreezeGallery.rbxl
lune run scripts/bake.luau
