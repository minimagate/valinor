---
name: create-blocks
description: Add or improve blocks (definitions, theorems, ideas) in an existing Valinor concept. Use when the user wants more blocks in a course, wants a lecture or proof turned into blocks, or wants existing blocks rewritten or split.
---

# Create or improve Valinor blocks

A block is one self-contained mathematical statement or idea. The student reads it, asks the tutor about it and marks it as learned, so a block should be worth learning on its own.

Use the `valinor` command; never edit the database. If `valinor` is not on the PATH, use `bin/valinor` in the Valinor repository.

## Find the place

```bash
valinor course show SLUG        # concepts and blocks with ids
valinor block show BLK          # read neighbours before writing next to them
```

If the right concept does not exist, create it (`valinor concept create SLUG "Title"`) or use the `organize-course` skill.

## Write a good block

- **One idea.** A definition, or a theorem with its hypotheses and conclusion, or a key lemma. If a block needs "and also", split it.
- **Self-contained.** State every hypothesis. Name the objects (`Let \(G\) be a finite group and \(H\le G\) a subgroup. Then …`). Do not depend on "the previous theorem" without naming it.
- **Precise and short.** The statement first. Add a proof sketch, a motivating remark or an example only when it helps, below the statement. Do not pad.
- **Title** says what it is: "Lagrange's theorem", "Definition of a normal subgroup".
- **Math** as Markdown with LaTeX: `\( \)` or `$ $` inline, `\[ \]` or `$$ $$` for display. Escape backslashes properly when writing JSON; prefer `--file` with a Markdown file to avoid shell quoting.
- **Source** (`--source`) only when it is real: where in the user's material it comes from.
- **Language**: that of the user's material. Examples and invented names are English with international context.

## Commands

```bash
valinor block create CPT --title "Lagrange's theorem" --file statement.md [--source "Lecture 4"] [--position N]
valinor block update BLK [--title T] [--file F.md] [--source S]
valinor block move BLK [--concept CPT] --position N
```

Write statement files in a temporary directory outside the repository. Many blocks at once: export the course (`valinor course export SLUG --output FILE`), add the new blocks to that file in the right places (keep existing ids), run `valinor course import FILE --merge --validate`, then without `--validate`. `--merge` applies the file's ordering, so start from a full export rather than a file holding only the new blocks (see `docs/course-format.md`).

## Rules

- Updating a block's statement marks it "changed since learned" for a student who had learned it. That is intended, but say so when you edit a learned block (`valinor progress show SLUG`).
- Do not delete blocks unless asked; deleting keeps conversations but loses the link.
- Do not add exercises, scores or difficulty labels.
- Check the mathematics. If unsure whether a statement is true or the source is ambiguous, say so and ask instead of guessing.
