---
name: recent
description: Show what the last session finished and what to do next, from project-management/recents.md. Use when the owner types /recent or asks "what was I doing / what's next / where did we stop".
---

# Recent

1. Run `git pull` first (the owner works on two PCs). If it fails, say so and read the local copy.
2. Read `project-management/recents.md`.
3. Tell the owner, in plain short steps:
   - when the last session was, and on which PC
   - what got done (one line)
   - the **next things to do**, numbered
4. Ask which next step to start. Do not start work until the owner picks one.

## Keeping the file up to date

- At the end of every session (and before the last commit/push), add a new entry **at the top** of
  `project-management/recents.md`. Use the same format: date, PC, Done, Next, Notes.
- Write "next" steps that a fresh session can follow without any other context (file paths, decision ids).
- Keep about the last 10 entries and delete older ones.
- Commit the file with the session's work so the other PC gets it.
