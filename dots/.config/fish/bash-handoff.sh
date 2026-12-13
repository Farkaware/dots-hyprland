# Sourced from ~/.bashrc: hands interactive bash off to fish, so every terminal
# (kitty, VS Code, ...) runs fish while scripts and `bash -c` stay on bash.
# Source it last in ~/.bashrc so fish inherits the env/PATH set above it.
# Bash launched from fish is left alone, so `bash` still gives a bash prompt.
if [[ $- == *i* && -z $BASH_EXECUTION_STRING ]] && command -v fish >/dev/null \
  && [[ $(ps -o comm= -p $PPID) != fish ]]; then
  if shopt -q login_shell; then exec fish --login; else exec fish; fi
fi
