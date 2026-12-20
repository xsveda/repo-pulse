# repo-pulse — design

Date: 2026-12-20 · Status: approved by learner 2026-12-20

## Intent

A deliberately tiny demo project for learning how to build Claude Code extensions and agents:

- a **skill**
- a **Markdown subagent**
- a **plugin** that packages them, distributed through a **marketplace**
- a **Python agent** (Claude Agent SDK) that drives the plugin from code

It runs locally and in the cloud, both on a timer and when something happens in the repo.

The learner writes every file. The demo stays small so the effort goes into Claude Code and agents, not into domain logic.

## What it does

`/repo-pulse:summary [days]` → a short, readable digest of what happened in the current git repo over the last N days (default 7):

- **Headline**: one sentence ("Quiet week: 4 commits, 1 release").
- **Highlights**: the 3–5 most meaningful changes, grouped by theme.
- **People**: who contributed and roughly what.
- **Releases**: tags created in the window.
- **Merged PRs**: found from merge commits and squash-merge subjects.

`python pulse_agent.py --days 7` → the same digest, produced by a Python agent that loads the plugin, and posted as a GitHub issue through the agent's own custom tool.

## Goals

1. Practise each extension type once, with a clear reason for it to exist:

   | Piece | Job |
   |---|---|
   | Skill | Entry point plus data collection |
   | Markdown subagent `pulse-writer` | Writes the digest in its own context |
   | Plugin | Packaging |
   | Marketplace | Distribution |
   | Python agent `pulse_agent.py` | Runs the pipeline from code and acts on the result through a custom tool |
   | Hook (in the plugin) | `SessionStart`: prints one line ("repo-pulse: 5 commits in the last 24h") using `collect.sh` |
   | MCP server (in the plugin, Python stdio) | `pulse-history`: `save_digest` / `last_digest` tools, storing digests in `.pulse/`. `pulse-writer` uses them to add a "vs last time" line |

   The hooks and MCP pieces were added by the learner after approval (2026-12-20).

2. Run the same plugin in six ways:
   1. from its folder (`--plugin-dir`)
   2. installed from the local marketplace
   3. headless (`claude -p`)
   4. in GitHub Actions via `claude-code-action` (schedule, manual dispatch, release)
   5. from the Python agent, locally and as a GitHub Actions job
   6. a repo-local copy of the skill in a cloud scheduled task (`/schedule`)
3. The repo's own history is the demo data. Building the plugin produces the commits, tags and merged PRs it summarizes.
4. Contrast Markdown subagents with code-defined agents: who runs the loop, where tools come from, and how each is triggered.

## Non-goals

