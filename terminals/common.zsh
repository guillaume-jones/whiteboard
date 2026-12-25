# Shared by the scripts of every terminal.

PATH=/usr/bin:/bin:/usr/sbin:/opt/homebrew/bin:/usr/local/bin:/opt/local/bin:/run/current-system/sw/bin

terminals=${${(%):-%x}:A:h}

fail() {
  print -r -- $1
  exit 1
}

# The names of the programs that would receive typed text: foreground <tty>
foreground() {
  ps -t ${1#/dev/} -o pgid=,tpgid=,ucomm= | awk '$1 == $2 { print $3 }'
}

# The tty of a process: tty_of <pid>
tty_of() {
  ps -p "$1" -o tty= | tr -d ' '
}

# The process of the app in front.
front_pid() {
  lsappinfo info -only pid "$(lsappinfo front)" | tr -dc 0-9
}

# Prints what `locate` must: print_tab <id> <tty> <label>
print_tab() {
  [[ -n $1 && -n $2 ]] || exit 1
  local id=$1 programs=$(foreground $2)
  if grep -qx tmux <<< $programs; then
    id=$(tmux list-clients -F '#{client_tty} tmux:#{pid}:#{pane_id}' | awk -v tty=$2 '$1 == tty { print $2 }')
    [[ -n $id ]] || exit 1
  elif grep -qx herdr <<< $programs; then
    exec $terminals/herdr locate $(ps -t ${2#/dev/} -o pid=,pgid=,tpgid=,ucomm= | awk '$2 == $3 && $4 == "herdr" { print $1; exit }')
  elif grep -Eqx $opaque <<< $programs; then
    exit 1
  fi
  print -r -- $id
  print -r -- ${${3//[[:space:]]##/ }[1,50]}
}

# Programs with others inside, which cannot be checked from outside.
opaque='tmux|screen|zellij|herdr|ssh|mosh-client'

# Ends the script unless text can safely be sent to the tab: check_tab <tty>
check_tab() {
  [[ -n $1 ]] || fail "The terminal tab was closed."
  local programs=$(foreground $1)
  grep -Evqx -- '-?(ba|z|fi|da|k|tc|c)?sh|nu|login' <<< $programs || fail "The terminal tab is at a shell prompt, not in an agent."
  ! grep -Eqx $opaque <<< $programs || fail "The terminal tab now runs another terminal inside it."
}

# The message without control characters, as an escape could end the paste early.
clean_message() {
  perl -CSD -0777 -pe 's/\r\n?/\n/g; s/[\x00-\x08\x0b-\x1f\x7f-\x{9f}]//g; s/\s+\z//'
}

# Agents may ignore a return that arrives while they load pasted images.
pause_before_return=1

# Runs JavaScript for Automation, which can read the constants `message` and `args`: javascript <source> <argument>...
javascript() {
  osascript -l JavaScript -e "
    ObjC.import('Foundation');
    const stdin = \$.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile;
    const message = \$.NSString.alloc.initWithDataEncoding(stdin, \$.NSUTF8StringEncoding).js;
    function run(args) { $1 }" "${@:2}"
}

# Runs the command line of the WezTerm app with this process id: wezterm <pid> <argument>...
wezterm() {
  WEZTERM_UNIX_SOCKET=${XDG_DATA_HOME:-~/.local/share}/wezterm/gui-sock-$1 ${"$(ps -p $1 -o comm=)":h}/wezterm cli --no-auto-start "${@:2}"
}

# Runs a remote control command in the kitty app with this process id, if its settings allow it: kitty <pid> <argument>...
kitty() {
  local socket=$(lsof -a -p $1 -U -Fn | sed -n 's|^n\(/.*\)|\1|p' | head -1)
  [[ -n $socket ]] && ${"$(ps -p $1 -o comm=)":h}/kitten @ --to unix:$socket "${@:2}"
}

deliver_to_tmux() {
  local server=${${1#tmux:}%:*} pane=${1##*:}
  local state=$(tmux display-message -p -t $pane '#{pid} #{pane_tty} #{pane_in_mode}' 2>/dev/null)
  [[ ${state%% *} == $server ]] || fail "The tmux pane was closed."
  check_tab ${${=state}[2]}
  [[ ${state##* } == 0 ]] || tmux send-keys -t $pane -X cancel
  clean_message | tmux load-buffer -b whiteboard - && tmux paste-buffer -dpr -b whiteboard -t $pane &&
    sleep $pause_before_return && tmux send-keys -t $pane Enter || fail "tmux did not accept the message."
}

case ${1-} in
  tmux:*) deliver_to_tmux $1; exit ;;
  herdr:*) exec $terminals/herdr deliver $1 ;;
esac
