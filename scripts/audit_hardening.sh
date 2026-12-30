#!/usr/bin/env bash
# audit_hardening.sh
# Simple Linux hardening audit: SSH settings, privileged accounts,
# umask, file permissions, and SUID programs. Prints PASS/FAIL/INFO.
# Usage: ./scripts/audit_hardening.sh [sshd_config] [directory_to_scan]

SSHD_CONFIG="${1:-/etc/ssh/sshd_config}"
SCAN_DIR="${2:-.}"
PASS=0
FAIL=0

pass() { echo "[PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "[FAIL] $1"; FAIL=$((FAIL + 1)); }
info() { echo "[INFO] $1"; }

# Print the first value set for an SSH keyword (sshd uses the first match),
# or the default if the keyword is not set. Output is lowercased.
ssh_value() {
  local key="$1" default="$2" val
  val=$(awk -v k="$key" 'tolower($1) == tolower(k) {print $2; exit}' "$SSHD_CONFIG")
  echo "${val:-$default}" | tr 'A-Z' 'a-z'
}

echo "== SSH configuration ($SSHD_CONFIG) =="
if [ ! -r "$SSHD_CONFIG" ]; then
  info "Cannot read $SSHD_CONFIG, skipping SSH checks"
else
  v=$(ssh_value PermitRootLogin prohibit-password)
  if [ "$v" = "yes" ]; then
    fail "PermitRootLogin is 'yes' (root can log in over SSH)"
  else
    pass "PermitRootLogin is '$v'"
  fi

  v=$(ssh_value PasswordAuthentication yes)
  if [ "$v" = "no" ]; then
    pass "PasswordAuthentication is 'no' (keys only)"
  else
    fail "PasswordAuthentication is '$v' (passwords can be guessed)"
  fi

  v=$(ssh_value PermitEmptyPasswords no)
  if [ "$v" = "yes" ]; then
    fail "PermitEmptyPasswords is 'yes' (blank passwords accepted)"
  else
    pass "PermitEmptyPasswords is '$v'"
  fi

  v=$(ssh_value X11Forwarding no)
  if [ "$v" = "yes" ]; then
    fail "X11Forwarding is 'yes' (unneeded attack surface)"
  else
    pass "X11Forwarding is '$v'"
  fi

  v=$(ssh_value MaxAuthTries 6)
  if [ "$v" -le 4 ] 2>/dev/null; then
    pass "MaxAuthTries is $v (4 or less)"
  else
    fail "MaxAuthTries is '$v' (benchmarks suggest 4 or less)"
  fi
fi
echo

echo "== Accounts and defaults =="
extra=$(awk -F: '$3 == 0 {print $1}' /etc/passwd | grep -vx root)
if [ -z "$extra" ]; then
  pass "Only root has UID 0"
else
  fail "Extra UID 0 account(s): $extra"
fi

m=$(umask)
if (( (8#$m & 8#022) == 8#022 )); then
  pass "umask is $m (new files not group/world writable)"
else
  fail "umask is $m (new files may be group/world writable)"
fi
echo

echo "== File permissions in $SCAN_DIR (ignoring .git) =="
files=$(find "$SCAN_DIR" -xdev -type f -perm -o+w -not -path '*/.git/*' 2>/dev/null)
if [ -z "$files" ]; then
  pass "No world-writable files"
else
  fail "$(echo "$files" | wc -l) world-writable file(s), for example:"
  echo "$files" | head -5 | sed 's/^/         /'
fi

dirs=$(find "$SCAN_DIR" -xdev -type d -perm -o+w ! -perm -1000 -not -path '*/.git' -not -path '*/.git/*' 2>/dev/null)
if [ -z "$dirs" ]; then
  pass "No world-writable directories without the sticky bit"
else
  fail "$(echo "$dirs" | wc -l) world-writable director(ies) without sticky bit, for example:"
  echo "$dirs" | head -5 | sed 's/^/         /'
fi
echo

echo "== SUID programs under /usr (informational) =="
suid=$(find /usr -xdev -type f -perm -4000 2>/dev/null | sort)
info "$(echo "$suid" | grep -c .) SUID file(s). Confirm each one is expected:"
echo "$suid" | sed 's/^/         /'
echo

echo "== Summary: $PASS passed, $FAIL failed =="
[ "$FAIL" -eq 0 ] || exit 1