- Using the GitHub API or `gh` inside the skill: data comes from plain `git` only, so no tokens are needed for the skill locally.
- Third-party MCP servers (only the plugin's own `pulse-history` server is in scope), multiple skills, polished prompts, tests for the digest wording.
- A Python agent that rebuilds the plugin's logic. It loads and reuses the plugin.
- Cloud scheduled tasks as the main cloud path. They are the final phase.

## Anti-goals (failure even if it works)

- Claude writes the learner's files. This is a guided course.
- Clever data logic (scoring, PR API parsing) crowds out the Claude Code concepts.
- The plain skill can't run locally without secrets, network or a GitHub login. Only the Python agent's issue-posting tool needs a GitHub token.

## Constraints

- **Repo:** a personal, **public** GitHub repo with the Claude GitHub App installed.
- **Plugin layout** (official docs):
  - `plugin.json` sits in `.claude-plugin/`; only `name` is required.
  - Components (`skills/`, `agents/`) sit at the plugin root.
  - Plugin skills are namespaced `/<plugin>:<skill>`.
- **claude-code-action** installs plugins via the `plugin_marketplaces` (git URL) and `plugins` (`name@marketplace`) inputs.
- **GitHub schedules** run only from the default branch.
- **CI auth for claude-code-action:** one repo secret, either `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN`.
- **Agent SDK auth:** expected to need `ANTHROPIC_API_KEY`. Verify whether a subscription login is accepted.

## Approaches considered

### Cloud path

| Approach | Trade-off | Decision |
|---|---|---|
| **GitHub Actions + claude-code-action** | Needs one secret and a YAML workflow. It is the only route that installs the plugin *from the marketplace*. | **Main path** (learner) |
| Cloud scheduled task (`/schedule`) | No YAML and no secrets. But it is a research preview and doesn't load user-enabled plugins, so it runs a repo-local `.claude/` skill copy. | Final phase (learner) |

### Splitting Markdown and Python agents

| Approach | Trade-off | Decision |
|---|---|---|
| **A: Markdown writes, Python orchestrates and acts** | Each agent has a distinct job, and teaches plugin loading from the SDK plus custom tools. About two extra sessions. | **Chosen** (learner) |
| B: two writers (digest + release notes) | Simpler, but both agents do the same kind of work, so the contrast teaches little. | Rejected |

## Shape

```
repo-pulse/                               ← public GitHub repo = marketplace
  .claude-plugin/marketplace.json         ← lists plugins/repo-pulse
  plugins/repo-pulse/
    .claude-plugin/plugin.json            ← name, description, version
    skills/summary/
      SKILL.md                            ← entry point, argument = days
      scripts/collect.sh                  ← plain git: commits, authors, tags, PRs
    agents/pulse-writer.md                ← Markdown subagent: raw data → digest
    hooks/hooks.json                      ← SessionStart one-line pulse
    .mcp.json                             ← registers the pulse-history server
    mcp/pulse_history.py                  ← Python stdio MCP server (official `mcp` SDK)
  agent/
    pulse_agent.py                        ← Python agent (Claude Agent SDK)
    requirements.txt
  .claude/skills/summary/                 ← repo-local copy for the /schedule phase
  .github/workflows/
    pulse.yml                             ← claude-code-action job
    pulse-agent.yml                       ← Python agent job (or a second job in pulse.yml)
  docs/design.md                          ← this file
```

### Flow: plugin

1. The user (or CI) runs `/repo-pulse:summary 7`.
2. The skill runs its bundled `collect.sh` with the day count. It outputs raw, structured text and does no interpretation.
3. The skill delegates to the `pulse-writer` subagent, passing the raw data.
4. The subagent returns the digest in Markdown.
5. Output:
   - Locally, the digest is printed.
   - If asked ("write it to `pulse.md`"), the skill writes it to that file.

### Flow: Python agent (`pulse_agent.py`)

1. It takes the `--days` argument (default 7) and a `--post` flag.
2. It starts an Agent SDK session that loads the plugin from `plugins/repo-pulse` as a local plugin, with the repo as the working directory.
3. It sends the prompt `/repo-pulse:summary <days>`. The plugin's skill and the `pulse-writer` subagent do the work.
4. It defines **one custom tool in Python**, `post_issue(title, body)`. The tool calls the GitHub REST API with `GITHUB_TOKEN` and `GITHUB_REPOSITORY`.
5. With `--post`, the agent is told to post the digest using that tool. It is allowed only that tool plus what the skill needs.
6. Without `--post`, it prints the digest. That's the default locally, so no GitHub token is needed.
7. It prints a cost/turn summary from the final result message, to show what the SDK exposes.

### Cloud

**`pulse.yml` (claude-code-action):**
1. **Triggers:**
   - `schedule` (weekly)
   - `workflow_dispatch` (with a `days` input)
   - `release: published` (summarizes since the previous release, or 7 days if that's simpler)
2. The checkout uses `fetch-depth: 0`, so the full history and tags are available.
3. **claude-code-action step:**
   - It installs `repo-pulse@<marketplace>` from this repo's git URL.
   - Its prompt runs the skill and writes the digest to `pulse.md`.
4. **A separate, deterministic step** posts `pulse.md` as an issue using `gh` and the workflow's `GITHUB_TOKEN` (`issues: write`). Claude gets no permission to post.

**Python agent job:**
- Triggered by `workflow_dispatch` only, so the two paths don't double-post.
- It sets up Python, installs `agent/requirements.txt` and runs `python agent/pulse_agent.py --post`.
- It needs `ANTHROPIC_API_KEY`, `GITHUB_TOKEN` and `issues: write`.
- The contrast with `pulse.yml`: in this job the agent posts via its own tool, not a separate shell step.

**`/schedule` phase:**
- The skill and subagent are copied into the repo's `.claude/` folder.
- A cloud scheduled task runs `/summary` weekly. An HTTP (API) trigger is optional.
- The output stays in the session. Posting is not required.

## Decided by the learner

- Topic: recent repo activity (changed from "health check").
- Personal, public GitHub repo.
- GitHub Actions as the main cloud path.
- `/schedule` final phase is in scope.
- Two agents: the Markdown subagent writes, and the Python Agent SDK agent orchestrates and posts via a custom tool (Option A).
- Guided teaching style: the learner writes everything.

## How the learner is taught

Guided style:
- Claude describes what each file must do and links to the exact official docs page.
- Claude reviews what the learner wrote.
- Claude does not show code snippets, skeletons or YAML to copy.

So the build plan is a list of lessons. Each lesson has a spec, a docs link and a review checkpoint.

## My calls (correctable)

- **Data:** collection uses `git` only. Merged PRs are counted from both merge commits (`Merge pull request #N`) and squash subjects (`… (#N)`). Releases are taken from tags.
- **Tags:** `collect.sh` runs `git fetch --tags` quietly when a remote exists, so releases created on GitHub are visible locally. In CI the checkout uses `fetch-depth: 0`.
- **Splits:** the skill collects and the subagent writes. The bundled script teaches skill-relative files.
- **Posting:** the claude-code-action path posts the issue in a separate workflow step.
- **Python agent:**
  - It posts only with `--post`, so local runs are read-only.
  - Its CI job is `workflow_dispatch` only, to avoid duplicate issues.
  - It talks to GitHub with plain `urllib`/`requests` instead of extra libraries.
- **Defaults:** a window of 7 days, and Python 3.11+.

## Left to the builder (verify against docs during the build)

- **Delegating to the subagent.** Does the skill delegate by instruction ("use the `repo-pulse:pulse-writer` agent") or through `context: fork` + `agent:` frontmatter? Try instruction first.
- **Referencing the marketplace in CI.** Can `plugin_marketplaces` point at the same repo by URL, or does it accept a local path after checkout?
- **Script path.** Reference `collect.sh` via `${CLAUDE_PLUGIN_ROOT}` or a skill-relative path, whichever the docs specify.
- **CI tool permissions** for claude-code-action: at least `Bash` for the script and `Write` for `pulse.md`.
- **Agent SDK specifics.** Check against the Agent SDK docs:
  - the package name
  - how to load a local plugin
  - how custom tools are declared (in-process tool server)
  - how allowed tools are configured
  - whether skills and slash commands from a plugin are invocable from an SDK prompt
  - which auth methods are accepted
- **Release-triggered window.** "Since previous tag" or a fixed 7 days.
