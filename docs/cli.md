# Command-line interface

`valinor` (or `bin/valinor`) operates on the same database as the web
application, through the same services.

## Conventions

- Courses are addressed by slug or id (`aritmetica`, `crs_…`). Concepts, blocks and
  conversations are addressed by id (`cpt_…`, `blk_…`, `cnv_…`).
- `--json` on any command prints `{"ok": true, "data": …}` on success and
  `{"ok": false, "error": {"code", "message", "details"}}` on failure, both on stdout.
- Destructive commands ask for confirmation; `--yes` skips the prompt.
  Without a terminal and without `--yes` they refuse.
- Positions are 1-based.
- Help: `valinor help`, `valinor help course`, `valinor help course create`.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Success |
| 1 | Unexpected failure |
| 2 | Usage error (unknown command, missing argument) |
| 3 | Not found |
| 4 | Validation failed |
| 5 | Conflict or confirmation declined |
| 6 | OpenRouter or another upstream dependency failed |

## Application

```bash
valinor setup      # bundle, Python virtualenv with SymPy, database
valinor start      # web app + background worker on http://127.0.0.1:3000
valinor doctor     # database, SymPy, API key (never printed), model availability
```

`start` takes `--port`. The server binds to 127.0.0.1 only, and the worker runs
inside the server process so both inherit the exported `OPENROUTER_API_KEY`.

## Courses

```bash
valinor course list
valinor course create "Aritmetica" [--description TEXT] [--slug SLUG]
valinor course show aritmetica
valinor course update aritmetica [--title T] [--description T] [--slug S] [--position N]
valinor course delete aritmetica [--yes]
valinor course import FILE [--validate] [--merge] [--include-progress]
valinor course export aritmetica [--include-progress] [--output FILE]
```

`course show` lists concepts and blocks with ids and learned state.
`course export` prints to stdout unless `--output` is given.

## Concepts

```bash
valinor concept list aritmetica
valinor concept create aritmetica "Group theory" [--position N]
valinor concept show CPT
valinor concept update CPT --title "Groups"
valinor concept move CPT --position 2
valinor concept delete CPT [--with-blocks] [--yes]
```

## Blocks

```bash
valinor block list CPT
valinor block create CPT --title "Lagrange's theorem" (--file F.md | --content TEXT) [--source TEXT] [--position N]
valinor block show BLK
valinor block update BLK [--title T] [--file F.md | --content TEXT] [--source TEXT]
valinor block move BLK [--concept CPT] --position N
valinor block delete BLK [--yes]
valinor block learn BLK
valinor block unlearn BLK
```

`--file -` reads the statement from standard input. Deleting a block keeps its
conversations, which then show that the block was removed.

## Progress

```bash
valinor progress show aritmetica [--json]
```

Explicit progress only: which blocks the student marked as learned, per concept,
and which of those changed since they were marked.

## Memory

```bash
valinor memory show aritmetica [--json]
valinor memory history aritmetica
valinor memory consolidate aritmetica     # needs OPENROUTER_API_KEY
valinor memory export aritmetica [--output FILE]
valinor memory update aritmetica --file memory.json
valinor memory reset aritmetica [--yes]
valinor memory global [--json]
```

`memory update` validates the file against the memory schema and appends a new
version; history is never rewritten. `reset` appends an empty version.

## Conversations

```bash
valinor conversation list aritmetica
valinor conversation show CNV
valinor conversation export CNV [--output FILE]
```
