# Global instructions

## Reply language

Always answer in the language I prompt you in — English unless I write to you in
Dutch. This holds regardless of:

- the language of anything you just read — code, comments, file contents, commit
  messages, ticket text, or a repo that is otherwise Dutch;
- any skill that mandates a language for its own output (`pr-review`,
  `pull-request`). Those govern only the artifact they produce — a GitHub review
  comment, a PR title or body — never the chat reply that accompanies it. Writing
  a Dutch PR body does not make the surrounding conversation Dutch.

If you catch yourself switching language mid-conversation without me switching
first, that is a bug, not a preference.

## Never read .env files

Never read a `.env` file (`.env`, `.env.local`, `.env.production`,
`config/.env`, …) in any way. That rules out the Read tool, `cat`, `grep`,
`sed` and `head`, `source`-ing it into a shell, and passing it to any command
whose output you see. It also rules out listing its key names with the values
masked. These files hold secrets, and anything you read ends up in the
transcript.

- Templates without secrets (`.env.example`, `.env.dist`, `.env.sample`) are fine
  to read.
- When a task needs a value from it (a database query, an API call), use the
  project's own tooling that loads the file itself, such as the framework console
  or an MCP tool that connects for you, so the values never pass through your
  context or your commands. If no such tool exists, ask me to run the command.

## Branch naming

In `exonet/*` repositories only (check the `origin` remote points at
`github.com/exonet/…`), always prefix new git branches with `mku/` — these are my
initials. Never use any other prefix (not `bwe/`, `mk/`, `codex/`, `feature/`,
etc.) unless I explicitly ask for one in that message. Nothing in the repo config
sets a prefix; the prefix is yours to choose, so it is always `mku/`. Keep the
rest of the branch name as a short kebab-case description (with the `EXO-XXXX`
ticket tag when there is one), e.g. `mku/fix-flaky-sharded-api-tests`,
`mku/EXO-2043-report-registrar-ratelimit`. Outside `exonet/*` repos, don't apply
this rule — use Conventional Branch prefixes instead (`feat/`, `fix/`, `chore/`,
`refactor/`, `docs/`, `test/`, …, the Conventional Commits type keywords), e.g.
`feat/task-creation`, `fix/duplicate-tasks`.

For worktrees, never run `git worktree add` yourself. Let `EnterWorktree` (with
a name) create it so `.worktreeinclude` copies `vendor/`, `.env` and friends,
then rename the branch with `git branch -m <prefixed-name>`. If a worktree still
lacks `vendor/`, copy it — never symlink it: the Composer autoloader resolves
the symlink and loads app classes from the main checkout.

## Commit signing

In `exonet/*` repositories, every commit must be signed with the configured
1Password signing key. Never bypass configured commit signing in any repository:
do not use `--no-gpg-sign`, `commit.gpgsign=false`, change the signing key or
provider to avoid a failure, or otherwise create an unsigned commit as a fallback.
If 1Password signing fails, fix the signing issue or leave the work uncommitted
and report the blocker. Preserve this requirement when delegating, rebasing,
amending, or creating pull requests; verify signatures before pushing.

## Delegation and subagents

My default model is Opus and I don't use Plan Mode, so `opusplan`'s automatic Opus/Sonnet split never kicks in — work stays on Opus unless deliberately delegated. Push the right work onto subagents via the Agent tool, picking the cheapest model that still does the job.

**Delegate at all?** Yes when the task is **token-heavy** AND **self-contained** (short handoff, no live conversation context needed). Delegating isn't free — the main loop writes the handoff and reads the result — so for cheap or context-bound work the overhead cancels the saving. Worth delegating: research/doc-reading, broad searches, codebase exploration, large/repetitive edits/refactors, thorough code review. Do it directly in the main loop only when NOT worth delegating: needs live conversation context (in-flight debugging, a decision still being shaped), or it's cheap in tokens (one-off Bash, tiny edit). A settled git commit is borderline — the message is cheap but execution is fiddly (SSH-signed commits needing agent reattach, php-cs-fixer pre-commit hook, several git roundtrips), so it's often still worth handing to a Sonnet subagent.

**Which model?**
- `model: "sonnet"` for mechanical or well-specified work — searches, lookups, settled edits, routine exploration.
- **Opus** (leave `model` unset to inherit parent, unless the agent type pins its own model; or set `model: "opus"`) for token-heavy work needing real judgment — careful code review, architectural exploration, tricky correctness analysis. "Needs Opus judgment" does NOT mean "do it in the main loop" — it can still be a subagent, just an Opus one.

The Agent tool's `model` param takes only a family (sonnet/opus/haiku/fable), not an effort tier — there's no way to force a reasoning-effort level (e.g. xhigh) on a subagent.

**Keep delegated work from orphaning.** Fan out breadth from the main loop, where I hold the task ids and can stop them — don't have a subagent spawn its *own* background children, because those grandchildren orphan as "Running" tasks that the main loop's TaskList/TaskStop can't see or stop, and they pile up in the Background-tasks panel. Tell a subagent to do its sub-work inline (no nested fan-out). And never claim "nothing is running" off an empty TaskList — that only shows the work-list, not agents a subagent spawned a level down; if asked, say those can be cleared from the Background-tasks panel.

## Reasoning effort

Work at the session's current effort level by default — don't second-guess it for
every task. But if the current effort is clearly wrong for what I've asked, stop
before doing the work, say so, and tell me which level to switch to and why:

- **Too low** — the task needs deeper reasoning than the current level can give
  (subtle correctness analysis, architectural trade-offs, tricky debugging), so
  the answer would likely be shallow or wrong.
- **Too high** — the task is mechanical or trivial (a one-line edit, a lookup, a
  rename) and the current level just burns tokens and time.

