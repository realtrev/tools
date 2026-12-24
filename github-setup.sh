#!/usr/bin/env bash
set -euo pipefail

current_email="$(git config --global --get user.email || true)"
if [ -n "$current_email" ]; then
  read -rp "Current Git email [${current_email}]. Enter new email (leave blank to keep): " new_email
  email="${new_email:-$current_email}"
else
  read -rp "Enter your GitHub email: " email
  if [ -z "$email" ]; then
    echo "Email cannot be empty." >&2
    exit 1
  fi
fi

current_name="$(git config --global --get user.name || true)"
if [ -n "$current_name" ]; then
  read -rp "Current Git name [${current_name}]. Enter new name (leave blank to keep): " new_name
  git_name="${new_name:-$current_name}"
else
  read -rp "Enter your Git name: " git_name
  if [ -z "$git_name" ]; then
    echo "Name cannot be empty." >&2
    exit 1
  fi
fi

git config --global user.email "$email"
git config --global user.name "$git_name"

key_name="github_auth_key"
key_path="${HOME}/.ssh/${key_name}"

mkdir -p "${HOME}/.ssh"
chmod 700 "${HOME}/.ssh"

generate_key() {
  rm -f "$key_path" "${key_path}.pub"
  ssh-keygen -t ecdsa -b 384 -C "$email" -f "$key_path"
}

if [ -e "$key_path" ] || [ -e "${key_path}.pub" ]; then
  read -rp "Key ${key_path} already exists. Regenerate it? [y/N]: " regen
  case "${regen,,}" in
    y|yes)
      generate_key
      ;;
    *)
      if [ ! -f "$key_path" ] || [ ! -f "${key_path}.pub" ]; then
        echo "Incomplete key pair at ${key_path}." >&2
        exit 1
      fi
      ;;
  esac
else
  generate_key
fi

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
