#!/bin/sh

export PATH="${MISE_DATA_DIR:-$HOME/.local/share/mise}/shims:$PATH"

rg --files --hidden --no-ignore --null --glob-case-insensitive \
  -g '*.{png,jpg,jpeg,webp,gif}' \
  -g '!**/.git/**' -g '!**/node_modules/**' |
  fzf --read0 --prompt 'Images> ' \
    --header 'Select an image to preview; Esc to close' \
    --preview-window 'right:65%' \
    --preview 'chafa --passthrough tmux --size "${FZF_PREVIEW_COLUMNS}x${FZF_PREVIEW_LINES}" -- {} && printf "\n"'
