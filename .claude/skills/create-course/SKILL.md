---
name: create-course
description: Create a new Valinor mathematics course from source material (lecture notes, a textbook chapter, a syllabus, a topic list). Use when the user wants a new course in Valinor, or to turn notes or a PDF into a structured course of concepts and blocks.
---

# Create a Valinor course

A course is `Course → Concept → Block`. A **concept** is a topic (for example "Group theory"). A **block** is one self-contained mathematical statement or idea the student can read, question and mark as learned: a definition, a theorem with its statement, a worked idea. There is no block type; the title and content say what it is.

Use the `valinor` command. Never touch the database or Rails directly. If `valinor` is not on the PATH, run `bin/valinor` from the Valinor repository.

## Steps

1. **Read the source.** If the user gave files, read them. If they gave only a topic, ask at most one question (level and scope), then proceed with a reasonable scope.
2. **Plan the outline** before writing any content: 3–12 concepts, ordered so that each depends only on earlier ones, with block titles under each. Show the outline in a few lines and continue unless the user objects. Ask first when the course would be large (more than about 60 blocks).
3. **Write the course file** to a temporary location outside the repository (for example `$TMPDIR/course.json`):
   - Omit every `id` (`crs_`, `cpt_`, `blk_`); Valinor assigns them. Omit `learned`. Order is array order.
   - `slug` is optional (derived from the title); `description` and `source` are optional.
   - `content` is Markdown with LaTeX; remember to escape backslashes in JSON (`\\(` in the file is `\(` in the block).

```json
{
  "format": "valinor.course",
  "version": 1,
  "course": {
    "title": "Group theory",
    "description": "First course.",
    "concepts": [
      {
        "title": "Subgroups",
        "blocks": [
          {
            "title": "Lagrange's theorem",
            "content": "Let \\(G\\) be a finite group and \\(H \\le G\\). Then\n\n$$\n|G| = [G:H]\\,|H|.\n$$",
            "source": "Lecture 4, p. 12"
          }
        ]
      }
    ]
  }
}
```
4. **Validate**: `valinor course import FILE --validate`. Fix every reported path and message, then validate again.
5. **Import**: `valinor course import FILE`. If the slug already exists, stop and ask: either pick another title or use `--merge` deliberately.
6. **Confirm**: `valinor course show SLUG`, and tell the user the course is available at the app (`valinor start`).

## Writing blocks

Follow the `create-blocks` skill for the quality of individual blocks. In short: one statement per block, self-contained, precise, in the language of the course, with LaTeX in `\( \)` / `$ $` inline and `\[ \]` / `$$ $$` display. Put where it comes from in `source` ("Lecture 4, p. 12"), never invented citations.

## Rules

- Write only what the source supports or what is standard, checkable mathematics. Do not invent theorems, page numbers or attributions.
- Do not delete or overwrite an existing course. Importing never replaces one unless `--merge` is passed and the user asked for it.
- Do not add exercises, scores, difficulty levels or progress fields. The app has none.
- Keep temporary files out of the repository, and do not commit courses: they are private study data.
