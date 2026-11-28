---
name: organize-course
description: Reorganize an existing Valinor course: reorder or rename concepts and blocks, move blocks between concepts, split or merge concepts, fix titles and slugs. Use when the user says a course is badly structured, out of order, or needs tidying.
---

# Organize a Valinor course

Reorganizing changes structure, not content. Statements are not rewritten here (use `create-blocks` for that).

Use the `valinor` command; never edit the database. If it is not on the PATH, use `bin/valinor` in the Valinor repository.

## Steps

1. **Look first**: `valinor course show SLUG` (ids, order, learned marks).
2. **Back it up**: `valinor course export SLUG --include-progress --output "$TMPDIR/SLUG-backup.json"`. Keep it outside the repository.
3. **Propose the new structure** in a few lines: what moves where, what is renamed, and why (dependency order, one topic per concept, 3–12 concepts). Wait for the user's go-ahead when more than a handful of items change or anything is deleted.
4. **Apply** with the smallest commands that do it:

```bash
valinor course update SLUG [--title T] [--description T] [--slug S]
valinor concept create SLUG "Title" [--position N]
valinor concept update CPT --title "New title"
valinor concept move CPT --position N
valinor block move BLK [--concept CPT] --position N
valinor concept delete CPT [--with-blocks] --yes        # only once it is empty, or when asked
```

5. **Verify**: `valinor course show SLUG`, and compare block counts and learned marks with the first listing. `valinor progress show SLUG` should report the same learned blocks as before.

## Rules

- Block ids, conversations, learned marks and memory references survive moves. Prefer `block move` over delete-and-recreate, which loses them.
- Never delete a concept that still has blocks without `--with-blocks` and the user's explicit approval. Never delete a course.
- Changing a slug changes the course's address in the app; mention it.
- Do not reorder just to reorder. If the structure is already good, say so.
