#!/usr/bin/env bash
set -euo pipefail

key_path="${1:-$HOME/.ssh/id_ed25519_hostinger}"
comment="${2:-hostinger-vps}"

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

if [ -e "$key_path" ]; then
  echo "Key already exists: $key_path"
  exit 0
fi

ssh-keygen -t ed25519 -a 100 -C "$comment" -f "$key_path"
chmod 600 "$key_path"
chmod 644 "$key_path.pub"
ssh-add --apple-use-keychain "$key_path"

echo "Created key: $key_path"
echo "Public key:"
cat "$key_path.pub"

