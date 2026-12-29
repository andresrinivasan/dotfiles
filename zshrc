
# Kiro CLI pre block. Keep at the top of this file.
# [[ -f "${HOME}/Library/Application Support/kiro-cli/shell/zshrc.pre.zsh" ]] && builtin source "${HOME}/Library/Application Support/kiro-cli/shell/zshrc.pre.zsh"

# Lines configured by zsh-newuser-install
setopt autocd
setopt beep
bindkey -e
# End of lines configured by zsh-newuser-install

setopt ignore_eof

## History config. See https://postgresqlstan.github.io/cli/zsh-history-options/
if [[ -n "$GHOSTTY_QUICK_TERMINAL" ]]; then
  HISTFILE=${ZDOTDIR:-~}/.zsh_history_overlay
else
  HISTFILE=${ZDOTDIR:-~}/.zsh_history
fi
SAVEHIST=9000
HISTSIZE=9999                   # set HISTSIZE > SAVEHIST
setopt EXTENDED_HISTORY         # include timestamp
setopt HIST_BEEP                # beep if attempting to access a history entry which isn’t there
setopt HIST_EXPIRE_DUPS_FIRST   # trim dupes first if history is full
setopt HIST_FIND_NO_DUPS        # do not display previously found command
setopt HIST_IGNORE_DUPS         # do not save duplicate of prior command
setopt HIST_IGNORE_SPACE        # do not save if line starts with space
setopt HIST_NO_STORE            # do not save history commands
setopt HIST_REDUCE_BLANKS       # strip superfluous blanks
setopt INC_APPEND_HISTORY       # don’t wait for shell to exit to save history lines
setopt SHARE_HISTORY            # share history

# setopt HIST_ALLOW_CLOBBER       # related to shell clobber setting
# setopt HIST_IGNORE_ALL_DUPS     # remove old event if new one is a duplicate
# setopt HIST_LEX_WORDS           # related to how white space is saved
# setopt HIST_NO_FUNCTIONS        # do not save function commands
# setopt HIST_SAVE_NO_DUPS        # omit older duplicates of newer commands
# setopt HIST_SUBST_PATTERN       # use pattern matching for substitutions
# setopt HIST_VERIFY              # expand command line without executing it

# Added by compinstall
zstyle :compinstall filename ${ZDOTDIR:-~}/.zshrc

## OrbStack's ~/.zprofile hook adds its completions to fpath only in login shells,
## so add them here too. (N) drops the entry if OrbStack isn't installed.
## fpath must be final before antidote load, whose last plugin runs compinit.
fpath=(/Applications/OrbStack.app/Contents/Resources/completions/zsh(N) $fpath)

