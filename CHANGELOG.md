# Changelog

## 0.1.0

First release.

- Courses, concepts and blocks, written in Markdown with LaTeX and typeset with KaTeX.
- A streaming tutor for a whole course or a single block, with four tools: a
  SymPy-backed calculator and three read-only lookups into your course.
- Versioned learning memory you can read at `/memory` and edit from the CLI.
- The `valinor` command line for courses, concepts, blocks, progress, conversations
  and memory, with `--json` everywhere and a documented course import/export format.
- Four Claude Code skills for creating and organizing courses.
- MIT licensed.
- Everything local: one SQLite database, server bound to `127.0.0.1`, no accounts.
