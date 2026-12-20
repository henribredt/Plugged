# Run by launchd as root. No commands or paths come from the menu app.
set -u
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd '/Library/Application Support/Plugged' || exit 1
power() {
  case "$1" in
    "Now drawing from 'AC Power'"*) echo AC ;;
    *) echo battery ;;
  esac
}
decision() {
  if [ "$1" = 1 ] && [ "$2" = AC ]; then
    if [ "$3" = No ]; then echo acquire
    elif [ "$3" = Yes ] && [ "$4" = 1 ]; then echo active
    elif [ "$3" = Yes ]; then echo external
    else echo unknown; fi
  elif [ "$4" = 1 ]; then echo release
  else echo idle; fi
}
restore() {
  if [ -f owned ]; then
    pmset -a disablesleep 0 && rm -f owned
  fi
}
trap 'restore; exit 0' TERM INT
while :; do
  enabled=$(head -c 2 enabled)
  supply=$(power "$(pmset -g batt)")
  owned=0
  [ -f owned ] && owned=1
  actual=$(ioreg -r -n IOPMrootDomain -d1 | awk '/"SleepDisabled" = / {print $NF; exit}')
  action=$(decision "$enabled" "$supply" "$actual" "$owned")
  case "$action" in
    acquire) touch owned && pmset -a disablesleep 1 || action=error ;;
    release) restore || action=error ;;
  esac
  printf '%s %s\n' "$supply" "$action" > status.new
  mv -f status.new status
  sleep 3
done
