# config.nu
#
# Installed by:
# version = "0.116.0"
#
# This file is used to override default Nushell settings, define
# (or import) custom commands, or run any other startup tasks.
# See https://www.nushell.sh/book/configuration.html
#
# Nushell sets "sensible defaults" for most configuration settings, 
# so your `config.nu` only needs to override these defaults if desired.
#
# You can open this file in your default editor using:
#     config nu
#
# You can also pretty-print and page through the documentation for configuration
# options using:
#     config nu --doc | nu-highlight | less -R

# Disable startup banner
$env.config.show_banner = false

# Disable clock in right prompt
$env.PROMPT_COMMAND_RIGHT = ""

# Default editor
$env.EDITOR = "nvim"
$env.VISUAL = "nvim"

# Aliases
alias cls = clear
alias zed = ^zed
alias zeditor = ^zed
alias code = ^zed
alias cmatrix = ^cmatrix -b

# Yazi wrapper to change directory upon exit
def --env y [...args] {
    let tmp = (mktemp -t "yazi-cwd.XXXXXX")
    ^yazi ...$args --cwd-file $tmp
    let cwd = (open $tmp | str trim)
    if ($cwd != "" and $cwd != $env.PWD) {
        cd $cwd
    }
    rm -fp $tmp
}

# Clean, structured tabular Docker PS command with full direct URLs
def dps [
    --all (-a) # Include stopped/exited containers
] {
    let flag = if $all { ["-a"] } else { [] }
    ^docker-url-table ...$flag | from json
}

# Disable word wrap and truncate overflow
$env.config.table.trim.methodology = "truncating"
$env.PATH = ($env.PATH | split row (char esep) | append '/home/rhito/.npm-global/bin')

# ── High-Performance Unthrottled Docker Commands ──
# Drops all container limits, passes all CPUs, 4GB shm, unconfined seccomp, host network
def "docker run-max" [...args] {
    ^docker run --rm -it --network host --ipc host --pid host --privileged --security-opt seccomp=unconfined --shm-size 4g --ulimit nofile=1048576:1048576 --ulimit memlock=-1:-1 --ulimit nproc=-1:-1 ...$args
}

# Daemonized background version for persistent services
def "docker run-max-d" [...args] {
    ^docker run -d --network host --ipc host --pid host --privileged --security-opt seccomp=unconfined --shm-size 4g --ulimit nofile=1048576:1048576 --ulimit memlock=-1:-1 --ulimit nproc=-1:-1 ...$args
}

source "~/.cargo/env.nu"
source "~/.config/nushell/catppuccin_mocha.nu"

alias n = nvim
