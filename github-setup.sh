#!/usr/bin/env bash
set -euo pipefail

read -rp "Enter your GitHub email: " email
if [ -z "$email" ]; then
  echo "Email cannot be empty." >&2
  exit 1
fi

key_path="${HOME}/.ssh/id_ecdsa"

mkdir -p "${HOME}/.ssh"
chmod 700 "${HOME}/.ssh"

ssh-keygen -t ecdsa -b 384 -C "$email" -f "$key_path"

if [ -z "${SSH_AUTH_SOCK:-}" ]; then
  eval "$(ssh-agent -s)" >/dev/null
fi

ssh-add "$key_path"

echo ""
echo "Public key (${key_path}.pub):"
cat "${key_path}.pub"
echo ""
echo "Add this key to GitHub: Settings -> SSH and GPG keys -> New SSH key."
read -rp "Press Enter after adding the key to your GitHub account..."

set +e
ssh -T git@github.com
exit_code=$?
set -e

exit "$exit_code"
