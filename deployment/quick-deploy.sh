#!/bin/bash
# Quick deployment script for GitHub Actions Runner
# Usage: sudo ./quick-deploy.sh <repo-url> <github-token>

set -e

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root or with sudo"
  exit 1
fi

if [ $# -ne 2 ]; then
  echo "Usage: sudo $0 <repo-url> <github-token>"
  echo "Example: sudo $0 https://github.com/myorg/myrepo ghp_xxxxxxxxxxxx"
  exit 1
fi

REPO_URL="$1"
GITHUB_TOKEN="$2"

echo "==> Cleaning up any existing installation..."
rm -f /etc/systemd/system/github-runner@.service
rm -f /etc/systemd/system/github-runner.target
rm -rf /etc/github-runner

echo "==> Installing systemd service files..."
cp deployment/systemd/github-runner@.service /etc/systemd/system/
cp deployment/systemd/github-runner.target /etc/systemd/system/
chmod 644 /etc/systemd/system/github-runner@.service
chmod 644 /etc/systemd/system/github-runner.target

echo "==> Creating configuration directory..."
mkdir -p /etc/github-runner

echo "==> Creating environment files..."
for i in {1..5}; do
  cp deployment/env/runner-$i.env.example /etc/github-runner/runner-$i.env
  # Update REPO_URL and ACCESS_TOKEN
  sed -i "s|https://github.com/YOUR_ORG/YOUR_REPO|$REPO_URL|g" /etc/github-runner/runner-$i.env
  sed -i "s|YOUR_GITHUB_PAT_TOKEN|$GITHUB_TOKEN|g" /etc/github-runner/runner-$i.env
  chmod 600 /etc/github-runner/runner-$i.env
done

echo "==> Creating working directories..."
mkdir -p /opt/github-runner/{work-1,work-2,work-3,work-4,work-5}

echo "==> Pulling Docker image..."
docker pull myoung34/github-runner:debian-bookworm

echo "==> Enabling and starting services..."
systemctl daemon-reload
systemctl enable github-runner.target
systemctl start github-runner.target

echo ""
echo "==> Deployment complete!"
echo ""
echo "Check status with:"
echo "  systemctl status github-runner.target"
echo ""
echo "View logs with:"
echo "  journalctl -u 'github-runner@*' -f"
echo ""
echo "Your runners should appear in GitHub at:"
echo "  $REPO_URL/settings/actions/runners"
