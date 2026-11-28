# Course format

Courses are exchanged as a single JSON document. The format is versioned; this
file describes version 1.

```json
{
  "format": "valinor.course",
  "version": 1,
  "course": {
    "id": "crs_k3x9a2m1qz",
    "slug": "aritmetica",
    "title": "Aritmetica",
    "description": "Optional text.",
    "concepts": [
      {
        "id": "cpt_p0w8d4n7ab",
        "title": "Group theory",
        "blocks": [
          {
            "id": "blk_v2c6h1t5ye",
            "title": "Lagrange's theorem",
            "content": "Let \\(G\\) be a finite group ...\n\n$$\n|G| = [G:H]|H|\n$$",
            "source": "Lecture 4, p. 12",
            "learned": false
          }
        ]
      }
    ]
  }
}
```

## Fields

| Field | Required | Notes |
|---|---|---|
| `format`, `version` | yes | Must be `valinor.course` and `1`. |
| `course.title` | yes | |
| `course.slug` | no | Derived from the title when absent. Lowercase letters, digits, hyphens. |
| `course.id`, `concept.id`, `block.id` | no | Stable identifiers (`crs_`, `cpt_`, `blk_`). Present in exports; omit them when authoring a new course. |
| `course.description` | no | |
| `concept.title` | yes | |
| `block.title` | yes | |
| `block.content` | yes | Markdown with LaTeX: `\( \)` and `$ $` inline, `\[ \]` and `$$ $$` display. |
| `block.source` | no | Free-text reference to where the statement comes from. |
| `block.learned` | no | Only written by `export --include-progress`; only read by `import --include-progress`. |

Order is the array order, and is preserved on export and import.
A block is a block: there is no `type` field.

Content exports never contain conversations or learning memory. Those are
exported separately (`valinor conversation export`, `valinor memory export`).

## Importing

```bash
valinor course import ./aritmetica.json --validate   # check only, change nothing
valinor course import ./aritmetica.json              # create; refuses if the slug exists
valinor course import ./aritmetica.json --merge      # update an existing course
```

An import is a single transaction: any error leaves the database untouched.

`--merge` matches existing records, never deletes anything, and then applies the
file's ordering:

1. a concept or block with an `id` is matched by that `id` (it must belong to this course);
2. otherwise a concept is matched by title within the course, and a block by title within its concept;
3. matched records are updated, unmatched ones are created.

A block's `learned` state is left alone unless `--include-progress` is given.
When a merge changes the content of a block the student marked as learned,
the block is reported as "changed since learned" rather than silently
remaining fully learned.

Validation errors name the JSON path, for example
`course.concepts[2].blocks[0].title: can't be blank`.
