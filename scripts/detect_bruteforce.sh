#!/usr/bin/env bash
# detect_bruteforce.sh
# Flags source IPs with many failed SSH logins, and any successful
# login from an IP that had already reached the threshold.
# Usage: ./scripts/detect_bruteforce.sh <logfile> [threshold]

LOG="${1:?Usage: $0 <logfile> [threshold]}"
THRESHOLD="${2:-5}"

if [ ! -r "$LOG" ]; then
  echo "Error: cannot read $LOG" >&2
  exit 1
fi

echo "== SSH brute-force report =="
echo "Log: $LOG   Threshold: $THRESHOLD failed logins"
echo

echo "-- Source IPs at or above threshold --"
grep "Failed password" "$LOG" \
  | awk '{print $(NF-3)}' \
  | sort | uniq -c | sort -rn \
  | awk -v t="$THRESHOLD" '$1 >= t {printf "%-16s %s failures\n", $2, $1}'
echo

echo "-- Most targeted usernames --"
grep "Failed password" "$LOG" \
  | grep -oE 'for (invalid user )?[A-Za-z0-9._-]+' \
  | sed -E 's/for (invalid user )?//' \
  | sort | uniq -c | sort -rn | head -5
echo

echo "-- ALERT: successful login from an IP that already hit the threshold --"
awk -v t="$THRESHOLD" '
  /Failed password/ { fails[$(NF-3)]++ }
  /Accepted/ && fails[$(NF-3)] >= t { print $0; found=1 }
  END { if (!found) print "none" }
' "$LOG"
