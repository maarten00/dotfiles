#!/bin/sh

dotfiles_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

echo "Setting up your Mac..."

# Check for Oh My Zsh and install if we don't have it
if test ! $(which omz); then
  /bin/sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/HEAD/tools/install.sh)"
fi

# Check for Homebrew and install if we don't have it
if test ! $(which brew); then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> $HOME/.zprofile
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Removes .zshrc from $HOME (if it exists) and symlinks the .zshrc file from the .dotfiles
ln -sfn "$HOME/.dotfiles/.zshrc" "$HOME/.zshrc"

# Symlink the .zshenv file from the .dotfiles
ln -sfn "$HOME/.dotfiles/.zshenv" "$HOME/.zshenv"

# Symlink the Ghostty config from the .dotfiles
mkdir -p "$HOME/Library/Application Support/com.mitchellh.ghostty"
ln -sfn "$HOME/.dotfiles/ghostty/config" "$HOME/Library/Application Support/com.mitchellh.ghostty/config"

# Symlink the global Claude Code instructions from the .dotfiles
mkdir -p "$HOME/.claude"
ln -sfn "$HOME/.dotfiles/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"

# Symlink the post-on-behalf gate hook and the pr-review subagent. The hook is
# registered as a PreToolUse Bash hook in ~/.claude/settings.json (not tracked).
mkdir -p "$HOME/.claude/hooks" "$HOME/.claude/agents"
ln -sfn "$HOME/.dotfiles/claude/hooks/gate-posts-on-behalf.sh" "$HOME/.claude/hooks/gate-posts-on-behalf.sh"
ln -sfn "$HOME/.dotfiles/claude/agents/pr-review-subagent.md" "$HOME/.claude/agents/pr-review-subagent.md"

mkdir -p "$HOME/.codex"
ln -sfn "$HOME/.dotfiles/codex/AGENTS.md" "$HOME/.codex/AGENTS.md"

# Route this repo's git hooks to the tracked git-hooks directory, so pulling new
# skills re-links them automatically (see git-hooks/post-merge)
git -C "$HOME/.dotfiles" config core.hooksPath "$HOME/.dotfiles/git-hooks"

# Make the 1Password SSH agent socket available to GUI apps like JetBrains Toolbox
mkdir -p "$HOME/Library/LaunchAgents"
ln -sfn "$HOME/.dotfiles/macos/launch-agents/com.maarten.ssh-auth-sock.plist" "$HOME/Library/LaunchAgents/com.maarten.ssh-auth-sock.plist"
launchctl bootout "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.maarten.ssh-auth-sock.plist" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.maarten.ssh-auth-sock.plist"
launchctl kickstart -k "gui/$(id -u)/com.maarten.ssh-auth-sock"

# Update Homebrew recipes
brew update

# Install all our dependencies with bundle (See Brewfile)
brew tap homebrew/bundle
brew bundle --file ./Brewfile

# The Agent Skills installer runs through npx. Bootstrap Node through the
# already-configured nvm installation only when this machine does not have it.
if ! command -v npx >/dev/null 2>&1; then
  export NVM_DIR="$HOME/.nvm"
  mkdir -p "$NVM_DIR"
  . "$(brew --prefix nvm)/nvm.sh"
  nvm install --lts
fi

# Install personal and declared external skills for the configured AI agents
"$dotfiles_dir/scripts/sync-agent-skills.sh"

# Claude Code gets the Exonet Development plugins as one bundle. Turn on
# auto-update once in /plugin → Marketplaces so plugins added later arrive too.
if command -v claude >/dev/null 2>&1; then
  claude plugin marketplace add exonet/exonet-agent-plugins
  claude plugin install dev-all@exonet-agent-plugins
fi

# Set macOS preferences - we will run this last because this will reload the shell
source ./.macos
