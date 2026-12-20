#!/bin/sh
# Exercise the real control loop in a scratch directory with fake power tools.
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sed '/^# Service entry point/,$d' helper.sh > "$tmp/functions"
cd "$tmp"
. ./functions
source_name='AC Power'
mode=normal
state=No
writes=0
sleep_state() { echo "$state"; }
pmset() {
  if [ "$1" = -g ]; then echo "Now drawing from '$source_name'"; return; fi
  writes=$((writes+1))
  case "$mode" in
    fail) return 1 ;;
    noop) return 0 ;;
  esac
  case "$*" in
    '-a disablesleep 1') state=Yes ;;
    '-a disablesleep 0') state=No ;;
    *) exit 2 ;;
  esac
}
n=0
check() {
  n=$((n+1))
  step
  marker=no
  if [ -f owned ]; then marker=yes; fi
  result="$(cat status) $state $marker $writes"
  if [ "$result" != "$1" ]; then echo "Check $n expected $1, got $result"; exit 1; fi
}
printf 1 > enabled
check 'AC active Yes yes 1'
check 'AC active Yes yes 1'
source_name='Battery Power'
check 'battery active Yes yes 1'
printf 0 > enabled
mode=fail
check 'battery error Yes yes 2'
mode=noop
check 'battery error Yes yes 3'
mode=normal
check 'battery idle No no 4'
source_name='AC Power'
state=Yes
check 'AC external Yes no 4'
printf 0 > enabled
check 'AC external Yes no 4'
state=No
check 'AC idle No no 4'
printf 1 > enabled
mode=noop
check 'AC error No no 5'
mode=normal
check 'AC active Yes yes 6'
source_name=''
check 'unknown unknown No no 7'
source_name='AC Power'
printf '1\n' > enabled
check 'AC unknown No no 7'
rm enabled
check 'AC unknown No no 7'
printf 1 > enabled
state=unreadable
check 'AC unknown unreadable no 7'
state=No
check 'AC active Yes yes 8'
printf 0 > enabled
check 'AC idle No no 9'
source_name='Battery Power'
printf 1 > enabled
check 'battery active Yes yes 10'
source_name='AC Power'
check 'AC active Yes yes 10'
source_name='Battery Power'
printf 0 > enabled
check 'battery idle No no 11'
# Simulate a clean service stop and a fresh start using only the saved files.
printf 1 > enabled
check 'battery active Yes yes 12'
restore
[ "$(cat enabled)" = 1 ]
( state=No; writes=0; check 'battery active Yes yes 1' )
# A disabled preference also survives restart, including a leftover override.
printf 0 > enabled
( state=Yes; writes=0; check 'battery idle No no 1' )
( source_name="AC Power"; state=No; writes=0; check 'AC idle No no 0' )
echo "$n simulated power checks and 3 restart checks passed"

# Use the same interpreter as the launch daemon for the timed FIFO read.
mkfifo -m 600 wake
/bin/bash -c '
  . ./functions
  exec 3<>wake
  listening=1
  printf x >&3
  wait_for_change
  [ "$signal" = x ]
'
echo "Helper notification passed"
