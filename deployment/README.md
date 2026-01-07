# Deployment Guide: GitHub Actions Runner as a Debian Service

This guide shows you how to deploy 3-5 ephemeral GitHub Actions runners as systemd services on your Debian server.

## Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Deployment Options](#deployment-options)
  - [Option 1: Automated Deployment with Chezmoi (Recommended)](#option-1-automated-deployment-with-chezmoi-recommended)
  - [Option 2: Manual Deployment](#option-2-manual-deployment)
- [Post-Deployment](#post-deployment)
- [Monitoring and Maintenance](#monitoring-and-maintenance)
- [Troubleshooting](#troubleshooting)

## Overview

This deployment configuration provides:

- **5 ephemeral runner instances** (configurable to 3-5)
- **Automatic restart** after each job completion
- **Systemd service management** for easy control
- **Chezmoi integration** for configuration management
- **Docker-based** runners using `myoung34/github-runner`

### What are Ephemeral Runners?

Ephemeral runners:
- Execute **one job** and then automatically shut down
- Self-deregister from GitHub after job completion
- Provide a **clean environment** for every job
- Automatically **restart** via systemd to pick up the next job
- Ideal for **security** and **consistency**

## Prerequisites

### 1. System Requirements

- **Operating System**: Debian 11+ (Bookworm/Bullseye) or Ubuntu 20.04+
- **Architecture**: x86_64 (amd64) or ARM64
- **RAM**: Minimum 2GB, recommended 4GB+ per runner
- **Disk**: Minimum 20GB free space
- **CPU**: 2+ cores recommended for multiple runners

### 2. Required Software

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Docker
sudo apt install -y docker.io docker-compose

# Enable and start Docker
sudo systemctl enable docker
sudo systemctl start docker

# Verify Docker installation
sudo docker run hello-world

# Add your user to docker group (optional, for non-root access)
sudo usermod -aG docker $USER
# Log out and back in for group changes to take effect
```

### 3. GitHub Access Token

You need a GitHub Personal Access Token (PAT) with appropriate permissions:

#### For Repository Runners:
1. Go to **GitHub Settings** → **Developer settings** → **Personal access tokens** → **Tokens (classic)**
2. Click **Generate new token (classic)**
3. Select scopes:
   - `repo` (Full control of private repositories) - for private repos
   - OR `public_repo` (Access public repositories) - for public repos only
4. Generate and save the token securely

#### For Organization Runners:
1. Follow same steps as above
2. Additional scope required:
   - `admin:org` → `manage_runners:org`

#### For Enterprise Runners:
1. Must be a GitHub Enterprise Cloud customer
2. Token needs enterprise-level permissions

**IMPORTANT**: Treat your token like a password. Never commit it to git or share it publicly.

## Deployment Options

### Option 1: Automated Deployment with Chezmoi (Recommended)

Chezmoi provides configuration management, making it easy to update and maintain your runner configuration.

#### Step 1: Install Chezmoi

```bash
# Method 1: Package manager (Debian/Ubuntu)
sudo apt update
sudo apt install -y chezmoi

# Method 2: Install script (latest version)
sh -c "$(curl -fsLS get.chezmoi.io)"

# Verify installation
chezmoi --version
```

#### Step 2: Initialize Chezmoi

```bash
# Initialize chezmoi
chezmoi init

# Copy deployment files to chezmoi source directory
cd /path/to/docker-github-actions-runner
cp -r deployment/chezmoi/* ~/.local/share/chezmoi/
```

#### Step 3: Configure Your Settings

```bash
# Edit the configuration file
chezmoi edit ~/.local/share/chezmoi/.chezmoidata.yaml
```

Update these values in the editor:

```yaml
github_runner:
  # Number of runners (3-5 recommended)
  instance_count: 5

  # Docker image
  docker_image: "myoung34/github-runner:debian-bookworm"

  # Runner scope: "repo", "org", or "ent"
  runner_scope: "repo"

  # Repository URL (for repo scope)
  repo_url: "https://github.com/YOUR_ORG/YOUR_REPO"

  # GitHub Personal Access Token
  access_token: "ghp_YourActualGitHubTokenHere"

  # Runner configuration
  runner_group: "Default"
  labels: "debian,docker,ephemeral,self-hosted"

  # Other settings (defaults are usually fine)
  ephemeral: true
  disable_auto_update: true
```

For organization or enterprise scope, see [Chezmoi README](./chezmoi/README.md).

#### Step 4: Preview and Apply

```bash
# Preview what will be created
chezmoi diff

# See specific file content
chezmoi cat /etc/systemd/system/github-runner@.service
chezmoi cat /etc/github-runner/runner-1.env

# Apply configuration (requires sudo)
sudo chezmoi apply
```

#### Step 5: Create Working Directories

```bash
# Create runner working directories
sudo mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}
sudo chmod -R 755 /opt/github-runner
```

#### Step 6: Pull Docker Image

```bash
# Pull the runner image
sudo docker pull myoung34/github-runner:debian-bookworm
```

#### Step 7: Enable and Start Services

```bash
# Reload systemd
sudo systemctl daemon-reload

# Enable the target to start on boot
sudo systemctl enable github-runner.target

# Start all runners
sudo systemctl start github-runner.target

# Check status
sudo systemctl status github-runner.target
```

**Done!** Your runners should now appear in your GitHub repository under **Settings** → **Actions** → **Runners**.

For detailed Chezmoi usage, security considerations, and advanced configuration, see [Chezmoi README](./chezmoi/README.md).

---

### Option 2: Manual Deployment

If you prefer not to use Chezmoi, you can deploy manually.

#### Step 1: Create Configuration Directory

```bash
# Create directory for runner configuration
sudo mkdir -p /etc/github-runner
sudo chmod 755 /etc/github-runner
```

#### Step 2: Copy Systemd Service Files

```bash
cd /path/to/docker-github-actions-runner

# Copy service files
sudo cp deployment/systemd/github-runner@.service /etc/systemd/system/
sudo cp deployment/systemd/github-runner.target /etc/systemd/system/

# Set correct permissions
sudo chmod 644 /etc/systemd/system/github-runner@.service
sudo chmod 644 /etc/systemd/system/github-runner.target
```

#### Step 3: Create Environment Files

For each runner instance (1-5), create an environment file:

```bash
# Use the template
cd deployment/env

# Create runner 1 config
sudo cp runner-1.env.example /etc/github-runner/runner-1.env

# Edit with your settings
sudo nano /etc/github-runner/runner-1.env
```

Update these values in each file:

```bash
# Required: Repository/Organization/Enterprise
RUNNER_SCOPE=repo
REPO_URL=https://github.com/YOUR_ORG/YOUR_REPO

# Required: GitHub Token
ACCESS_TOKEN=ghp_YourActualGitHubTokenHere

# Ephemeral mode
EPHEMERAL=true
DISABLE_AUTO_UPDATE=true

# Runner identity
RUNNER_NAME_PREFIX=debian-runner-1
RANDOM_RUNNER_SUFFIX=true
RUNNER_GROUP=Default
LABELS=debian,docker,ephemeral,self-hosted,instance-1

# Working directory
RUNNER_WORKDIR=/tmp/runner/work

# Docker image
DOCKER_IMAGE=myoung34/github-runner:debian-bookworm

# Security
UNSET_CONFIG_VARS=true
```

Repeat for runners 2-5, changing the instance number and labels.

#### Step 4: Set File Permissions

```bash
# Restrict access to environment files (they contain secrets!)
sudo chmod 600 /etc/github-runner/runner-*.env
sudo chown root:root /etc/github-runner/runner-*.env
```

#### Step 5: Create Working Directories

```bash
# Create runner working directories
sudo mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}
sudo chmod -R 755 /opt/github-runner
```

#### Step 6: Pull Docker Image

```bash
sudo docker pull myoung34/github-runner:debian-bookworm
```

#### Step 7: Enable and Start Services

```bash
# Reload systemd to recognize new services
sudo systemctl daemon-reload

# Enable services to start on boot
sudo systemctl enable github-runner.target
sudo systemctl enable github-runner@{1..5}.service

# Start all runners
sudo systemctl start github-runner.target

# Or start individually
sudo systemctl start github-runner@1.service
sudo systemctl start github-runner@2.service
sudo systemctl start github-runner@3.service
sudo systemctl start github-runner@4.service
sudo systemctl start github-runner@5.service
```

## Post-Deployment

### Verify Runners are Active

#### Check Systemd Status

```bash
# Check all runners
sudo systemctl status github-runner.target

# Check individual runner
sudo systemctl status github-runner@1.service

# View real-time logs
sudo journalctl -u 'github-runner@*' -f
```

#### Check GitHub

1. Go to your repository on GitHub
2. Navigate to **Settings** → **Actions** → **Runners**
3. You should see 5 runners listed as "Idle" (waiting for jobs)

Expected runner names (with random suffix):
- `debian-runner-1-xyz123`
- `debian-runner-2-abc456`
- `debian-runner-3-def789`
- `debian-runner-4-ghi012`
- `debian-runner-5-jkl345`

### Test the Runners

Create a simple workflow in your repository:

```yaml
# .github/workflows/test-runner.yml
name: Test Self-Hosted Runners

on:
  workflow_dispatch:
  push:
    branches: [ main ]

jobs:
  test:
    runs-on: self-hosted
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Print runner info
        run: |
          echo "Runner name: $RUNNER_NAME"
          echo "Runner OS: $RUNNER_OS"
          echo "Runner arch: $RUNNER_ARCH"
          uname -a

      - name: Test Docker
        run: docker --version

      - name: List runner labels
        run: echo "Labels: debian,docker,ephemeral,self-hosted"
```

Trigger the workflow and watch your runners pick up jobs!

## Monitoring and Maintenance

### View Logs

```bash
# All runners
sudo journalctl -u 'github-runner@*' -f

# Specific runner
sudo journalctl -u github-runner@1.service -f

# Last 100 lines
sudo journalctl -u github-runner@1.service -n 100 --no-pager

# Logs since specific time
sudo journalctl -u 'github-runner@*' --since "1 hour ago"
```

### Check Docker Containers

```bash
# List running containers
sudo docker ps

# List all containers (including stopped)
sudo docker ps -a

# View container logs
sudo docker logs github-runner-1
```

### Service Management

```bash
# Restart all runners
sudo systemctl restart github-runner.target

# Restart specific runner
sudo systemctl restart github-runner@1.service

# Stop all runners
sudo systemctl stop github-runner.target

# Disable runners from starting on boot
sudo systemctl disable github-runner.target
```

### Update Docker Image

```bash
# Pull latest image
sudo docker pull myoung34/github-runner:debian-bookworm

# Restart runners to use new image
sudo systemctl restart github-runner.target
```

### Resource Monitoring

```bash
# Monitor CPU and memory usage
htop

# Docker stats
sudo docker stats

# Disk usage
df -h
sudo du -sh /opt/github-runner/*
```

## Troubleshooting

### Runners Not Appearing in GitHub

**Check service status:**
```bash
sudo systemctl status github-runner@1.service
```

**Check logs for errors:**
```bash
sudo journalctl -u github-runner@1.service -n 50
```

**Common issues:**
1. **Invalid token**: Check `ACCESS_TOKEN` in environment file
2. **Wrong repo URL**: Verify `REPO_URL` is correct
3. **Network issues**: Test `curl https://github.com`
4. **Docker not running**: `sudo systemctl status docker`

### Runners Showing as Offline

Ephemeral runners show as offline immediately after job completion. This is normal!

**To verify they're working:**
1. Check systemd service is running: `sudo systemctl status github-runner@1.service`
2. Check Docker container exists: `sudo docker ps`
3. Trigger a workflow and watch it get picked up

### Container Fails to Start

**Check environment file:**
```bash
sudo cat /etc/github-runner/runner-1.env
```

**Test Docker run manually:**
```bash
sudo docker run --rm \
  --env-file /etc/github-runner/runner-1.env \
  myoung34/github-runner:debian-bookworm
```

**Check Docker logs:**
```bash
sudo docker logs github-runner-1
```

### Permission Denied Errors

**Check file permissions:**
```bash
ls -la /etc/github-runner/
ls -la /opt/github-runner/
```

**Fix permissions:**
```bash
sudo chmod 600 /etc/github-runner/*.env
sudo chmod 755 /opt/github-runner
```

### High Resource Usage

**Limit concurrent jobs** by reducing number of runners:

1. Stop extra runners:
   ```bash
   sudo systemctl stop github-runner@4.service
   sudo systemctl stop github-runner@5.service
   sudo systemctl disable github-runner@4.service
   sudo systemctl disable github-runner@5.service
   ```

2. Update target to only include 1-3:
   ```bash
   sudo nano /etc/systemd/system/github-runner.target
   # Remove references to @4 and @5
   sudo systemctl daemon-reload
   ```

### Runner Token Expired

If using `RUNNER_TOKEN` instead of `ACCESS_TOKEN`:

**Problem**: Manual runner tokens expire after 1 hour

**Solution**: Use `ACCESS_TOKEN` (PAT) instead, which automatically generates new registration tokens

### Cleaning Up Old Containers

```bash
# Remove stopped containers
sudo docker container prune -f

# Remove unused images
sudo docker image prune -a -f

# Remove all unused objects
sudo docker system prune -a -f
```

## Advanced Topics

### Using Organization Runners

Edit environment files to use organization scope:

```bash
RUNNER_SCOPE=org
ORG_NAME=your-organization-name
# Remove REPO_URL
```

### GitHub App Authentication

For enhanced security, use GitHub App instead of PAT:

```bash
# In environment file
APP_ID=123456
APP_PRIVATE_KEY="-----BEGIN RSA PRIVATE KEY-----
...
-----END RSA PRIVATE KEY-----"
APP_LOGIN=your-github-username-or-org
# Remove ACCESS_TOKEN
```

### Custom Labels

Add custom labels to target specific workflows:

```bash
LABELS=debian,docker,ephemeral,self-hosted,gpu,large-memory
```

Then in workflows:
```yaml
runs-on: [self-hosted, gpu, large-memory]
```

### Persistent Runners (Not Recommended)

To use persistent instead of ephemeral runners:

```bash
# In environment file
EPHEMERAL=false
CONFIGURED_ACTIONS_RUNNER_FILES_DIR=/opt/github-runner/data-1

# Create data directory
sudo mkdir -p /opt/github-runner/data-1
```

**Note**: Ephemeral is recommended for better security and consistency.

## Security Best Practices

1. **Protect your tokens**: Never commit tokens to git
2. **Use restrictive permissions**: Environment files should be 600 (rw-------)
3. **Regular updates**: Keep Docker images updated
4. **Monitor logs**: Watch for suspicious activity
5. **Use firewall**: Restrict network access as needed
6. **Consider GitHub App**: More secure than PAT for production
7. **Use workflow approval**: For public repos, require approval for workflows from forks

## Scaling

### Adding More Runners

To scale from 5 to 10 runners:

1. Create additional environment files (`runner-6.env` through `runner-10.env`)
2. Update systemd target file to include new instances
3. Start new services: `sudo systemctl start github-runner@{6..10}.service`

### Auto-Scaling (Advanced)

For dynamic scaling based on queue depth, consider:
- [actions-runner-controller](https://github.com/actions/actions-runner-controller) (Kubernetes)
- AWS Auto Scaling Groups with user data scripts
- Custom monitoring + systemd template instantiation

## Support and Resources

- **Docker GitHub Runner Docs**: https://github.com/myoung34/docker-github-actions-runner
- **GitHub Self-Hosted Runners**: https://docs.github.com/en/actions/hosting-your-own-runners
- **Chezmoi Documentation**: https://www.chezmoi.io/
- **Systemd Documentation**: https://www.freedesktop.org/software/systemd/man/

## License

This deployment configuration is part of the docker-github-actions-runner project.
See the main repository LICENSE for details.
