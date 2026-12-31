# linux-security-audit-toolkit 
🐧 Linux Security Audit Toolkit
 
Two Bash scripts that cover two everyday security tasks on Linux: **analyzing SSH authentication logs** and **auditing system hardening settings**. I built them step by step in a GitHub Codespace (Ubuntu 24.04 LTS) as a hands-on way to showcase and my Linux skills.
 
> **Scope note:** A Codespace is a development container, not a full server. It has no live firewall or running SSH service to harden, so this project focuses on log analysis and configuration auditing. The sample log and SSH configs in `data/` are **synthetic** (made-up practice data using documentation-range IP addresses), not real incidents.
 
---
 
## 📁 Repository contents
 
```
.
├── README.md
├── scripts/
│   ├── detect_bruteforce.sh     # SSH log analysis
│   └── audit_hardening.sh       # hardening audit
├── data/
│   ├── sample_auth.log          # synthetic SSH auth log
│   ├── sshd_config_bad          # synthetic, deliberately insecure
│   └── sshd_config_good         # synthetic, hardened
├── lab/permissions-demo/        # permission practice files
└── screenshots/
```
 
---
 
## 🔍 Tool 1: `detect_bruteforce.sh`
 
Reads an SSH auth log and reports on failed logins.
 
```bash
./scripts/detect_bruteforce.sh data/sample_auth.log 5
```
 
The second argument is the threshold (default 5). The report shows:
1. Source IPs at or above the threshold for failed logins
2. The most targeted usernames
3. **An alert for any successful login from an IP that had already reached the threshold**, the pattern that suggests a successful guess
 
**Results on the synthetic log:**
 
| Source IP | Failures | Pattern | Assessment |
|:--|:--|:--|:--|
| 203.0.113.50 | 10 | Six different usernames, then a success as `ubuntu` | Likely compromised account |
| 192.0.2.44 | 6 | All against `root`, exactly 3 seconds apart | Automated brute force, no success |
| 198.51.100.77 | 2 | Two tries for `guest` | Low-level noise |
| 192.168.1.20 | 1 | One failure, success 8 seconds later, same user as an earlier login | Probably a typo by a legitimate user |
 
**Threshold tradeoff:** at 11 the compromise is missed (a false negative). At 1, a legitimate login is flagged (a false positive).
 
---
 
## 🛡️ Tool 2: `audit_hardening.sh`
 
Checks configuration against a small hardening baseline and prints `[PASS]`, `[FAIL]`, or `[INFO]`.
 
```bash
./scripts/audit_hardening.sh [sshd_config] [directory_to_scan]
./scripts/audit_hardening.sh data/sshd_config_bad .
```
 
| Check | Fails when |
|:--|:--|
| `PermitRootLogin` | set to `yes` |
| `PasswordAuthentication` | `yes` or unset (the default is `yes`) |
| `PermitEmptyPasswords` | `yes` |
| `X11Forwarding` | `yes` |
| `MaxAuthTries` | above 4 |
| UID 0 accounts | any account other than `root` |
| `umask` | does not remove group and other write bits |
| World-writable files | any found |
| World-writable directories | any found without the sticky bit |
| SUID programs | informational listing only |
 
The script exits with code `1` if any check fails and `0` if all pass, so other tools can act on the result.
 
**Results:**
- `sshd_config_bad`: 5 SSH checks fail
- `sshd_config_good`: 5 SSH checks pass
- Container's own `/etc/ssh/sshd_config`: 4 SSH checks failed (root login, password authentication, X11 forwarding, and `MaxAuthTries` of 6). This is a development container, so these settings are not an exposed-server finding.
 
---
 
## 📸 Screenshots
 
![Brute-force report](screenshots/bruteforce-report.png)
![Audit: insecure config](screenshots/audit-bad.png)
![Audit: hardened config](screenshots/audit-good.png)
 
---
 
## 🧠 What I learned
 
- **Directory permissions control deletion.** A file with mode 600 can still be deleted if its folder is writable by others. I demonstrated this by removing write permission from a folder and watching `rm` fail on a file I owned.
- **Defaults matter.** A missing SSH setting is not the same as a secure one. `PasswordAuthentication` defaults to `yes`, while `PermitEmptyPasswords` defaults to `no`.
- **Test with messy data.** Testing the username parser on a log line with an uppercase letter and a digit exposed a bug: the regex only matched lowercase letters, so names were truncated. I fixed it and re-tested.
- **Context beats counting.** A success after a failure is not automatically a breach. Checking earlier logins, timing, and the source address separated a typo from a compromise.
- **Observation still unexplained:** new files in the Codespace were created world-writable even though `umask` reported `0022`. I suspect inherited ACLs on the workspace folder but have not confirmed it.
 
---
 
## ⚠️ Limitations
 
- Sample data is synthetic. Real logs are messier.
- The log script counts failures per IP. It misses distributed attacks (many IPs, few attempts each) and does not use time windows.
- The audit checks only a handful of SSH settings and does not follow `Include` lines in `sshd_config`.
- The threshold values and the `MaxAuthTries` limit are starting points, not tuned values.
- Git stores only the executable bit, not full permissions. After cloning, run `chmod 755 scripts/*.sh` and `chmod 644 data/*` before the permission checks will pass.
 
---
 
## 🎯 Concepts practiced
 
Least privilege and the file permission model (chmod, umask, sticky bit), SSH hardening, brute-force and credential-guessing patterns, log analysis with `grep`, `awk`, `sort`, and `uniq`, SUID privilege escalation, configuration auditing and baselines, false positives and false negatives, exit codes, and incident-style reporting.
 
## 🛠️ Tools
 
Bash, GNU coreutils (`grep`, `awk`, `sed`, `sort`, `uniq`, `find`), GitHub Codespaces, Git.
 

[def]: screenshots/audit-good.png