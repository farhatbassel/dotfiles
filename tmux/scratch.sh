#!/bin/sh
# Attach to (or create) the persistent scratch session inside a tmux popup
TMUX= exec tmux new-session -A -s scratch \; set status off
