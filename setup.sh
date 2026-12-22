#!/usr/bin/env bash
set -eo pipefail

install_tool() {
    local tool=$1
    local -a elevate=()
    if [[ $(uname -s) == Darwin ]]; then
        if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif ! command -v brew >/dev/null; then
            local installer
            installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
            /bin/bash -c "$installer"
            eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
        fi
        brew install "$tool"
        return
    fi

    if (( EUID != 0 )); then elevate=(sudo); fi
    if command -v apt-get >/dev/null; then
        "${elevate[@]}" apt-get update
        "${elevate[@]}" apt-get install -y "$tool"
    elif command -v dnf >/dev/null; then
        "${elevate[@]}" dnf install -y "$tool"
    elif command -v pacman >/dev/null; then
        if [[ $tool == gh ]]; then tool=github-cli; fi
        "${elevate[@]}" pacman -S --needed --noconfirm "$tool"
    else
        echo "Install $tool and rerun this command." >&2
        exit 1
    fi
}

main() {
    local dir="$HOME/rice" https=https://github.com/fderop/rice.git
    local ssh=git@github.com:fderop/rice.git url origin
    local -a options=()
    local use_gh=false
    cd "$HOME"

    if ! git --version >/dev/null 2>&1; then install_tool git; fi
    if [[ -e $dir ]]; then
        if [[ ! -d $dir/.git || $(git -C "$dir" branch --show-current) != main ||
              -n $(git -C "$dir" status --porcelain) ]]; then
            echo "Expected a clean main checkout at $dir. Left it untouched." >&2
            exit 1
        fi
        cd "$dir"
        origin=$(git -C "$dir" config remote.origin.url)
        case "${origin%.git}" in
            "${https%.git}"|"${ssh%.git}") ;;
            *) echo "Unexpected origin at $dir. Left it untouched." >&2; exit 1 ;;
        esac
    fi

    # Older setups rewrite all GitHub HTTPS URLs to SSH.
    local keep_https="url.$https.insteadOf=$https"
    if GIT_TERMINAL_PROMPT=0 git -c "$keep_https" ls-remote --exit-code "$https" refs/heads/main >/dev/null 2>&1; then
        url=$https
    elif GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=5' \
        git ls-remote --exit-code "$ssh" refs/heads/main >/dev/null 2>&1; then
        url=$ssh
    else
        if ! command -v gh >/dev/null; then install_tool gh; fi
        if ! gh api repos/fderop/rice --silent 2>/dev/null; then
            echo "Sign in to GitHub with access to fderop/rice. You can open the link on another device."
            echo "GitHub CLI saves your login on this machine. Continue only on a trusted machine."
            gh auth login --hostname github.com --git-protocol https --web
        fi
        url=$https
        use_gh=true
        options+=(-c 'credential.https://github.com.helper=' -c 'credential.https://github.com.helper=!gh auth git-credential')
    fi

    if [[ $url == "$https" ]]; then options+=(-c "$keep_https"); fi
    if [[ ! -d $dir ]]; then
        git "${options[@]}" clone --branch main "$url" "$dir"
    else
        git -C "$dir" "${options[@]}" fetch "$url" refs/heads/main:refs/remotes/origin/main
        git -C "$dir" merge --ff-only FETCH_HEAD
        if [[ $(git -C "$dir" rev-parse HEAD) != $(git -C "$dir" rev-parse FETCH_HEAD) ]]; then
            echo "Local commits on main. Stopped before setup." >&2
            exit 1
        fi
        git -C "$dir" remote set-url origin "$url"
    fi

    cd "$dir"
    if [[ $url == "$https" ]]; then
        git config --local "url.$https.insteadOf" "$https"
    fi
    if [[ $use_gh == true ]]; then
        git config --local --replace-all credential.https://github.com.helper ""
        git config --local --add credential.https://github.com.helper '!gh auth git-credential'
    fi
    exec bash ./setup.sh
}

main "$@"
