# OpenClaw Installer

> A one-click installation and configuration script for [OpenClaw](https://github.com/openclaw/openclaw) — a self-hosted AI gateway that connects Claude, GPT, Gemini, and GitHub Copilot to messaging platforms like Telegram, Discord, WhatsApp, Slack, and more.

---

## ✨ Features

- **One-click setup** — Installs Node.js 22, pnpm, Docker, and OpenClaw automatically
- **Multi-model support** — GitHub Copilot, Claude, GPT, Gemini, and more
- **Multi-channel support** — Telegram, Discord, WhatsApp, Slack, Feishu, and more
- **Smart management mode** — Re-run the script anytime to upgrade, reconfigure, or uninstall
- **Auto swap** — Detects low memory and adds swap automatically
- **Secure by default** — Runs OpenClaw under a dedicated `openclaw` user with a randomly generated auth token on every install
- **Docker sandbox** — Optional isolated execution environment for AI-generated code
- **Pure Bash** — No Ansible, no Python dependencies, lightweight and fast

---

## 📋 Requirements

| Item | Requirement |
|------|-------------|
| OS | Ubuntu 20.04+ / Debian 11+ |
| Architecture | x86_64 or aarch64 |
| RAM | 1GB minimum (2GB recommended) |
| Disk | 2GB free space |
| Privileges | Must be run as root |
| Network | Access to npmjs.org and github.com |

---

## 🚀 Quick Start

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/diaoyulao9657/openclaw-installer/main/install.sh)
```

Or clone and run locally:

```bash
git clone https://github.com/diaoyulao9657/openclaw-installer.git
cd openclaw-installer
sudo bash install.sh
```

## 📸 Screenshots

**Interactive installation — configuration & pre-install summary**

![Installation](assets/screenshot-install.png)

**Management mode — upgrade, reconfigure, or uninstall on re-run**

![Management Mode](assets/screenshot-management.png)

## Telegram Bot Preview

![Telegram Bot](assets/bot.png)

---

## 📦 What Gets Installed

| Component | Version | Purpose |
|-----------|---------|---------|
| Node.js | v22 | Runtime for OpenClaw |
| pnpm | Latest | Package manager |
| Docker | Latest | Sandbox for AI code execution (optional) |
| OpenClaw | Latest | AI gateway core |

All components are installed under a dedicated system user `openclaw` to isolate permissions from the rest of the system.

---

## 🛠 Installation Steps

The script walks you through the following steps interactively:

1. **Environment check** — OS compatibility, memory, disk, network
2. **Configuration** — Port, bind mode, Docker, UFW preferences
3. **Summary confirmation** — Review settings before anything is installed
4. **System dependencies** — curl, git, Node.js, pnpm, Docker
5. **Dedicated user** — Creates the `openclaw` system user
6. **OpenClaw core** — Installs via pnpm
7. **Base config** — Port, bind mode, auth token, HTTP access settings
8. **AI model** — Interactive wizard to connect your AI provider
9. **Message channel** — Quick setup for Telegram, Discord, Slack, etc.
10. **Daemon** — Installs and starts the systemd service

---

## 🔁 Management Mode

Re-running the script on a machine with OpenClaw already installed automatically enters **management mode**:

```bash
sudo bash install.sh
```

Available actions:

- Upgrade to the latest version
- Change or add AI model providers
- Switch the active model
- Reconfigure message channels
- Telegram pairing assistant
- Health check and diagnostics
- Full reinstall
- Complete uninstall

---

## 🌐 Accessing the Web Console

### Recommended: SSH Tunnel (Full Features)

Browsers require HTTPS or `localhost` to enable full Web Chat functionality. SSH tunneling provides this securely:

```bash
# Run on your local machine
ssh -N -L 18789:127.0.0.1:18789 root@<your-server-ip>
```

Then open in your browser:

```
http://localhost:18789/?token=<your-token>
```

### Direct HTTP Access (Config Only)

```
http://<server-ip>:18789/?token=<your-token>
```

> ⚠️ Direct HTTP access has limited functionality. Web Chat features require a secure context (HTTPS or localhost).

---

## ⚙️ Gateway Bind Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| `loopback` | `127.0.0.1` only | Most secure, SSH tunnel required |
| `lan` | `0.0.0.0` | VPS with cloud security group |
| `tailnet` | Tailscale network | Private mesh network access |
| `auto` | Auto-detect | Let the script decide |

---

## 🔒 Security Notes

- A **random 48-character auth token** is generated on every fresh install
- OpenClaw runs as a **dedicated unprivileged user** (`openclaw`)
- Docker sandbox isolates AI-generated code from the host system
- UFW is optional — most cloud providers (AWS, Oracle, GCP) already provide security groups at the network level

---

## 🩺 Troubleshooting

**Port not accessible from the internet?**

Most cloud providers block ports by default. You need to open the port in your cloud security group:

- **Oracle Cloud**: Networking → VCN → Security List → Add Ingress Rule (TCP, `0.0.0.0/0`, port `18789`)
- **AWS**: EC2 → Security Groups → Inbound Rules → Add TCP `18789`
- **GCP**: VPC → Firewall Rules → Allow TCP `18789`

Also check for OS-level iptables rules (common on Oracle Cloud):

```bash
iptables -I INPUT -p tcp --dport 18789 -j ACCEPT
```

**Check service status:**

```bash
sudo su - openclaw
openclaw daemon status
openclaw logs
openclaw doctor
```

---

## 📂 Supported Channels

| Channel | Quick Setup | Notes |
|---------|-------------|-------|
| Telegram | ✅ | Bot Token + auto pairing |
| Discord | ✅ | Bot Token |
| WhatsApp | ⚠️ | QR code via Web Console |
| Slack | ✅ | Bot Token (xoxb-...) |
| Feishu | ✅ | App ID + App Secret |
| Others | ✅ | Via full wizard |

---

## 🔑 Get Your API Key

You'll need an API key from at least one AI provider to use OpenClaw. Here are the official links:

| Provider | Models | API Key Page |
|----------|--------|--------------|
| OpenAI | GPT-4o, GPT-4.1, o3... | [platform.openai.com/api-keys](https://platform.openai.com/api-keys) |
| Anthropic | Claude Opus, Sonnet, Haiku... | [console.anthropic.com/settings/keys](https://console.anthropic.com/settings/keys) |
| Google | Gemini 2.5 Pro/Flash... | [aistudio.google.com/apikey](https://aistudio.google.com/apikey) |
| DeepSeek | DeepSeek-V3, R1... | [platform.deepseek.com/api_keys](https://platform.deepseek.com/api_keys) |
| xAI | Grok-4, Grok-3... | [console.x.ai](https://console.x.ai) |
| Groq | Llama, Mixtral (fast inference) | [console.groq.com/keys](https://console.groq.com/keys) |
| Mistral | Mistral Large, Codestral... | [console.mistral.ai/api-keys](https://console.mistral.ai/api-keys) |
| TokenMix *(Custom Provider)* | 300+ models unified | [tokenmix.ai](https://tokenmix.ai) |

> 💡 **TokenMix** is an OpenAI-compatible API gateway that gives you access to 300+ models (GPT, Claude, Gemini, DeepSeek and more) with a single key. In the OpenClaw setup wizard, select **Custom Provider** and set the base URL to `https://api.tokenmix.ai/v1`. Up to 80% cheaper than official rates. [Get your key →](https://tokenmix.ai)

---

## 🗑 Uninstall

Run the script and select **"Completely uninstall OpenClaw"** from the management menu, or manually:

```bash
sudo bash install.sh
# Select: Completely uninstall OpenClaw
```

This removes the `openclaw` user, all configuration data, and the systemd service. Node.js and Docker are left intact.

---

## 📄 License

[MIT](LICENSE)

---

## 🤝 Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) before submitting a pull request.
