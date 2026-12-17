
# ---- PATH ----
export PATH="$HOME/.local/bin:$PATH"
export BUN_INSTALL="$HOME/.bun" 
export PATH="$BUN_INSTALL/bin:$PATH" 

# opencode + llama.cpp (local)
export PATH="$HOME/.opencode/bin:/usr/local/cuda/bin:$PATH"
export LD_LIBRARY_PATH="$HOME/.local/lib:$LD_LIBRARY_PATH"

if [[ $OSTYPE == darwin* ]]; then
  #macos stuff
else
  export PATH="$PATH:/snap/bin"
  . "$HOME/.cargo/env"
fi

# ---- .NET ----
# Mac: the official installer lives in /usr/local/share/dotnet.
# WSL: no DOTNET_ROOT needed; the apt install registers itself in /etc/dotnet/install_location.
[[ $OSTYPE == darwin* ]] && export DOTNET_ROOT=/usr/local/share/dotnet
export DOTNET_CLI_TELEMETRY_OPTOUT=1

# ---- Aliases ----
if [[ $OSTYPE == darwin* ]]; then
  alias ls='ls -G'
  alias st='swift test'
else
  alias ls='ls --color=auto'
fi
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias df='df -h'
alias rm='rm -i'

if [[ -f "../aliases" ]]; then
    . ../aliases
fi

# ---- History ----
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_DUPS SHARE_HISTORY

# ---- Completion ----
# ~/.zsh/completions holds generated completion files. _dotnet comes from
# `dotnet completions script zsh`; regenerate it after upgrading the .NET SDK.
# fpath must be set before compinit runs, or the files aren't found.
fpath=(~/.zsh/completions $fpath)
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select                        # arrow-key menu on Tab
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' # case-insensitive matching

# ---- Tools (skipped where not installed) ----
command -v fzf >/dev/null && source <(fzf --zsh)             # Ctrl-R history search, Ctrl-T file picker
command -v zoxide >/dev/null && eval "$(zoxide init zsh)"

# ---- Prompt (Linux Mint style: green user@host, blue path) ----
PROMPT='%F{green}%n@%m%f:%F{blue}%~%f%(!.#.$) '


# ---- Plugins (Mac: brew install, WSL: apt install zsh-autosuggestions zsh-syntax-highlighting) ----
# Guarded so the shell starts cleanly where they aren't installed.
# Syntax highlighting must be sourced last: it wraps the key bindings that exist when it loads.
if [[ $OSTYPE == darwin* ]]; then _zsh_plugins=/opt/homebrew/share; else _zsh_plugins=/usr/share; fi
[[ -r $_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
    source $_zsh_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[[ -r $_zsh_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
    source $_zsh_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
unset _zsh_plugins

# ---- llama.cpp (local) ----
# ---- OpenCode ----
# `oc "prompt"` runs opencode non-interactively and pages long output.
# -R keeps ANSI colors from opencode; add -F to auto-exit when output fits one screen.
function oc { opencode run "$@" | less -R }

function llama-up {
  llama-server \
    -hf bartowski/Qwen4-35B-A3B-GGUF:Q4_K_S \
    --fit on \
    -c 32768 \
    -np 1 \
    --no-mmproj \
    --jinja \
    --host 127.0.0.1 \
    --port 9931 \
    "$@"
}

function llama-down { pkill -TERM -f llama-server; }

function strata-up {
	strata launch \
	 --family qwen4-35b-a3b \
	 --model ud-q4_k_xl \
	 --context 64k \
	 --vision off \
	 --gpu-roles 1=main,0=helper \
	 "$@"
}

function strata-down { pkill -TERM -f strata; }
