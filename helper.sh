# Embedded in the launchd job at build time. Runs as root.
set -u
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
umask 022

power() {
  case "$1" in
    "Now drawing from 'AC Power'"*) echo AC ;;
    "Now drawing from 'Battery Power'"*) echo battery ;;
    *) echo unknown ;;
  esac
}

sleep_state() {
  ioreg -r -n IOPMrootDomain -d1 | awk '/"SleepDisabled" = / {print $NF; exit}'
}

restore() {
  [ -f owned ] || return 0
  # Keep the marker until macOS confirms rollback, even after a restart.
  if [ "$(sleep_state)" != No ]; then
    pmset -a disablesleep 0 || return 1
    [ "$(sleep_state)" = No ] || return 1
  fi
  rm -f owned
}

step() {
  # Only an exact one-byte 1 is an opt-in. Never evaluate user data.
  enabled=$(od -An -N2 -tx1 enabled 2>/dev/null | tr -d '[:space:]')
  supply=$(power "$(pmset -g batt)")
  actual=$(sleep_state)
  action=idle
  if [ "$enabled" = 31 ] && [ "$supply" != unknown ]; then
    case "$actual" in
      No)
        # Write the recovery marker before changing the system preference.
        if touch owned && pmset -a disablesleep 1 && [ "$(sleep_state)" = Yes ]; then
          action=active
        else
          restore
          action=error
        fi ;;
      Yes)
        if [ -f owned ]; then action=active; else action=external; fi ;;
      *) restore; action=unknown ;;
    esac
  else
    if ! restore; then action=error
    elif [ "$supply" = unknown ] || { [ "$enabled" != 30 ] && [ "$enabled" != 31 ]; }; then action=unknown
    else
      case "$(sleep_state)" in
        Yes) action=external ;;
        No) action=idle ;;
        *) action=unknown ;;
      esac
    fi
  fi
  printf '%s %s\n' "$supply" "$action" > status.new && mv -f status.new status
}

wait_for_change() {
  # Only the notification matters. Read the actual preference in step().
  if [ "$listening" = 1 ]; then
    IFS= read -r -t 3 -n 1 signal <&3 || :
  else
    sleep 3
  fi
}

# Service entry point
dir='/Library/Application Support/Plugged'
[ ! -L "$dir" ] && cd "$dir" && [ "$(stat -f '%u:%Lp' .)" = 0:755 ] || exit 1
trap 'restore; exit 0' TERM INT
listening=0
if [ -p wake ] && [ ! -L wake ]; then
  exec 3<>wake
  listening=1
fi
while :; do
  step
  wait_for_change
done
