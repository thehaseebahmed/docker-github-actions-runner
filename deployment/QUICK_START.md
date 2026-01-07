# Quick Start Guide: GitHub Actions Runner Service on Debian

This is a condensed guide for experienced users. For detailed instructions, see [README.md](./README.md).

## Prerequisites

```bash
# Install Docker
sudo apt update && sudo apt install -y docker.io
sudo systemctl enable --now docker

# Install Chezmoi (optional but recommended)
sudo apt install -y chezmoi
# OR
sh -c "$(curl -fsLS get.chezmoi.io)"
```

## Fast Setup with Chezmoi (5 minutes)

```bash
# 1. Initialize Chezmoi
chezmoi init
cp -r deployment/chezmoi/* ~/.local/share/chezmoi/

# 2. Configure
chezmoi edit ~/.local/share/chezmoi/.chezmoidata.yaml
# Update: repo_url, access_token, instance_count (3-5)

# 3. Preview and apply
chezmoi diff
sudo chezmoi apply

# 4. Create directories and pull image
sudo mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}
sudo docker pull myoung34/github-runner:debian-bookworm

# 5. Start services
sudo systemctl daemon-reload
sudo systemctl enable --now github-runner.target
```

## Manual Setup (10 minutes)

```bash
# 1. Copy service files
sudo cp deployment/systemd/github-runner@.service /etc/systemd/system/
sudo cp deployment/systemd/github-runner.target /etc/systemd/system/

# 2. Create config directory
sudo mkdir -p /etc/github-runner

# 3. Create environment files (edit each with your settings)
for i in {1..5}; do
  sudo cp deployment/env/runner-$i.env.example /etc/github-runner/runner-$i.env
  # Edit: REPO_URL, ACCESS_TOKEN
  sudo nano /etc/github-runner/runner-$i.env
  sudo chmod 600 /etc/github-runner/runner-$i.env
done

# 4. Create working directories
sudo mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}

# 5. Pull image and start
sudo docker pull myoung34/github-runner:debian-bookworm
sudo systemctl daemon-reload
sudo systemctl enable --now github-runner.target
```

## Essential Environment Variables

```bash
# Required
RUNNER_SCOPE=repo                                    # or "org" or "ent"
REPO_URL=https://github.com/YOUR_ORG/YOUR_REPO      # for repo scope
ACCESS_TOKEN=ghp_YourGitHubPATToken                 # GitHub Personal Access Token

# Ephemeral configuration
EPHEMERAL=true
DISABLE_AUTO_UPDATE=true

# Identity
RUNNER_NAME_PREFIX=debian-runner-1
LABELS=debian,docker,ephemeral,self-hosted,instance-1
```

## Common Commands

### Status and Monitoring
```bash
# Check all runners
sudo systemctl status github-runner.target

# Check specific runner
sudo systemctl status github-runner@1.service

# View logs (all runners)
sudo journalctl -u 'github-runner@*' -f

# View logs (specific runner)
sudo journalctl -u github-runner@1.service -f

# Check Docker containers
sudo docker ps
```

### Service Management
```bash
# Restart all runners
sudo systemctl restart github-runner.target

# Restart specific runner
sudo systemctl restart github-runner@3.service

# Stop all runners
sudo systemctl stop github-runner.target

# Start all runners
sudo systemctl start github-runner.target

# Disable on boot
sudo systemctl disable github-runner.target
```

### Updates and Maintenance
```bash
# Update Docker image
sudo docker pull myoung34/github-runner:debian-bookworm
sudo systemctl restart github-runner.target

# Update configuration (Chezmoi)
chezmoi edit ~/.local/share/chezmoi/.chezmoidata.yaml
sudo chezmoi apply
sudo systemctl restart github-runner.target

# Update configuration (Manual)
sudo nano /etc/github-runner/runner-1.env
sudo systemctl restart github-runner@1.service

# Clean up old containers
sudo docker container prune -f
sudo docker image prune -a -f
```

## Troubleshooting One-Liners

