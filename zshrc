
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

## Copied from https://github.com/mattmc3/antidote
if ! [[ -e ${ZDOTDIR:-~}/.antidote ]]; then
  git clone https://github.com/mattmc3/antidote.git ${ZDOTDIR:-~}/.antidote
fi
source ${ZDOTDIR:-~}/.antidote/antidote.zsh
antidote load

fpath=(~/.zfunc $fpath)

## Configure zsh plugins loaded by Antidote
export ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets)

# shellcheck source=/dev/null
## Cache brew shellenv (regenerate if cache is >1 day old or missing)
_brew_shellenv_cache="${TMPDIR:-/tmp}/zsh-brew-shellenv-cache-${UID}"
if [[ ! -s "$_brew_shellenv_cache" ]] || [[ -n "$_brew_shellenv_cache"(#qN.mh+24) ]]; then
  (/usr/local/bin/brew shellenv 2>/dev/null || /opt/homebrew/bin/brew shellenv 2>/dev/null) | grep -Ev MANPATH > "$_brew_shellenv_cache"
fi
source "$_brew_shellenv_cache"
unset _brew_shellenv_cache

if [ -n "$HOMEBREW_PREFIX" ]; then
  for p in coreutils gnu-tar grep; do
    PATH="$HOMEBREW_PREFIX"/opt/"$p"/libexec/gnubin:"$PATH"
    MANPATH=$(readlink -f "$HOMEBREW_PREFIX"/opt/"$p"/libexec/man):"$MANPATH"
  done

  for p in lsof openssl curl openjdk binutils; do
    PATH="$HOMEBREW_PREFIX"/opt/"$p"/bin:"$PATH"
    MANPATH="$HOMEBREW_PREFIX"/opt/"$p"/share/man:"$MANPATH"
  done
fi

# The next line updates PATH for the Google Cloud SDK.
# shellcheck source=/dev/null
if [ -f ~/.local/google-cloud-sdk/path.zsh.inc ]; then
  source ~/.local/google-cloud-sdk/path.zsh.inc
  source ~/.local/google-cloud-sdk/completion.zsh.inc
  export USE_GKE_GCLOUD_AUTH_PLUGIN=true
fi

PATH=~/bin:~/.local/bin:~/.krew/bin:$PATH
typeset -U PATH path ## Only keep first occurance

## Initialize and configure zsh's completion system to work with both native zsh
## completion and bash compatibility completion, and also enable completion for aliases.
## Run expensive compinit check only once per day
autoload -Uz compinit
if [[ -n ${ZDOTDIR:-~}/.zcompdump(#qN.mh+24) ]]; then
  compinit
else
  compinit -C
fi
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

if command -v uv >/dev/null; then
  ## Lazy-load uv completions on first use
  uv() {
    unfunction uv
    eval "$(command uv generate-shell-completion zsh)"

    # Custom completer to add .venv/bin/ entries to `uv run`
    _uv_run_local_bin() {
      if [[ -d .venv/bin ]]; then
        local -a local_binaries
        local_binaries=( .venv/bin/*(N:t) )
        _describe 'local venv binary' local_binaries
      fi
    }

    if (( $+functions[_uv] )); then
      zstyle ':completion:*:*:uv:*:*' insert-tab pending
    fi

    uv "$@"
  }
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
  # alias lessy="prettybat --language=yaml"
  # alias lessj="prettybat --language=json"
  alias mless="prettybat --language=markdown"
  alias man=batman

  export BAT_THEME=ansi
  export BAT_STYLE=plain
fi

## Stick with less/lesspipe as batpipe doesn't support PDF out of the box
# if command -v batpipe >/dev/null; then
#   eval "$(batpipe)"
# fi
if command -v lesspipe.sh >/dev/null; then
  eval "$(lesspipe.sh)"
fi

if command -v jless >/dev/null; then
  alias yless="jless --yaml"
fi

alias grep="grep --color=auto"
alias fgrep="grep -F --color=auto"
alias egrep="grep -E --color=auto"
alias k=kubectl && compdef k=kubectl
alias d=docker && compdef d=docker
alias dc="docker compose" && compdef dc=docker
# alias venv-create="python3 -m venv venv"
# alias venv-activate="source venv/bin/activate"
alias gh-repo-create="gh repo create --public --clone --add-readme --license unlicense"
alias fetch='(){ http -d "${1}"}'

alias claude='(){ if [ "${TERM_PROGRAM}" = "vscode" ]; then command claude "$@"; else open -na Ghostty.app --args --working-directory="$PWD" --window-width=79 --window-height=47 --theme="Catppuccin Latte" -e command claude "$@"; fi }'
##alias kiro='AWS_VAULT_BACKEND=op-desktop AWS_VAULT_OP_VAULT_ID=37bn6lsxboha2wpdqz2hwhqmba AWS_VAULT_OP_DESKTOP_ACCOUNT_ID="andre.srinivasan@gmail.com" AWS_PROFILE=bedrock aws-vault exec bedrock -- command kiro-cli'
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
alias hg="(){ fc -lim \"*\$1*\" 1 }" ## Search for pattern in history

## From https://www.freecodecamp.org/news/how-to-get-a-docker-container-ip-address-explained-with-examples/
## See also https://stackoverflow.com/questions/65648918/docker-inspect-format-its-output-as-a-table (`docker inspect` is JSON centric; no tables)
## Also can't pass an argument to an alias so use an anonymous function
alias dnlsip="(){
  if [ \$# -eq 0 ]; then
    echo Usage: dnlsip DOCKER-NETWORK. One of
    docker network ls --format '\t{{.Name}}'    
    return 1
  fi
  docker network inspect --format='{{range .Containers}}{{println .Name .IPv4Address}}{{end}}' \$1 | column -t -s ' '
}"

##alias dcls='docker ps --format "{{println .Names .Ports}}" | column -t -s " "'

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

alias newest="(){
  \ls -tr \$1 | tail -1
}"

# alias wget="(){
#   if [ \$# -eq 0 ]; then
#     echo Usage: wget FILE-URL
#     return 1
#   fi

#   http -q -d \$1
# }"

if command -v /usr/libexec/java_home >/dev/null; then
  export JAVA_HOME=$(/usr/libexec/java_home)
fi

export VISUAL=vi
export PERL_HOMEDIR=0
export GCP_VM_FILTER=andre ## For list-gcp-vm
export SSH_AUTH_SOCK=~/.1password/agent.sock
## export POETRY_VIRTUALENVS_IN_PROJECT=true - Switched to venv

export LESS=-FRX
export LESSCOLORIZER="bat --style=plain --theme=ansi"

export PIP_DISABLE_PIP_VERSION_CHECK=1

export HOMEBREW_NO_ENV_HINTS=true
export HOMEBREW_UPGRADE_GREEDY=true
export HOMEBREW_NO_ASK=true

## XXX Explore this further
autoload -U select-word-style
select-word-style bash
WORDCHARS=$WORDCHARS:s:-: ## Remove'-' from list of word characters

# Generated for envman. Do not edit. Added by pipx
[ -s "$HOME/.config/envman/load.sh" ] && source "$HOME/.config/envman/load.sh"

##test -e ~/.iterm2_shell_integration.zsh && source ~/.iterm2_shell_integration.zsh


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
