---
name: review-progress
description: Review a student's progress in a Valinor course and suggest what to study next. Use when the user asks how they are doing, what to review, what to do next, or wants a study plan from their learned blocks, conversations and learning memory.
---

# Review progress in a Valinor course

Progress in Valinor is explicit: a block is learned only when the student marked it. There are no scores, percentages-as-grades or streaks, and you must not invent any. Learning memory is a separate, evidence-based record.

Use the `valinor` command (or `bin/valinor` in the Valinor repository). Everything here is read-only unless the user asks otherwise.

## Gather

```bash
valinor progress show SLUG --json        # learned, and learned-but-changed blocks per concept
valinor memory show SLUG                 # what the tutor has learned about this student
valinor memory global                    # how the student learns in general
valinor conversation list SLUG           # recent conversations
valinor conversation show CNV            # only the few that matter
```

Read recent conversations before concluding anything: repeated questions, a block the student keeps returning to, or a misconception stated in their own words are the evidence.

## Report

Keep it short and concrete:

1. **Where they are**: the concepts they have worked through, in words ("subgroups and cosets are marked learned; normal subgroups are untouched"), with counts only as plain facts.
2. **Needs another look**: blocks marked learned whose statement changed since, and difficulties that conversations or memory show, each with the block or conversation id as evidence.
3. **Next**: one to three specific blocks or concepts to study next, and why, in dependency order.

## Rules

- Distinguish what the student **did** (marked learned, asked about) from what you infer. Do not flatter, and do not call something understood because it is marked learned.
- Do not edit memory, mark blocks learned or unlearned, or change any course unless the user asks. If they ask to correct the memory, use `valinor memory update SLUG --file FILE`, never a direct database write. Start from `valinor memory export SLUG --output FILE`, edit that file, and keep its shape: text sections (`general_state`, `current_frontier`, `suggested_continuation`), evidence lists (`established_understanding`, `developing_understanding`, `recurring_difficulties`, `open_questions`, each item `{"text", "evidence": ["blk_…", "cnv_…"]}`), `recent_sessions` and `effective_teaching_approaches`. The command validates it and appends a new version; it fails with exit code 4 and a path-addressed message otherwise.
- If the memory is empty, say so; it is filled from conversations a few minutes after they end (`valinor memory consolidate SLUG` forces it and needs `OPENROUTER_API_KEY`).
- Keep the student's conversations and memory private: do not paste them into files that leave the machine.