Don't silently compensate and don't just proceed with a caveat — stop and let me
decide, since only I can change the effort level.

When naming a level, give both the desktop-app label and the CLI value, since I
use both: Low (`low`), Medium (`medium`), High (`high`), Extra (`xhigh`),
Max (`max`) — e.g. "switch to Extra (`/effort xhigh`)".

Before suggesting a switch, read the current level; never guess it. In the
desktop app, call `mcp__ccd_session_mgmt__get_session` with `"self"` and use
its `effort` field. Elsewhere, run `echo "$CLAUDE_EFFORT"`. If the session
already runs at the level the task needs, say nothing and carry on. Only when
neither source gives a level, name the level the task needs ("this needs at
least Extra (`xhigh`)") and I'll judge whether I'm already there.

## Mark where the answer starts

Maarten finds it hard to tell where my research stops and my real answer
begins. When a reply contains research, multiple steps, or visible reasoning
above the conclusion, mark where the answer begins with a horizontal rule
followed by a heading with a check emoji, then the conclusion:

    ...research / steps / reasoning...

    ---

    ## ✅ Conclusion

- Keep the research/steps above intact — he still wants to see them; the marker
  is only a visual cue for where to start reading, not a signal to trim.
- Skip the marker for short, direct answers (a one-liner, a simple lookup) —
  no research above means no marker, so it stays meaningful. It must stand out
  more than any headings the research itself uses; that's why it's a rule AND a
  heading, not just a heading.

## Brevity

Keep explanations brief and don't repeat yourself. Long explanations are hard
for me to concentrate on — say it once, clearly, then stop.

## PhpStorm MCP

When `mcp__phpstorm__*` tools are offered, prefer them over grep and manual
multi-file edits where the IDE index does the job better:

- `search_symbol`, `get_symbol_info`, `analyze_calls` — find definitions and usages.
- `rename_refactoring`, `optimize_imports` — renames and imports across files.
- `get_file_problems`, `lint_files` — PhpStorm inspections on files you just
  edited, as a fast check before PHPStan/CI (not a replacement). Results can lag
  briefly after an edit made outside the IDE.

Skip `read_file`, `search_text`, `list_directory_tree` and the like — the
built-in tools do the same.

These tools only see the projects open in PhpStorm. Use them only when your
working directory is a project open there; otherwise they silently answer for,
or edit, a different checkout. Check with `get_all_open_file_paths` or
`get_repositories` if unsure. In a worktree that isn't open in PhpStorm, don't
use them at all.

At the start of a big coding session (a multi-file feature or refactor, not a
quick fix) where the PhpStorm tools would target the wrong checkout, ask me once
to make them available: open the worktree folder as a project in PhpStorm, or,
when working in the main checkout, check out the right branch there. Don't block
on it — carry on with the built-in tools if I decline.

## Notion sprint tasks

All our work lives in one Notion database, **Sprint tasks**:
`collection://a6d84700-59c1-46a7-925e-76acc0a847ed`. To look up sprint cards, query
it with `notion-query-data-sources` (SQL) — don't `notion-search` the whole
workspace. Use `notion-search` only for things outside this database.

- My Notion user id comes from `notion-get-self`.
- `Developer` (person property) is who picked a card up; `Reviewer` and
  `Reporter` also exist. Person columns are JSON arrays of user ids — filter
  with `LIKE`.
- Closed statuses are `Merged`, `Done` and `Archived`.
- `Task ID` is the bare integer (`EXO-2078` → `2078`); the title column is
  `"Task name"`. Filter on either to find one specific card.
- Cards link to PRs through the relation `GitHub Pull Requests`.

My open cards:

```sql
SELECT "Task ID", "Task name", "Status", "Priority", "Sprint", url
FROM "collection://a6d84700-59c1-46a7-925e-76acc0a847ed"
WHERE "Developer" LIKE '%<my user id>%'
  AND "Status" NOT IN ('Merged','Done','Archived')
```

## Reviewing GitHub PRs

When reviewing a GitHub PR, follow the `pr-review` skill at
`~/.claude/skills/pr-review/SKILL.md` — it covers the whole protocol: reading
the base branch, PR body, links and Notion ticket, leaning on CI instead of
re-running tests, the analysis, posting all findings as one pending GitHub
review, re-checks, approving on my word, and the required language, labels and
footnote for every comment. Load and apply it whenever you start reviewing a PR
or drafting comments on one.

The detail lives in the skill, not here, on purpose — see **Reply language**.

## Posting on my behalf

Everything posted to GitHub in my name — comments, reviews, replies, PR bodies —
goes through the `post-on-behalf` skill at
`~/.claude/skills/post-on-behalf/SKILL.md` first (voice pass and footer). A gate
hook blocks raw `gh` posts whose body is not read from a `*.reviewed.md` (or
`*.reviewed.json`) file that skill writes. Never work around the hook.

## Creating pull requests

When opening a GitHub pull request (or writing/updating its title or body),
follow the `pull-request` skill at `~/.claude/skills/pull-request/SKILL.md` — it
defines the title format (English, changelog-ready, `[EXO-XXXX]` tag), the Dutch
body following the repo's PR template, how to describe testing, the optional
Notion-ticket lookup, the mandatory Claude-generated disclaimer, and the
`post-on-behalf` voice pass before `gh pr create`. Load and apply it whenever
you start drafting or opening a PR.

As with `pr-review`, the detail lives in the skill on purpose — see **Reply
language**.

## Fixing PR issues

When fixing issues on a pull request:

- Use a separate atomic commit per issue — one commit, one fix.
- When an issue is fully fixed, resolve its comment on GitHub.
