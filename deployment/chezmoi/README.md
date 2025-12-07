# Chezmoi Configuration for GitHub Actions Runner

This directory contains Chezmoi templates for managing GitHub Actions Runner configuration on your Debian server.

## Directory Structure

```
deployment/chezmoi/
├── .chezmoidata.yaml                           # Template variables configuration
├── etc/
│   ├── systemd/system/
│   │   ├── github-runner@.service.tmpl        # Systemd service template
│   │   └── github-runner.target.tmpl          # Systemd target template
│   └── private_github-runner/
│       ├── private_runner-1.env.tmpl          # Runner 1 environment config
│       ├── private_runner-2.env.tmpl          # Runner 2 environment config
│       ├── private_runner-3.env.tmpl          # Runner 3 environment config
│       ├── private_runner-4.env.tmpl          # Runner 4 environment config
│       └── private_runner-5.env.tmpl          # Runner 5 environment config
└── README.md                                   # This file
```

## Prerequisites

1. **Install Chezmoi**:
   ```bash
   # On Debian/Ubuntu
   sudo apt update
   sudo apt install chezmoi

   # Or using the install script
   sh -c "$(curl -fsLS get.chezmoi.io)"
   ```

2. **Install Docker**:
   ```bash
   sudo apt update
   sudo apt install docker.io docker-compose
   sudo systemctl enable docker
   sudo systemctl start docker
   ```

3. **Get GitHub Personal Access Token**:
   - Go to GitHub Settings → Developer settings → Personal access tokens → Tokens (classic)
   - Generate new token with `repo` scope (for private repos) or `public_repo` (for public repos)
   - For organization runners, you need `admin:org` scope
   - Save the token securely

## Setup Instructions

### 1. Initialize Chezmoi with This Repository

If you haven't initialized Chezmoi yet:

```bash
# Initialize chezmoi source directory
chezmoi init

# Copy the deployment/chezmoi directory to your chezmoi source
cp -r deployment/chezmoi/* ~/.local/share/chezmoi/
```

If you already have Chezmoi configured:

```bash
# Just copy the files to your chezmoi source
cp -r deployment/chezmoi/etc ~/.local/share/chezmoi/
cp deployment/chezmoi/.chezmoidata.yaml ~/.local/share/chezmoi/
```

### 2. Configure Your Settings

Edit the Chezmoi data file:

```bash
chezmoi edit ~/.local/share/chezmoi/.chezmoidata.yaml
```

Update these important values:

```yaml
github_runner:
  # Your GitHub repository URL
  repo_url: "https://github.com/YOUR_ORG/YOUR_REPO"

  # Your GitHub PAT token (IMPORTANT: Keep this secure!)
  access_token: "ghp_YourActualTokenHere"

  # Number of runner instances (3-5 recommended)
  instance_count: 5

  # Custom labels for your runners
  labels: "debian,docker,ephemeral,self-hosted"
```

### 3. Preview Changes

Before applying, review what Chezmoi will do:

```bash
# See what files will be created/modified
chezmoi diff

# See the actual content that will be written
chezmoi cat /etc/systemd/system/github-runner@.service
chezmoi cat /etc/github-runner/runner-1.env
```

### 4. Apply Configuration

Apply the configuration to your system:

```bash
# Apply all changes (requires sudo for system files)
sudo chezmoi apply

# Or apply specific files
sudo chezmoi apply /etc/systemd/system/github-runner@.service
sudo chezmoi apply /etc/systemd/system/github-runner.target
sudo chezmoi apply /etc/github-runner/
```

### 5. Create Working Directories

Create the runner working directories:

```bash
sudo mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}
sudo chmod 755 /opt/github-runner
```

### 6. Pull Docker Image

Pull the GitHub Runner Docker image:

```bash
sudo docker pull myoung34/github-runner:debian-bookworm
```

### 7. Enable and Start Services

```bash
# Reload systemd to recognize new services
sudo systemctl daemon-reload

# Enable the target to start on boot
sudo systemctl enable github-runner.target

# Start all runner instances
sudo systemctl start github-runner.target

# Or start individual instances
sudo systemctl start github-runner@1.service
sudo systemctl start github-runner@2.service
sudo systemctl start github-runner@3.service
sudo systemctl start github-runner@4.service
sudo systemctl start github-runner@5.service
```

## Managing the Runners

### Check Status

```bash
# Check all runners
sudo systemctl status github-runner.target

# Check individual runner
sudo systemctl status github-runner@1.service

# View logs
sudo journalctl -u github-runner@1.service -f

# View logs for all runners
sudo journalctl -u 'github-runner@*' -f
```

### Stop/Start Runners

```bash
# Stop all runners
sudo systemctl stop github-runner.target

# Stop individual runner
sudo systemctl stop github-runner@1.service

# Restart all runners
sudo systemctl restart github-runner.target

# Restart individual runner
sudo systemctl restart github-runner@1.service
```

### Disable Runners

