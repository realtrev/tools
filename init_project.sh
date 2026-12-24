#!/bin/bash

# 1. Check git credentials
if ! git config --global user.name > /dev/null 2>&1 || ! git config --global user.email > /dev/null 2>&1; then
    echo "Warning: Git credentials are not set."
    echo "It is highly recommended to run the github setup script first."
    echo "Command: bash (curl -fsSL https://raw.githubusercontent.com/realtrev/tools/HEAD/github-setup.sh | psub)"
    echo ""
    read -p "Do you want to continue anyway? (y/n): " confirm
    if [[ $confirm != "y" && $confirm != "Y" ]]; then
        echo "Operation aborted."
        exit 1
    fi
fi

# 2. Confirm starting a new project
read -p "Do you want to start a new project in the current repository? (y/n): " start_confirm
if [[ $start_confirm != "y" && $start_confirm != "Y" ]]; then
    echo "Operation aborted."
    exit 1
fi

# 3. Handle Repository URL
# Check if origin already exists
if ! git remote | grep -q "origin"; then
    read -p "Would you like to create a new repository on GitHub? (y/n): " create_new
    if [[ $create_new == "y" || $create_new == "Y" ]]; then
        echo "Opening GitHub's 'New Repository' page..."
        xdg-open https://github.com/new
        echo "----------------------------------------------------------------------"
        echo "Instructions:"
        echo "1. Create your new repository (public or private)."
        echo "2. Copy the repository URL."
        echo "----------------------------------------------------------------------"
    fi
fi

read -p "Please provide the URL for the git repository: " repo_url

# 4. Initialize git if not initialized
if ! git rev-parse --is-inside-work-tree > /dev/null 2>&1; then
    echo "Initializing git..."
    git init
fi

# 4.5. Handle Branch Name
read -p "Would you like to rename the default branch? (y/n): " rename_branch
if [[ $rename_branch == "y" || $rename_branch == "Y" ]]; then
    read -p "Enter the new branch name: " new_branch_name
    if [[ -n "$new_branch_name" ]]; then
        read -p "Would you like to update your global git config to use this as the default branch for future projects? (y/n): " update_config
        if [[ $update_config == "y" || $update_config == "Y" ]]; then
            git config --global init.defaultBranch "$new_branch_name"
            echo "Global git config updated to use '$new_branch_name' as default branch."
        fi
        git branch -M "$new_branch_name"
        echo "Current branch renamed to '$new_branch_name'."
    fi
fi

# 5. Set origin using SSH
# This part attempts to convert an HTTPS URL to an SSH URL if necessary
if [[ $repo_url == http* ]]; then
    # Convert https://github.com/user/repo.git to git@github.com:user/repo.git
    ssh_url=$(echo "$repo_url" | sed -E 's|https://github.com/([^/]+)/([^/]+).*\.git|git@github.com:\1/\2.git|')
    echo "Converting HTTPS URL to SSH: $ssh_url"
    
    if git remote | grep -q "origin"; then
        git remote set-url origin "$ssh_url"
    else
        git remote add origin "$ssh_url"
    fi
else
    if git remote | grep -q "origin"; then
        git remote set-url origin "$repo_url"
    else
        git remote add origin "$repo_url"
    fi
fi

# 6. Confirm with git fetch
echo "Fetching from origin..."
git fetch

if [ $? -eq 0 ]; then
    echo "Success! Project initialized and fetched."
else
    echo "Error: git fetch failed."
    exit 1
fi
