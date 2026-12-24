#!/usr/bin/env bash
set -euo pipefail

SETUP_CMD='bash (curl -fsSL https://raw.githubusercontent.com/realtrev/tools/HEAD/github-setup.sh | psub)'

# 1. Check git credentials (user.name and user.email)
git_email="$(git config --get user.email 2>/dev/null || true)"
git_name="$(git config --get user.name 2>/dev/null || true)"

if [ -z "$git_email" ] || [ -z "$git_name" ]; then
  echo "Git credentials are not fully configured (user.email='${git_email:-unset}', user.name='${git_name:-unset}')."
  echo "Run the GitHub setup script first:"
  echo "  $SETUP_CMD"
  read -rp "Continue anyway? [y/N]: " proceed
  case "${proceed,,}" in
    y|yes) ;;
    *) exit 1 ;;
  esac
fi

# 2. Confirm current directory or move to a subfolder
subfolder=""
read -rp "Start the new project in the current directory? [Y/n]: " use_cwd
case "${use_cwd,,}" in
  n|no)
    read -rp "Enter subfolder name (blank to exit): " subfolder
    if [ -z "$subfolder" ]; then
      echo "No subfolder provided. Exiting."
      exit 0
    fi
    mkdir -p "$subfolder"
    cd "$subfolder"
    ;;
esac

# 3. Offer to open github.com/new, then get repository URL
open_url() {
  local url="$1"
  if command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$url" >/dev/null 2>&1 &
  elif command -v open >/dev/null 2>&1; then
    open "$url" >/dev/null 2>&1 &
  elif command -v wslview >/dev/null 2>&1; then
    wslview "$url" >/dev/null 2>&1 &
  else
    echo "Open this URL manually: $url"
  fi
}

read -rp "Open https://github.com/new in your browser? [y/N]: " open_gh
case "${open_gh,,}" in
  y|yes)
    open_url "https://github.com/new"
    ;;
esac

read -rp "Enter the Git repository URL: " repo_url
if [ -z "$repo_url" ]; then
  echo "Repository URL cannot be empty." >&2
  exit 1
fi

# 4. Initialize git if needed and configure SSH origin
parse_github_ssh_origin() {
  local url="$1"
  local user_repo=""

  if [[ "$url" =~ ^git@([^:]+):(.+)$ ]]; then
    local host="${BASH_REMATCH[1]}"
    user_repo="${BASH_REMATCH[2]}"
    user_repo="${user_repo%.git}"
    printf 'git@%s:%s.git\n' "$host" "$user_repo"
    return 0
  fi

  if [[ "$url" =~ ^https?://([^/]+)/(.+)$ ]]; then
    local host="${BASH_REMATCH[1]}"
    user_repo="${BASH_REMATCH[2]}"
    user_repo="${user_repo%.git}"
    printf 'git@%s:%s.git\n' "$host" "$user_repo"
    return 0
  fi

  return 1
}

key_path="${HOME}/.ssh/github_auth_key"
ssh_opts=(-o IdentitiesOnly=yes)
if [ -f "$key_path" ]; then
  ssh_opts+=(-i "$key_path")
fi

# Ensure ~/.ssh/config pins github_auth_key for github.com
mkdir -p "${HOME}/.ssh"
chmod 700 "${HOME}/.ssh"
ssh_config="${HOME}/.ssh/config"
if [ -f "$key_path" ] && ! grep -q "IdentityFile.*github_auth_key" "$ssh_config" 2>/dev/null; then
  {
    echo ""
    echo "Host github.com"
    echo "  HostName github.com"
    echo "  User git"
    echo "  IdentityFile ${key_path}"
    echo "  IdentitiesOnly yes"
  } >> "$ssh_config"
  chmod 600 "$ssh_config"
fi

ssh_origin="$(parse_github_ssh_origin "$repo_url")" || {
  echo "Could not parse username and repository from URL: $repo_url" >&2
  exit 1
}

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git init
fi

if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$ssh_origin"
else
  git remote add origin "$ssh_origin"
fi

# 5. Verify connectivity with git fetch (avoid GUI askpass popups)
GIT_SSH_COMMAND="ssh ${ssh_opts[*]} -o BatchMode=yes" \
  SSH_ASKPASS="" GIT_ASKPASS="" \
  git fetch origin

# 6. Check if repository is brand new (no commits / unborn HEAD)
if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
  current_branch="$(git symbolic-ref --short HEAD 2>/dev/null || git config --get init.defaultBranch || echo "main")"
  echo "Current default branch: ${current_branch}"
  read -rp "Enter a new default branch name (leave blank to keep): " new_branch

  if [ -n "$new_branch" ]; then
    git branch -M "$new_branch"
    read -rp "Set global git init.defaultBranch to '${new_branch}'? [y/N]: " set_global
    case "${set_global,,}" in
      y|yes)
        git config --global init.defaultBranch "$new_branch"
        ;;
    esac
  fi
fi

if [ -n "$subfolder" ]; then
  echo "Run: cd ${subfolder}"
fi