```bash
# Disable all runners from starting on boot
sudo systemctl disable github-runner.target

# Stop and disable
sudo systemctl disable --now github-runner.target
```

## Updating Configuration

When you need to update your configuration:

1. Edit the Chezmoi data file:
   ```bash
   chezmoi edit ~/.local/share/chezmoi/.chezmoidata.yaml
   ```

2. Preview changes:
   ```bash
   chezmoi diff
   ```

3. Apply changes:
   ```bash
   sudo chezmoi apply
   ```

4. Restart services to pick up new configuration:
   ```bash
   sudo systemctl restart github-runner.target
   ```

## Security Considerations

### Protecting Your Access Token

The `.chezmoidata.yaml` file contains your GitHub access token. Consider these security options:

#### Option 1: Use Chezmoi's age Encryption

```bash
# Install age
sudo apt install age

# Generate a key
age-keygen -o ~/.config/chezmoi/key.txt

# Edit chezmoi config to use encryption
cat >> ~/.config/chezmoi/chezmoi.toml << EOF
encryption = "age"
[age]
    identity = "~/.config/chezmoi/key.txt"
    recipient = "age1..."  # Use the public key from key.txt
EOF

# Encrypt the data file
chezmoi encrypt .chezmoidata.yaml
```

#### Option 2: Use Environment Variables

Instead of storing the token in `.chezmoidata.yaml`, source it from environment:

1. Edit `.chezmoidata.yaml`:
   ```yaml
   github_runner:
     access_token: "{{ env "GITHUB_RUNNER_TOKEN" }}"
   ```

2. Set the environment variable:
   ```bash
   export GITHUB_RUNNER_TOKEN="ghp_YourActualTokenHere"
   ```

3. Apply with the variable:
   ```bash
   sudo -E chezmoi apply
   ```

#### Option 3: Use GitHub App Authentication

Instead of PAT, configure GitHub App authentication in your environment files.

### File Permissions

The `private_` prefix in environment file names tells Chezmoi to set restrictive permissions (0600):

```bash
# These files will be created with mode 0600 (rw-------)
/etc/github-runner/runner-1.env
/etc/github-runner/runner-2.env
# etc...
```

## Troubleshooting

### Runners Not Appearing in GitHub

1. Check service status:
   ```bash
   sudo systemctl status github-runner@1.service
   ```

2. Check logs for errors:
   ```bash
   sudo journalctl -u github-runner@1.service -n 100 --no-pager
   ```

3. Verify Docker is running:
   ```bash
   sudo systemctl status docker
   sudo docker ps
   ```

4. Verify network connectivity:
   ```bash
   curl -I https://github.com
   ```

5. Verify your access token has correct permissions

### Runners Failing to Start

1. Check environment file exists:
   ```bash
   ls -la /etc/github-runner/
   ```

2. Verify environment file has correct values:
   ```bash
   sudo cat /etc/github-runner/runner-1.env
   ```

3. Test Docker manually:
   ```bash
   sudo docker run --rm \
     --env-file /etc/github-runner/runner-1.env \
     myoung34/github-runner:debian-bookworm
   ```

### Ephemeral Runners Not Restarting

This is expected behavior! Ephemeral runners:
- Process ONE job and exit
- Systemd automatically restarts them (Restart=always)
- New container gets fresh state
- Old runner is automatically deregistered from GitHub

Check that the service has `Restart=always` in the systemd unit file.

## Advanced Configuration

### Adjusting Number of Instances

To change from 5 runners to 3:

1. Edit `.chezmoidata.yaml`:
   ```yaml
   github_runner:
     instance_count: 3
   ```

2. Apply changes:
   ```bash
   sudo chezmoi apply
   ```

3. Disable and stop unused instances:
   ```bash
   sudo systemctl disable --now github-runner@4.service
   sudo systemctl disable --now github-runner@5.service
   ```

4. Reload systemd:
   ```bash
   sudo systemctl daemon-reload
   ```

### Using Different Docker Images

To use Ubuntu instead of Debian:

1. Edit `.chezmoidata.yaml`:
   ```yaml
   github_runner:
     docker_image: "myoung34/github-runner:ubuntu-jammy"
   ```

2. Apply and restart:
   ```bash
   sudo chezmoi apply
   sudo systemctl restart github-runner.target
   ```

### Organization or Enterprise Runners

For organization-wide runners:

```yaml
github_runner:
  runner_scope: "org"
  org_name: "your-org-name"
  # Remove or comment out repo_url
```

For enterprise runners:

```yaml
github_runner:
  runner_scope: "ent"
  enterprise_name: "your-enterprise-name"
  # Remove or comment out repo_url
```

## References

- [Chezmoi Documentation](https://www.chezmoi.io/)
- [Docker GitHub Actions Runner](https://github.com/myoung34/docker-github-actions-runner)
- [GitHub Self-Hosted Runners](https://docs.github.com/en/actions/hosting-your-own-runners)
