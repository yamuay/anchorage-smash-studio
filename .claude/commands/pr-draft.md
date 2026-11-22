---
description: Prepare PR text, commit message and a Codex review request for the human to submit. Does not commit, push or open the PR.
argument-hint: <feature-id>
---

Prepare the hand-off package for feature ID **$ARGUMENTS**. The human performs `git commit`, `push` and PR creation (HANDOFF.md table D); you only write text. Do not run any git write or `gh pr create`.

1. **Facts** (read-only): current branch, `git diff main...HEAD --stat` and the diff, `git status --short` (flag any file that is not part of this ID), `feature_list.json` entry, `progress.md` entry for this ID.
2. **Pre-checks**: if `review_feedback/latest.json` is not for this ID and the current diff, say so and recommend running the `precheck-reviewer` pre-check first (it is not an independent review; Codex does that). Re-run `rojo build` if the diff changed since the last recorded result.
3. **Output 1 - commit message suggestion** (Japanese or English following recent `git log` style), including the feature ID. End it with the attribution line from the session's system reminder if one is present.
4. **Output 2 - PR body** using the "PR template" in `docs/AI_TEAM_WORKFLOW.md`, filled from real evidence only: market research / approved concept (or `N/A - routine fix`), feature ID, frozen spec checked, change summary, build command + result, MCP playtests (from `/playtest-evidence`, else NOT RUN), Local Server 2-4 players `NOT RUN`, physical phone `NOT RUN`, Codex review link `PENDING`, Grok `not performed`, human acceptance `PENDING`. Never write PASS for anything that was not run. End the body with the attribution line from the session's system reminder if one is present.
5. **Output 3 - paste-ready Codex review request**: PR link placeholder, feature ID, and the review checklist from `docs/AI_TEAM_WORKFLOW.md` ("Practical review checklist for Codex"), asking it to cite file and line, rate severity, avoid editing implementation files, and say what it could not verify. Note that Codex starts only when the human starts it.
6. **Output 4 - the human's command list**, as text only: create-or-confirm branch, `git add` of the exact files, `git commit`, `git push`, open PR. Do not run any of them.
