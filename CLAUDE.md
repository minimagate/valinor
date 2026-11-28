# Valinor: notes for Claude Code

Valinor is a local-first mathematics study app (Rails 8, SQLite, Hotwire). Read
`docs/architecture.md` before changing how the tutor, memory or streaming work.

## Commands

```bash
bin/valinor setup | doctor | start          # also: bin/valinor help
bin/rails test [path[:line]]                 # run the narrowest test first
bin/rubocop -a
bin/rails zeitwerk:check
```

Use the `valinor` CLI to read or change courses, blocks, progress and memory;
never write to the database directly. The skills in `.claude/skills/` explain how
to create and organize courses.

## Rules that matter

- **Secrets.** `OPENROUTER_API_KEY` comes from the environment only. Never write
  it to source, the database, logs, exports, JavaScript or committed files, and
  never ask for it in the UI. Do not print the client (`Client#inspect` hides it).
- **Private data is never committed**: `storage/`, `exports/`, `log/`, `.venv`,
  courses, conversations, memory. Check `git status` before committing.
- **No silent model fallback.** The model is `OPENROUTER_MODEL` or the default.
- **The tutor has exactly four tools**: `calculate`, `get_course_structure`,
  `list_blocks`, `get_block`. Every tool is scoped to the conversation's course.
- **Memory is rewritten only by consolidation** (a separate model call) or by
  `valinor memory update`/`reset`. Versions are append-only.
- **Design.** One quiet column, system font, no component library, no chat
  bubbles or avatars, no scores or progress bars. Custom CSS in
  `app/assets/stylesheets/application.css`. Icons are inline Lucide SVGs in `app/icons/`.

## Conventions

- Zeitwerk: one constant per file. `Markdown` is Redcarpet's, hence `Prose::Renderer`;
  `Memory` is an ActiveRecord class, so its services are `Memory::Consolidator` etc.
- Ids are type-prefixed (`crs_`, `cpt_`, `blk_`, `cnv_`).
- Tests mock OpenRouter with WebMock; no test calls the network. Example data is
  English with international names and context.
- Rubocop (omakase) must pass.
