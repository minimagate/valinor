# Architecture

One Rails 8 app, one machine, one user. No accounts, no cloud services except
OpenRouter, which is called only from the server.

## Data

```
Course ─< Concept ─< Block            ordered by position; uid prefixes crs_ cpt_ blk_
Course ─< Conversation ─< Message ─< ToolExecution      (cnv_)
Memory (one per course, one global) ─< MemoryVersion    append-only
```

- `Block#content_digest` and `learned_digest` give "changed since learned": a
  block is learned only if the student marked it, and shows as changed when its
  content digest differs from the one recorded at that moment.
- A conversation is about a course, or about one block. If the block is deleted
  the conversation stays and says so.
- SQLite in three files (`primary`, `queue`, `cable`) under `storage/`, each with
  its own migrations path. WAL mode; Puma, Solid Queue and Solid Cable write concurrently.

## Process model

`valinor start` runs Puma with Solid Queue inside it (`SOLID_QUEUE_IN_PUMA=1`), so
the worker inherits the environment (and the API key) and there is one thing to run.

## Study interface

Server-rendered ERB, Turbo and Stimulus; no JavaScript build. Markdown is
rendered on the server (`Prose::Renderer`): code is stashed, math is stashed, Redcarpet
(`filter_html`, `safe_links_only`) renders, the HTML is sanitized, and math is restored
as escaped `<span class="math" data-tex>` nodes. KaTeX (vendored) typesets them in the browser
through the `math` Stimulus controller. Math is therefore never injected as markup.

## The tutor

```
POST /conversations/:uid/messages
  Message.send_to_tutor!   one transaction: user message + empty streaming assistant message
  TutorTurnJob             enqueued after commit
    pin memory             fold in earlier conversations, pin versions to the conversation (once)
    Tutor::Turn            bounded loop (6 steps, the last without tools)
      Llm::OpenRouter::Client#stream     SSE; text deltas and tool-call fragments
      Tutor::Tools                       calculate, get_course_structure, list_blocks, get_block
      Tutor::Stream                      throttled save + Turbo Stream broadcast over Solid Cable
```

- The prompt (`Tutor::Prompt`) is rebuilt from stored data on every turn: system text,
  course and block context, pinned memory (`Memory::Context`), then history in which tool
  calls and results are replayed before the answer they produced.
- **Stop** sets `status = "stopped"` from the controller. The job polls the row (about every
  0.4 s), cancels the request, and `finish` uses a conditional update so a stop is never
  overwritten by "complete". A streaming message older than two minutes is shown as interrupted.
- **Tools** accept a course id only implicitly: `Tools.new(course)`. A block from another
  course is reported as not found. Results are bounded (`MAX_BLOCK_CHARS`).
- **Calculator** (`Calculator`, `lib/python/calculator.py`): a fixed set of operations,
  a whitelist tokenizer, SymPy in a git-ignored `.venv`, `python3 -I`, resource limits,
  an 8 s timeout and a stripped environment. No `eval` of model text, no file or network access.
- The provider request sets `provider.require_parameters: true`. Errors, including errors inside
  an otherwise successful stream, become a failed message with a readable explanation.

## Learning memory

Structured JSON validated by `Memory::Schema` (bounded sections: understanding with evidence ids,
difficulties, open questions, recent sessions; and a global part about how the student learns).

- `Memory::Consolidator` runs as a **separate** model call (`OPENROUTER_MEMORY_MODEL`, JSON schema
  response), never inside the tutor turn. It reads conversations not yet consolidated
  (`consolidated_through_message_id`), updates the course memory then the global memory,
  drops evidence ids that do not exist in the course, validates, retries once with the error,
  and appends a version only if something changed.
- `ConsolidateMemoryJob` is scheduled after a quiet period (10 minutes), one at a time per course.
- Writers use `expected_number`: if the memory changed meanwhile (a manual edit), the older
  result is discarded rather than overwriting it (`Memory::Stale`).
- A conversation keeps the versions it started with (`memory_pinned_at`), so its tutor
  does not change behaviour mid-conversation. `/memory` is read-only; edit with the CLI.

## CLI

`lib/valinor/cli*`: Thor, loaded with the Rails environment, calling the same models and services as the
web app. `--json` envelope and exit codes are in `docs/cli.md`. `setup` runs before Bundler loads.

## Security notes

- The API key is read from `ENV` by `Llm::OpenRouter::Client` only; `inspect` is redacted, and no
  code path writes it anywhere. Tests assert it never appears in messages, tool results or pages.
- Binds to 127.0.0.1. Markdown and HTML from courses or the model are sanitized.
- Importing a course is one transaction with path-addressed validation errors.

## Known limits

- Single user, local only; no authentication by design.
- The calculator covers a defined set of operations, not arbitrary SymPy.
- One tutor answer at a time per conversation.