```bash
# Test runner manually
sudo docker run --rm --env-file /etc/github-runner/runner-1.env \
  myoung34/github-runner:debian-bookworm

# Check environment file
sudo cat /etc/github-runner/runner-1.env

# View last 50 log lines
sudo journalctl -u github-runner@1.service -n 50 --no-pager

# Check Docker daemon
sudo systemctl status docker

# Test GitHub connectivity
curl -I https://github.com

# View resource usage
sudo docker stats

# Check disk usage
df -h /opt/github-runner
```

## Verify Deployment

After starting services:

1. **Check systemd**: `sudo systemctl status github-runner.target`
2. **Check Docker**: `sudo docker ps` (should see 5 containers)
3. **Check GitHub**: Go to repo **Settings** → **Actions** → **Runners**
4. **Test workflow**: Create and trigger a test workflow with `runs-on: self-hosted`

## Architecture Overview

```
┌─────────────────────────────────────────────────┐
│  github-runner.target                           │
│  (systemd target - manages all runners)         │
└────────┬────────────────────────────────────────┘
         │
         ├─── github-runner@1.service ──┐
         ├─── github-runner@2.service   │
         ├─── github-runner@3.service   ├── Systemd Services
         ├─── github-runner@4.service   │
         └─── github-runner@5.service ──┘
                     │
                     ├─── /etc/github-runner/runner-N.env (config)
                     ├─── /opt/github-runner/work-N (workdir)
                     └─── Docker Container (ephemeral)
                              │
                              └─── GitHub Actions Runner Process
                                       │
                                       └─── Executes workflow jobs
```

## How Ephemeral Runners Work

1. **Service starts** → Docker container launches
2. **Runner registers** with GitHub using ACCESS_TOKEN
3. **Waits for job** → Shows as "Idle" in GitHub
4. **Job assigned** → Runner executes workflow
5. **Job completes** → Runner deregisters and exits
6. **Container stops** → systemd detects exit
7. **Auto-restart** → Back to step 1 (new container, clean state)

This cycle ensures each job runs in a fresh, clean environment!

## Scaling Guide

### Run 3 runners instead of 5:
```bash
# Stop and disable runners 4 and 5
sudo systemctl disable --now github-runner@{4,5}.service

# Update .chezmoidata.yaml
instance_count: 3

# Reapply
sudo chezmoi apply /etc/systemd/system/github-runner.target
sudo systemctl daemon-reload
```

### Add more runners (6-10):
```bash
# Create new env files
sudo cp /etc/github-runner/runner-1.env /etc/github-runner/runner-6.env
# Edit and customize runner-6.env through runner-10.env

# Update target file to include new instances

# Start new services
sudo systemctl start github-runner@{6..10}.service
```

## Security Checklist

- [ ] Environment files have 600 permissions (`ls -la /etc/github-runner/`)
- [ ] ACCESS_TOKEN not committed to git
- [ ] Firewall configured (if needed)
- [ ] Docker daemon secured
- [ ] Regular image updates scheduled
- [ ] Logs monitored for suspicious activity
- [ ] Workflow approval enabled for forks (public repos)

## Common Issues

| Issue | Quick Fix |
|-------|----------|
| Runners not appearing | Check `ACCESS_TOKEN` and `REPO_URL` |
| Container won't start | Check logs: `journalctl -u github-runner@1.service` |
| Permission denied | Fix: `sudo chmod 600 /etc/github-runner/*.env` |
| High CPU usage | Reduce runners or check for runaway jobs |
| Disk space full | Run: `sudo docker system prune -a -f` |

## Getting Help

- **Detailed docs**: [deployment/README.md](./README.md)
- **Chezmoi guide**: [deployment/chezmoi/README.md](./chezmoi/README.md)
- **Docker runner**: https://github.com/myoung34/docker-github-actions-runner
- **GitHub docs**: https://docs.github.com/en/actions/hosting-your-own-runners

## Test Workflow Example

Create `.github/workflows/test.yml`:

```yaml
name: Test Self-Hosted Runner
on: workflow_dispatch

jobs:
  test:
    runs-on: self-hosted
    steps:
      - run: echo "Hello from $RUNNER_NAME"
      - run: docker --version
      - run: uname -a
```

Trigger manually from Actions tab → "Test Self-Hosted Runner" → Run workflow

---

**That's it!** You now have 3-5 ephemeral GitHub Actions runners running as services on your Debian server.
