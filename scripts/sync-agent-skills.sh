#!/bin/sh

set -eu

usage()
{
    printf 'Usage: %s [--local|--offline]\n' "$(basename -- "$0")" >&2
}

[ "$#" -le 1 ] || {
    usage
    exit 2
}

case ${1-} in
    '')
        include_external=true
        offline=false
        ;;
    --local)
        include_external=false
        offline=false
        ;;
    --offline)
        include_external=false
        offline=true
        ;;
    -h|--help)
        usage
        exit 0
        ;;
    *)
        usage
        exit 2
        ;;
esac

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
agents=${AGENT_SKILLS_AGENTS:-'claude-code codex'}
sources_file=${AGENT_SKILLS_SOURCES_FILE:-"$repo_dir/agent-skills.sources"}
agent_skills_home=${AGENT_SKILLS_HOME:-"$HOME"}
manifest_file=${AGENT_SKILLS_MANIFEST_FILE:-"$agent_skills_home/.agents/.dotfiles-skills"}

command -v npx >/dev/null 2>&1 || {
    printf 'npx is required to install agent skills.\n' >&2
    exit 1
}

for agent in $agents; do
    case $agent in
        ''|-*|*[!abcdefghijklmnopqrstuvwxyz0123456789-]*)
            printf 'Invalid agent name: %s\n' "$agent" >&2
            exit 1
            ;;
    esac
done

install_source()
{
    source=$1
    unattended=$2
    source_agents=$3

    case $source in
        ''|-*|*[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._~:/@+-]*)
            printf 'Invalid agent skill source: %s\n' "$source" >&2
            exit 1
            ;;
    esac

    if [ "$offline" = true ]; then
        set -- npx --offline --yes skills@1.5.26 add "$source" \
            --global --skill '*'
    else
        set -- npx --yes skills@1.5.26 add "$source" --global --skill '*'
    fi

    if [ "$unattended" = true ]; then
        set -- "$@" --yes
    fi

    for agent in $source_agents; do
        set -- "$@" --agent "$agent"
    done

    "$@"
}

# Agent names after a source in the sources file limit it to those agents. Only
# configured agents are kept, so a source can drop an agent but never add one.
narrow_agents()
{
    [ -n "$2" ] || {
        printf '%s' "$agents"
        return 0
    }

    case $2 in
        *[!abcdefghijklmnopqrstuvwxyz0123456789' '-]*)
            printf 'Invalid agent list for %s: %s\n' "$1" "$2" >&2
            return 1
            ;;
    esac

    for agent in $2; do
        case " $agents " in
            *" $agent "*) printf '%s ' "$agent" ;;
        esac
    done
}

personal_skills()
{
    for skill_file in "$repo_dir"/skills/*/SKILL.md; do
        [ -f "$skill_file" ] || continue

        basename -- "$(dirname -- "$skill_file")"
    done
}

# Removes one skill this repo installed earlier but no longer ships. Names come
# from the manifest we wrote ourselves, never from a directory listing, so an
# external pack's skill can never be pruned by accident.
remove_installed_skill()
{
    name=$1

    case $name in
        ''|.|..|*/*|*[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-]*)
            printf 'Refusing to prune invalid skill name: %s\n' "$name" >&2
            return 0
            ;;
    esac

    removed=false
    universal_dir="$agent_skills_home/.agents/skills/$name"

    if [ -d "$universal_dir" ]; then
        rm -rf "$universal_dir"
        removed=true
    fi

    claude_link="$agent_skills_home/.claude/skills/$name"

    if [ -L "$claude_link" ]; then
        case $(readlink "$claude_link") in
            */.agents/skills/"$name")
                rm -- "$claude_link"
                removed=true
                ;;
        esac
    elif [ -e "$claude_link" ]; then
        printf 'Left %s in place: not a link into the shared skills directory.\n' \
            "$claude_link" >&2
    fi

    [ "$removed" = false ] ||
        printf 'Pruned removed personal skill: %s\n' "$name"
}

# Names this repo shipped at some point but no longer does. Git history is the
# primary source, so a machine that last synced before the manifest existed
# still gets cleaned up; the manifest covers checkouts without usable history.
stale_skill_names()
{
    [ ! -f "$manifest_file" ] || cat -- "$manifest_file"

    git -C "$repo_dir" log --diff-filter=D --name-only --format= \
        -- 'skills/*/SKILL.md' 2>/dev/null |
        sed -n 's|^skills/\([^/]*\)/SKILL.md$|\1|p'
}

# Anything the repo used to ship but no longer does is uninstalled, so deleting
# a personal skill propagates to every machine that pulls.
prune_removed_skills()
{
    current=$(personal_skills)

    stale_skill_names | sort -u | while IFS= read -r name; do
        [ -n "$name" ] || continue

        if printf '%s\n' "$current" | grep -Fxq -- "$name"; then
            continue
        fi

        remove_installed_skill "$name"
    done
}

install_source "$repo_dir" true "$agents"
prune_removed_skills

mkdir -p "$(dirname -- "$manifest_file")"
personal_skills > "$manifest_file"

if [ "$include_external" = true ]; then
    [ -f "$sources_file" ] || {
        printf 'Agent skill sources file not found: %s\n' "$sources_file" >&2
        exit 1
    }

    while read -r source only_agents || [ -n "$source" ]; do
        case $source in
            ''|'#'*) continue ;;
        esac

        source_agents=$(narrow_agents "$source" "$only_agents") || exit 1

        if [ -z "$source_agents" ]; then
            printf 'Skipped %s: none of its agents (%s) are configured.\n' \
                "$source" "$only_agents" >&2
            continue
        fi

        install_source "$source" false "$source_agents"
    done < "$sources_file"
fi
