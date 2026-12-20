---
name: summary
description: "Use when the user asks what has happened, changed or been worked on in a Git repository recently, over the last N days (default 7) — e.g. \"what's been going on lately?\", \"catch me up on the last two weeks\", \"who's been active this month?\". Not for a single commit or diff, release notes for a specific version, a personal standup update, or summarizing files or code."
argument-hint: "[days]"
---

# Summary

The skill outputs a digest with a headline, highlights, people, releases and PRs.

## Collect

Run `scripts/collect.sh` with the number of days the user passed. If the user gave no number, run it without an argument: the script then covers the last 7 days. Say in the digest which window it covers.

- The path is relative to this skill's directory (the folder containing this SKILL.md), not to the current working directory.
- Run it from the root of the repository being summarised. Call the script by its full path; do not `cd` into the skill directory first, because the script reads git history from the current directory.

## Write the digest

Prepare the digest based on collect output:
- Headline: one-sentence summary of the whole window
- Highlights: taken from COMMITS
- People: taken from AUTHORS
- Releases: taken from TAGS
- PRs: taken from MERGED PRS

If a section's value is "none", leave that section out of the digest entirely. Do not mention it anywhere else either.
