# Opens an app after its previous process ends.
#
# Arguments: the identifier of the process, the identifier of the bundle, the place of the window
# (`front` or `back`), the path of the app and the arguments of the app.
#
# - waits for the end of the process for a limited time
# - waits until the app leaves the list of the running apps for a limited time
# - opens the app, and repeats it while the app is not running
# - opens a separate copy of the app if the process does not end or the app does not start
#
# @see https://ss64.com/mac/open.html
# @see https://ss64.com/mac/lsappinfo.html

EXIT_CHECKS=150
LIST_CHECKS=20
START_CHECKS=30
ATTEMPTS=3
INTERVAL=0.1

process=$1
bundle=$2
place=$3
app=$4
shift 4

# Opens the app in front of the other apps or behind them.
open_app() {
  if [ "$place" = back ]; then
    /usr/bin/open -g "$@"
  else
    /usr/bin/open "$@"
  fi
}

# Checks that the previous process has not ended.
is_closing() {
  kill -0 "$process" 2>/dev/null
}

# Checks that the app is in the list of the running apps of the user.
is_listed() {
  [ -n "$(/usr/bin/lsappinfo find bundleid="$bundle")" ]
}

# Waits for the start of the app.
#
# - looks for the app in the list of the running apps
# - fails if the app does not appear in a limited time
wait_for_start() {
  check=0
  while [ "$check" -lt "$START_CHECKS" ]; do
    if is_listed; then
      return 0
    fi
    /bin/sleep "$INTERVAL"
    check=$((check + 1))
  done
  return 1
}

check=0
while is_closing && [ "$check" -lt "$EXIT_CHECKS" ]; do
  /bin/sleep "$INTERVAL"
  check=$((check + 1))
done

if ! is_closing; then
  check=0
  while is_listed && [ "$check" -lt "$LIST_CHECKS" ]; do
    /bin/sleep "$INTERVAL"
    check=$((check + 1))
  done

  attempt=0
  while [ "$attempt" -lt "$ATTEMPTS" ]; do
    open_app "$app" --args "$@"
    if wait_for_start; then
      exit 0
    fi
    attempt=$((attempt + 1))
  done
fi

attempt=0
while [ "$attempt" -lt "$ATTEMPTS" ]; do
  if open_app -n "$app" --args "$@"; then
    exit 0
  fi
  /bin/sleep 1
  attempt=$((attempt + 1))
done
exit 1
