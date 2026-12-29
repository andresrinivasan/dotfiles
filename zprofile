
# Kiro CLI pre block. Keep at the top of this file.
[[ -f "${HOME}/Library/Application Support/kiro-cli/shell/zprofile.pre.zsh" ]] && builtin source "${HOME}/Library/Application Support/kiro-cli/shell/zprofile.pre.zsh"


# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
source ~/.orbstack/shell/init.zsh 2>/dev/null || :

## Environment (PATH and exports) for login shells. Interactive setup stays in zshrc.

## The (#q...) glob qualifier below needs extendedglob. Interactive shells get it from a
## plugin loaded in zshrc, which hasn't run yet at this point.
setopt extendedglob

# shellcheck source=/dev/null
## Cache brew shellenv (regenerate if cache is >1 day old or missing)
_brew_shellenv_cache="${TMPDIR:-/tmp}/zsh-brew-shellenv-cache-${UID}"
if [[ ! -s "$_brew_shellenv_cache" ]] || [[ -n "$_brew_shellenv_cache"(#qN.mh+24) ]]; then
  (/usr/local/bin/brew shellenv 2>/dev/null || /opt/homebrew/bin/brew shellenv 2>/dev/null) | grep -Ev MANPATH > "$_brew_shellenv_cache"
fi
source "$_brew_shellenv_cache"
unset _brew_shellenv_cache

## No MANPATH: with it unset, macOS man derives man dirs from PATH (bin -> share/man,
## gnubin -> gnubin/man), which covers everything below. Setting it would only accumulate
## duplicates in nested login shells. That's also why MANPATH is filtered out of brew shellenv.
if [ -n "$HOMEBREW_PREFIX" ]; then
  for p in coreutils gnu-tar grep; do
    PATH="$HOMEBREW_PREFIX"/opt/"$p"/libexec/gnubin:"$PATH"
  done

  for p in lsof openssl curl openjdk binutils; do
    PATH="$HOMEBREW_PREFIX"/opt/"$p"/bin:"$PATH"
  done
fi

# The next line updates PATH for the Google Cloud SDK.
# shellcheck source=/dev/null
if [ -f ~/.local/google-cloud-sdk/path.zsh.inc ]; then
  source ~/.local/google-cloud-sdk/path.zsh.inc
  export USE_GKE_GCLOUD_AUTH_PLUGIN=true
fi

PATH=~/bin:~/.local/bin:~/.krew/bin:$PATH
typeset -U PATH path FPATH fpath ## Only keep first occurance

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


# Kiro CLI post block. Keep at the bottom of this file.
[[ -f "${HOME}/Library/Application Support/kiro-cli/shell/zprofile.post.zsh" ]] && builtin source "${HOME}/Library/Application Support/kiro-cli/shell/zprofile.post.zsh"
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
