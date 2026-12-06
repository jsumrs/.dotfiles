export ZDOTDIR="$HOME/.config/zsh"
export MYVIMRC="$HOME/.config/vim/vimrc"

# ~/.zshenv, shared by the Mac, WSL, and native Linux. Everything here is Linux-only.
if [[ $OSTYPE == linux* ]]; then
  # Ubuntu's /etc/zsh/zshrc runs compinit before ~/.zshrc does. ~/.zshrc runs it itself (after adding
  # ~/.zsh/completions to fpath), and two runs with different fpaths rebuild the cache on every start.
  skip_global_compinit=1

  # On WSL only: WSL adds ~27 Windows folders (/mnt/c/...) to PATH. Reading them is slow (~0.6 s
  # whenever zsh builds its command list) and they only duplicate Linux tools. Drop them all, then
  # keep only C:\Windows (explorer.exe) and System32 (clip.exe). Windows programs still need the .exe suffix.
  if [[ -d /mnt/c ]]; then
    path=(${path:#/mnt/*} /mnt/c/Windows /mnt/c/Windows/System32)
  fi
fi
