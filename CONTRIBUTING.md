# Contributing to OpenClaw Installer

Thank you for your interest in contributing! This document explains how to get involved.

---

## 📌 Ways to Contribute

- **Bug reports** — Found something broken? Open an issue
- **Feature requests** — Have an idea? Start a discussion
- **Code contributions** — Fix a bug or add a feature via pull request
- **Documentation** — Improve or clarify the README or inline comments
- **Testing** — Test on different distros, architectures, or cloud providers and report results

---

## 🐛 Reporting Bugs

Before opening an issue, please:

1. Check that the issue hasn't already been reported
2. Run the script with `bash -x install.sh` to capture verbose output
3. Include the following in your report:
   - OS and version (`cat /etc/os-release`)
   - Architecture (`uname -m`)
   - RAM and disk (`free -h && df -h /`)
   - The full error message or relevant log snippet from `/var/log/openclaw/`
   - Steps to reproduce

---

## 💡 Suggesting Features

Open a GitHub Issue with the label `enhancement`. Please describe:

- What problem the feature solves
- How you'd expect it to work
- Any alternatives you've considered

---

## 🔧 Submitting a Pull Request

### 1. Fork and clone

```bash
git clone https://github.com/YOUR_USERNAME/openclaw-installer.git
cd openclaw-installer
```

### 2. Create a branch

Use a descriptive branch name:

```bash
git checkout -b fix/telegram-pairing-timeout
git checkout -b feat/add-matrix-channel
```

### 3. Make your changes

Keep the following in mind:

- **Bash style** — The script uses `set -Eeuo pipefail`. All new code must be compatible
- **No new dependencies** — Avoid introducing tools not already present in a base Ubuntu/Debian install
- **User-facing text** — Keep all output in English. Use existing `log_info`, `log_warn`, `log_error` helpers
- **Idempotency** — Re-running the script should not break an existing installation
- **Test on a clean VM** before submitting

### 4. Commit your changes

Write clear commit messages:

```bash
git commit -m "fix: handle timeout when Telegram API is unreachable"
git commit -m "feat: add Matrix channel quick setup"
git commit -m "docs: clarify UFW vs cloud security group"
```

### 5. Open a pull request

- Target the `main` branch
- Describe what the PR does and why
- Reference any related issues (`Closes #12`)

---

## 🧪 Testing Checklist

Before submitting, please verify:

- [ ] Fresh install works end-to-end on Ubuntu 22.04
- [ ] Re-running the script correctly enters management mode
- [ ] Uninstall removes all traces of OpenClaw
- [ ] No hardcoded paths or usernames outside of the global variables section
- [ ] Script passes `shellcheck install.sh` with no errors or warnings

Run shellcheck locally:

```bash
shellcheck install.sh
```

---

## 🗂 Code Structure

```
install.sh
├── Global variables & color definitions
├── Feature 1:  Dual-output logging (tee)
├── Feature 2:  Banner
├── Feature 4:  Step timing
├── Feature 5:  Spinner animation
├── Helper functions (log_info, run_as_oc, prompt_with_default, ...)
├── Feature 10: Management mode (check_existing_installation)
│   ├── show_web_url
│   ├── mgmt_upgrade
│   ├── mgmt_configure_model
│   ├── mgmt_set_active_model
│   ├── mgmt_health_check
│   ├── mgmt_uninstall
│   ├── mgmt_configure_channel
│   └── mgmt_telegram_pairing
├── Step 0: Environment & compatibility check
├── Step 1: Configuration collection
├── Step 2: System dependencies
├── Step 3: Dedicated user setup
├── Step 4: OpenClaw installation
├── Step 5: Base configuration & token generation
├── Step 6: AI model configuration wizard
├── Step 7: Message channel configuration
└── Step 8: Daemon install & start
```

---

## 📜 License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
