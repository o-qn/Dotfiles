# ~/.config/fish/config.fish

## Greeting
function fish_greeting
    if type -q fastfetch
        fastfetch
    end
end

## Environment & Pager
# Format man pages using bat
if type -q bat
    set -x MANROFFOPT "-c"
    set -x MANPAGER "sh -c 'col -bx | bat -l man -p'"
end

# Append common binary locations to PATH
fish_add_path ~/.local/bin ~/.cargo/bin

## Interactive Fuzzy Finding (fzf + fd + bat + eza + Noctalia theme) & zoxide
if status is-interactive
    if type -q fzf
        set -gx FZF_DEFAULT_OPTS "--height 45% --layout=reverse --border=rounded --info=inline"
        if test -f ~/.config/fzf/themes/noctalia.fish
            source ~/.config/fzf/themes/noctalia.fish
        end
        if type -q fd
            set -gx FZF_DEFAULT_COMMAND "fd --type f --hidden --follow --exclude .git"
            set -gx FZF_CTRL_T_COMMAND "$FZF_DEFAULT_COMMAND"
            set -gx FZF_ALT_C_COMMAND "fd --type d --hidden --follow --exclude .git"
        end
        if type -q bat
            set -gx FZF_CTRL_T_OPTS "--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
        end
        if type -q eza
            set -gx FZF_ALT_C_OPTS "--preview 'eza --tree --color=always --icons=always --level=2 {}'"
        end
        fzf --fish | source
    end
    if type -q zoxide
        zoxide init fish | source
    end
end

# Source ~/.fish_profile if present
if test -f ~/.fish_profile
    source ~/.fish_profile
end

# Prune orphaned Tide per-PID universal prompt vars left by killed shells
if status is-interactive
    for var in (set -U --names | string match -r '^_tide_prompt_[0-9]+$')
        set -l pid (string replace '_tide_prompt_' '' -- $var)
        if not test -d "/proc/$pid"
            set -eU $var
        end
    end
end

## CachyOS Bang-Bang Functions (enables !! and !$)
function __history_previous_command
    switch (commandline -t)
        case "!"
            commandline -t $history[1]
            commandline -f repaint
        case "*"
            commandline -i !
    end
end

function __history_previous_command_arguments
    switch (commandline -t)
        case "!"
            commandline -t ""
            commandline -f history-token-search-backward
        case "*"
            commandline -i '$'
    end
end

if [ "$fish_key_bindings" = fish_vi_key_bindings ]
    bind -Minsert ! __history_previous_command
    bind -Minsert '$' __history_previous_command_arguments
else
    bind ! __history_previous_command
    bind '$' __history_previous_command_arguments
end

## Utility Functions
# Fish command history with timestamps
function history
    builtin history --show-time='%F %T ' $argv
end

# Quick file backup: `backup filename.txt` creates `filename.txt.bak`
function backup --argument filename
    cp $filename $filename.bak
end

# Safe directory copy
function copy
    set count (count $argv | tr -d \n)
    if test "$count" = 2; and test -d "$argv[1]"
        set from (echo $argv[1] | trim-right /)
        set to (echo $argv[2])
        command cp -r $from $to
    else
        command cp $argv
    end
end

## Aliases
# Replace ls with eza (when available)
if type -q eza
    alias ls='eza -al --color=always --group-directories-first --icons=always'
    alias la='eza -a --color=always --group-directories-first --icons=always'
    alias ll='eza -l --color=always --group-directories-first --icons=always'
    alias lt='eza -aT --color=always --group-directories-first --icons=always'
    alias l.="eza -a | grep -e '^\.'"
end

# Quick directory traversal
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias ......='cd ../../../../..'

# Distro-agnostic package & bootloader helpers (CachyOS/Arch + Fedora/Nobara)
function update --description "Upgrade system packages"
    if type -q paru
        paru -Syu $argv
    else if type -q yay
        yay -Syu $argv
    else if type -q pacman
        sudo pacman -Syu $argv
    else if type -q dnf
        sudo dnf upgrade --refresh $argv
    else
        echo "No supported package manager found." >&2
        return 1
    end
end

function cleanup --description "Remove orphaned packages and trim package cache"
    if type -q pacman
        set -l orphans (pacman -Qdtq 2>/dev/null)
        if test (count $orphans) -gt 0
            sudo pacman -Rns $orphans
        else
            echo "No orphaned packages found."
        end
        if type -q paccache
            sudo paccache -r
        end
    else if type -q dnf
        sudo dnf autoremove $argv
    else
        echo "No supported package manager found." >&2
        return 1
    end
end

function grubup --description "Regenerate GRUB configuration"
    if type -q grub-mkconfig; and test -d /boot/grub
        sudo grub-mkconfig -o /boot/grub/grub.cfg
    else if type -q grub2-mkconfig; and test -d /boot/grub2
        sudo grub2-mkconfig -o /boot/grub2/grub.cfg
    else
        echo "GRUB config directory not found (system may use Limine or systemd-boot)." >&2
        return 1
    end
end

# System utilities
alias jctl="journalctl -p 3 -xb"
alias psmem='ps auxf | sort -nr -k 4'
alias psmem10='ps auxf | sort -nr -k 4 | head -10'
alias tarnow='tar -acf '
alias untar='tar -zxvf '
alias wget='wget -c '
alias grep='grep --color=auto'
alias tb='nc termbin.com 9999'

## Network Tuning (5G / Bufferbloat Control)
function net-tune --description "Limit CAKE for gaming latency (default: 70mbit up / 400mbit down)"
    ~/.local/bin/net-toggle tune $argv
end

function net-reset --description "Remove speed limits while keeping CAKE + ifb0 unlimited"
    ~/.local/bin/net-toggle reset
end

function net-status --description "Show active congestion control, MTU, and CAKE limits"
    ~/.local/bin/net-toggle status
end
