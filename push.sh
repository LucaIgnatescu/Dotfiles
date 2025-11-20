#!/usr/bin/env bash
# Push dotfiles from various locations to the repository
set -euo pipefail

repo_dir="$(pwd)"

echo "🔄 Syncing dotfiles to repository..."

# Function to copy files/directories safely
copy_if_exists() {
  local src="$1" dst="$2"
  if [[ -e "$src" ]]; then
    echo "  📂 Copying $src"
    mkdir -p "$(dirname "$dst")"
    cp -r "$src" "$dst"
    return 0
  else
    echo "  ⚠️  Skipping $src (not found)"
    return 1
  fi
}

# Copy ~/.config maintaining directory structure
if [[ -d "$HOME/.config" ]]; then
  echo "📁 Syncing ~/.config..."
  # Only sync specific config directories to avoid bloat
  config_dirs=(
    "nvim"
    "tmux" 
    "kitty"
    "git"
    "zsh"
    "bash"
    "vim"
    "alacritty"
    "wezterm"
  )
  
  for dir in "${config_dirs[@]}"; do
    if [[ -d "$HOME/.config/$dir" ]]; then
      echo "  📂 Copying $HOME/.config/$dir"
      mkdir -p "$repo_dir/$dir"
      cp -r "$HOME/.config/$dir/"* "$repo_dir/$dir/" 2>/dev/null || true
    fi
  done
fi

# Copy ~/.claude/CLAUDE.md to claude/CLAUDE.md in repo
if [[ -f "$HOME/.claude/CLAUDE.md" ]]; then
  echo "📂 Copying ~/.claude/CLAUDE.md"
  mkdir -p "$repo_dir/claude"
  cp "$HOME/.claude/CLAUDE.md" "$repo_dir/claude/CLAUDE.md"
fi

# Copy common dotfiles from home directory
echo "🏠 Syncing home directory dotfiles..."
home_files=(
  ".zshrc"
  ".bashrc" 
  ".bash_profile"
  ".vimrc"
  ".gitconfig"
  ".gitignore_global"
  ".tmux.conf"
  ".inputrc"
  ".editorconfig"
)

for file in "${home_files[@]}"; do
  copy_if_exists "$HOME/$file" "$repo_dir/$file" || true
done

# Git operations
echo "📤 Committing and pushing changes..."
git add . || { echo "❌ Failed to add files"; exit 1; }

# Check if there are changes to commit
if git diff --staged --quiet; then
  echo "✅ No changes to commit"
else
  echo "📝 Committing changes..."
  git commit -m "dotfiles: $(date '+%Y-%m-%d %H:%M:%S')" || { echo "❌ Failed to commit"; exit 1; }
  echo "🚀 Pushing to remote..."

  # Get current branch name
  current_branch=$(git branch --show-current)

  # Retry logic for git push with exponential backoff
  max_retries=4
  retry_count=0
  retry_delay=2

  while [ $retry_count -lt $max_retries ]; do
    if git push -u origin "$current_branch"; then
      echo "✅ Dotfiles pushed successfully!"
      break
    else
      retry_count=$((retry_count + 1))
      if [ $retry_count -lt $max_retries ]; then
        echo "⚠️  Push failed, retrying in ${retry_delay}s... (attempt $((retry_count + 1))/$max_retries)"
        sleep $retry_delay
        retry_delay=$((retry_delay * 2))
      else
        echo "❌ Failed to push after $max_retries attempts"
        exit 1
      fi
    fi
  done
fi