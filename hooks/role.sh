#!/bin/bash
# role.sh — a way of working's SessionStart hook: prints the role of a session
# whose worktree has one of this plugin's roles, which Claude Code adds to the
# session's context. The role is what Aizy says of the worktree (`role` in
# `aizy session show --json`, such as aizy-orchestra:orchestrator); its text is
# roles/<its short name>.md at the plugin's root. After it come the scope Aizy
# keeps for the worktree, for a role that takes one (`"scope": true` in the
# plugin's aizy.json), and the session this one reports to: the session that
# started it while that runs Claude, else the newest Claude session of the
# worktree whose session started this one's worktree.
#
# SessionStart fires on a new session, a resumed or restarted one, /clear and
# compaction, so the session has its role again after each. For a role of
# another plugin, a worktree with none, or when Aizy can't be asked, it prints
# nothing and succeeds: a hook that failed would only get in the way of a
# session starting. Aizy, not the environment, says which role the worktree
# has, so a role given while a session runs counts from its next start.
#
# Every way Aizy comes with has this same file (Tests/plugin/plugins-test.sh).

plugin="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

[ -n "${AIZY_SESSION_ID:-}" ] || exit 0
command -v aizy >/dev/null || exit 0
command -v jq >/dev/null || exit 0

# The plugin's name, which its roles' names begin with: the one its plugin.json gives, else its folder's.
way=$(jq -r '.name // empty' "$plugin/.claude-plugin/plugin.json" 2>/dev/null)
[ -n "$way" ] || way=$(basename "$plugin")

session=$(aizy session show "$AIZY_SESSION_ID" --json 2>/dev/null) || exit 0
role=$(jq -r '.role // empty' <<<"$session" 2>/dev/null) || exit 0
case "$role" in
"$way":*) ;;
*) exit 0 ;;
esac
short="${role#"$way:"}"
# Only a plain name: a role of "../x" names no file of this plugin's.
case "$short" in
"" | *[!a-z0-9-]*) exit 0 ;;
esac
[ -f "$plugin/roles/$short.md" ] || exit 0

cat "$plugin/roles/$short.md"

project=$(jq -r '.project // empty' <<<"$session")
worktree=$(jq -r '.worktree // empty' <<<"$session")

if jq -e --arg short "$short" --arg role "$role" \
    'any(.roles[]?; (.role == $short or .role == $role) and .scope == true)' \
    "$plugin/aizy.json" >/dev/null 2>&1; then
    echo
    echo "## The scope Aizy keeps for this worktree"
    echo
    scope="$(jq -r '.scope // ""' <<<"$session")"
    if [ -n "$scope" ]; then
        # Not echo, which would take a scope of "-n" or "-e" for an option and print nothing.
        printf '%s\n' "$scope"
    else
        echo "None yet. Ask the user what to work on, then record it."
    fi
fi

# The session that started this one, while it runs Claude: it is the one this session reports to,
# wherever it is (its own worktree, one it shares as a guest, or a folder of its own).
sessions=$(aizy session list --json 2>/dev/null) || sessions='[]'
started_by=$(jq -r '.startedBy // empty' <<<"$session")
if [ -n "$started_by" ]; then
    starter=$(jq -c --arg id "$started_by" \
        'first(.[]? | select(.id == $id and .running == true and .claude == true)) // empty' <<<"$sessions" 2>/dev/null)
    if [ -n "$starter" ]; then
        starter_role=$(jq -r '.role // empty' <<<"$starter")
        starter_worktree=$(jq -r '.worktree // empty' <<<"$starter")
        echo
        echo "## Who this session reports to"
        echo
        line="The session that started this one is $started_by"
        [ -n "$starter_role" ] && line="$line, with the role $starter_role"
        # With no worktree, a session with a role is in its role's folder, and one with none in the main checkout.
        if [ -n "$starter_worktree" ]; then
            line="$line, in the worktree $starter_worktree"
        elif [ -n "$starter_role" ]; then
            line="$line, in a folder of its own"
        else
            line="$line, in the main checkout"
        fi
        printf '%s.\n' "$line"
        printf 'Look its address up just before sending (`aizy session address %s`), as /aizy:message says.\n' "$started_by"
        exit 0
    fi
fi

# Else the worktree whose session started this one's worktree, and its newest session.
[ -n "$project" ] && [ -n "$worktree" ] || exit 0
worktrees=$(aizy worktree list "$project" --json 2>/dev/null) || exit 0
parent=$(jq -r --arg name "$worktree" 'first(.[]? | select(.name == $name) | .parent // empty) // empty' <<<"$worktrees" 2>/dev/null)
[ -n "$parent" ] || exit 0
parent_role=$(jq -r --arg name "$parent" 'first(.[]? | select(.name == $name) | .role // empty) // empty' <<<"$worktrees" 2>/dev/null)

echo
echo "## Who this session reports to"
echo
if [ -n "$parent_role" ]; then
    printf 'This worktree'"'"'s parent is %s, the worktree with the role %s, whose session started this one.\n' "$parent" "$parent_role"
else
    printf 'This worktree'"'"'s parent is %s, whose session started this one.\n' "$parent"
fi
# The newest Claude session running there, as `aizy session address` picks one.
parent_session=$(jq -r --arg project "$project" --arg name "$parent" '
    [.[]? | select(.project == $project and .worktree == $name and .running == true and .claude == true)]
    | sort_by(.createdAt) | last | .id // empty' <<<"$sessions" 2>/dev/null)
if [ -n "$parent_session" ]; then
    printf 'Its session is %s: look its address up just before sending (`aizy session address %s`), as /aizy:message says.\n' \
        "$parent_session" "$parent_session"
else
    echo "No session is running there now: when one is needed, \`aizy session list\` shows whether one has started since, and with none, tell the user instead."
fi
exit 0