## uv's completion script is ~540 KB, so sourcing it costs ~10 ms per shell. Cache it as an
## fpath function instead, which compinit autoloads on first `uv <Tab>`. Regenerate if the
## cache is >1 day old or missing. The (#q...) glob needs extendedglob, which zprofile sets only
## for login shells and the completion plugin sets only after this point.
setopt extendedglob
_comp_cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions
if command -v uv >/dev/null; then
  if [[ ! -s "$_comp_cache_dir/_uv" ]] || [[ -n "$_comp_cache_dir/_uv"(#qN.mh+24) ]]; then
    mkdir -p "$_comp_cache_dir"
    command uv generate-shell-completion zsh > "$_comp_cache_dir/_uv" 2>/dev/null
  fi
fi
fpath=($_comp_cache_dir(N) $fpath)
unset _comp_cache_dir

typeset -U PATH path FPATH fpath ## Only keep first occurance

## Copied from https://github.com/mattmc3/antidote
if ! [[ -e ${ZDOTDIR:-~}/.antidote ]]; then
  git clone https://github.com/mattmc3/antidote.git ${ZDOTDIR:-~}/.antidote
fi
source ${ZDOTDIR:-~}/.antidote/antidote.zsh
antidote load

## Configure zsh plugins loaded by Antidote
export ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets)

## PATH and environment exports live in zprofile

# shellcheck source=/dev/null
if [ -f ~/.local/google-cloud-sdk/completion.zsh.inc ]; then
  source ~/.local/google-cloud-sdk/completion.zsh.inc
fi

## compinit already ran in antidote load (belak/zsh-utils completion, which caches its dump in
## ~/.cache/zsh). Add bash compatibility completion and enable completion for aliases.
autoload -U +X bashcompinit && bashcompinit
setopt COMPLETE_ALIASES

if command -v terraform >/dev/null; then
  complete -o nospace -C "$(command -v terraform)" terraform
fi

if command -v aws >/dev/null; then
  complete -C "$(command -v aws_completer)" aws
fi

if command -v aws-sso >/dev/null; then
  complete -C "$(command -v aws-sso)" aws-sso

  ## Open the AWS console for a profile, optionally at a service: awsc sandbox [s3]
  ## aws-sso console has no service option, so rewrite the sign-in URL's Destination
  ## AutoLogin is off, so log in only when console says the SSO session has expired
  awsc() {
    local out url
    out=$(aws-sso console -p "$1" -u printurl 2>&1)
    if [[ $out == *'Must run `aws-sso login`'* ]]; then
      aws-sso login || return
      out=$(aws-sso console -p "$1" -u printurl 2>&1)
    fi
    url=$(print -r -- "$out" | grep -m1 '^https://') || { print -r -- "$out" >&2; return 1; }
    if [[ -n "$2" ]]; then
      url=${url/Destination=*&SigninToken=/Destination=https://console.aws.amazon.com/$2/home&SigninToken=}
    fi
    open -a Firefox "$url"
  }

  ## Tab-complete Profile entries from ~/.aws-sso/config.yaml
  _awsc() {
    local -a profiles
    if [[ -r ~/.aws-sso/config.yaml ]]; then
      profiles=(${(f)"$(awk '/^[[:space:]]*Profile:[[:space:]]*/ {print $2}' ~/.aws-sso/config.yaml)"})
      _describe 'aws-sso profile' profiles
    fi
  }
  compdef _awsc awsc
fi

## ~/.local/bin/mdless is a symlink to mdcat, whose completion only registers mdcat
if command -v mdless >/dev/null; then
  compdef mdless=mdcat
fi

if command -v eza >/dev/null; then
  alias ls='eza --color=auto --classify=auto' && compdef ls=eza
  alias lltr='ll -snew'
else
  alias ls='ls --color=auto'
  alias lltr='ll -tr'
  ## Assumes Solarized Dark for terminal
  if command -v dircolors >/dev/null; then
    if [ -r ~/.dircolors ]; then
      eval "$(dircolors -b ~/.dircolors)"
    elif [ -r ~/repos/dircolors-solarized ]; then
      eval "$(dircolors ~/repos/dircolors-solarized/dircolors.ansi-dark)"
    fi
  fi
fi
alias la="ls -a"
alias ll="ls -l"

if command -v bat >/dev/null; then
  alias cat="bat --paging=never"
  alias mless="prettybat --language=markdown"
  alias man=batman

  export BAT_THEME=ansi
  export BAT_STYLE=plain
fi

## Stick with less/lesspipe as batpipe doesn't support PDF out of the box
if command -v lesspipe.sh >/dev/null; then
  eval "$(lesspipe.sh)"
fi

if command -v jless >/dev/null; then
  alias yless="jless --yaml"
fi

alias grep="grep --color=auto"
alias fgrep="grep -F --color=auto"
alias egrep="grep -E --color=auto"
alias k=kubectl && (( $+_comps[kubectl] )) && compdef k=kubectl
alias d=docker && (( $+_comps[docker] )) && compdef d=docker
alias dc="docker compose" && (( $+_comps[docker] )) && compdef dc=docker
alias gh-repo-create="gh repo create --public --clone --add-readme --license unlicense"
function fetch { http -d "$1" }

## Open Claude Code in a new Ghostty window, except in VS Code or in Claude Code's own shells
## (CLAUDECODE=1), which copy this function into their snapshot and must run the real binary
function claude {
  if [[ "$TERM_PROGRAM" = vscode || -n "$CLAUDECODE" ]]; then
    command claude "$@"
  else
    open -na Ghostty.app --args --working-directory="$PWD" --window-width=79 --window-height=47 --theme="Catppuccin Latte" -e command claude "$@"
  fi
}
alias kiro='AWS_PROFILE=bedrock command kiro-cli'

## Note using tr instead of sed 's/\+/-/g' | sed 's/\//_/g' | sed 's/=//g
if command -v basenc >/dev/null; then
  alias base64url="basenc --base64url -w0 | tr -d '='"
else
  alias base64url="base64 -w0 | tr '+/' '-_' | tr -d '='"
fi

## From https://superuser.com/questions/232457/zsh-output-whole-history
## Depends on setup EXTENDED_HISTORY
alias h="fc -l 1" ## history == fc -l
function hg { fc -lim "*$1*" 1 } ## Search for pattern in history

## From https://www.freecodecamp.org/news/how-to-get-a-docker-container-ip-address-explained-with-examples/
## See also https://stackoverflow.com/questions/65648918/docker-inspect-format-its-output-as-a-table (`docker inspect` is JSON centric; no tables)
function dnlsip {
  if [ $# -eq 0 ]; then
    echo Usage: dnlsip DOCKER-NETWORK. One of
    docker network ls --format '\t{{.Name}}'
    return 1
  fi
  docker network inspect --format='{{range .Containers}}{{println .Name .IPv4Address}}{{end}}' "$1" | column -t -s ' '
}

## From https://github.com/GammaGames/dz/blob/main/dz
function dls() {
    _print_container_info() {
        local container_ports
        local container_ip
        local container_name

        container_ports=$(docker port "${1}" | perl -n -e'/0.0.0.0:(\d+)/ && print "$1 "' | xargs | tr ' ' ',')
        container_name=$(docker inspect --format "{{ .Name }}" "${1}" | sed 's/\///' | xargs)
        container_ip=$(docker inspect --format "{{range .NetworkSettings.Networks}}{{.IPAddress}}  {{end}}" "${1}" | xargs)

        printf "%-13s %-20s %-20s\n" "${1}" "${container_name}" "${container_ip}":"${container_ports}"
    }

    local bold="" sgr0=""
    [[ -n "$TERM" ]] && bold=$(tput bold 2>/dev/null) && sgr0=$(tput sgr0 2>/dev/null)
    printf "%b%-13s %-20s %-20s%b\n" "$bold" 'Container Id' 'Container Name' 'Service End Point' "$sgr0"
    if [ -z "${1}" ]; then
        local id
        for id in $(docker ps -q); do
            _print_container_info "${id}"
        done
    else
        _print_container_info "$(docker ps -q --filter "name=${1}")"
    fi
}

function newest {
  \ls -tr $1 | tail -1
}

autoload -U select-word-style
select-word-style bash
WORDCHARS=$WORDCHARS:s:-: ## Remove'-' from list of word characters


# # Kiro CLI post block. Keep at the bottom of this file.
# [[ -f "${HOME}/Library/Application Support/kiro-cli/shell/zshrc.post.zsh" ]] && builtin source "${HOME}/Library/Application Support/kiro-cli/shell/zshrc.post.zsh"

export STARSHIP_LOG=error
eval "$(starship init zsh)"

# [[ "$TERM_PROGRAM" == "kiro" ]] && . "$(kiro --locate-shell-integration-path zsh)"

# aikido-endpoint-cert-config-start
# Allow Node.js tooling to trust the SafeChain MITM CA while preserving public roots.
export NODE_EXTRA_CA_CERTS="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-node-combined-ca.pem"
case "${NODE_OPTIONS:-}" in
  *--use-openssl-ca*) unset NODE_USE_SYSTEM_CA ;;
  *) export NODE_USE_SYSTEM_CA=1 ;;
esac
# aikido-endpoint-cert-config-end
# aikido-endpoint-pip-cert-config-start
# Allow Python package managers to trust the SafeChain MITM CA while preserving user-provided roots.
export PIP_CERT="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-pip-combined-ca.pem"
export REQUESTS_CA_BUNDLE="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-pip-combined-ca.pem"
export POETRY_CERTIFICATES_PYPI_CERT="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-pip-combined-ca.pem"
export UV_SYSTEM_CERTS=true
# aikido-endpoint-pip-cert-config-end
# aikido-endpoint-ruby-cert-config-start
# Allow Ruby Bundler to trust the SafeChain MITM CA while preserving public roots.
export BUNDLE_SSL_CA_CERT="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-ruby-combined-ca.pem"
# aikido-endpoint-ruby-cert-config-end
# aikido-endpoint-curl-cert-config-v2-start
# Allow curl and other OpenSSL-linked tools to trust the SafeChain MITM CA while preserving the system roots.
export SSL_CERT_FILE="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-openssl-combined-ca.pem"
export CURL_CA_BUNDLE="/Library/Application Support/AikidoSecurity/EndpointProtection/run/endpoint-protection-openssl-combined-ca.pem"
# aikido-endpoint-curl-cert-config-v2-end
