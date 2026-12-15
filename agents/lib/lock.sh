# Sourced by the agent runners, Apollo and ira_followup.sh (POSIX sh). One lock = one folder with the owner's pid in it.
# acquire_lock <dir>   returns 0 when the lock is ours. If the folder exists, it is taken over only when its owner is gone
#                      (bin/apollo-recover): a crash, kill or reboot no longer blocks every later run.
# release_lock <dir>   removes it; use it in the EXIT trap right after acquire_lock succeeded.
# Needs WORKSPACE set to the Yaup checkout. A lock with no pid (made before pids, or killed right after mkdir) is taken over once it is a minute old.
acquire_lock() {
  if mkdir "$1" 2>/dev/null; then
    echo "$$" > "$1/pid"
    return 0
  fi
  python3 -I "$WORKSPACE/bin/apollo-recover" "$1" "$1.recover" "$$"
}
release_lock() { rm -rf "$1"; }
