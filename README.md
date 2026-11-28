# Valinor

A quiet, local-first place to study mathematics. You keep your course material as
**courses → concepts → blocks**, read each block, ask a tutor about it, and mark
it learned when you are. Everything lives in one SQLite database on your machine.

- **Blocks.** A block is one self-contained statement or idea, written in Markdown
  with LaTeX (rendered with KaTeX).
- **Tutor.** Ask about a whole course or about one block. The tutor streams its
  answer, looks things up in your course with tools, and uses a SymPy-backed
  calculator for exact results instead of mental arithmetic.
- **Learning memory.** What the tutor has learned about how you study is kept as
  structured, versioned notes you can read (`/memory`) and edit from the CLI.
- **Claude Code skills.** Create and organize courses by talking to Claude Code.
- **No gamification.** No scores, streaks or progress bars. Progress is what you
  mark as learned.

Website: <https://minimagate.github.io/valinor/>

<p align="center">
  <img src="docs/images/outline.png" alt="A course outline: concepts and their blocks, with learned blocks in darker ink" width="49%">
  <img src="docs/images/block.png" alt="A block: one statement typeset with KaTeX, with a link to ask the tutor about it" width="49%">
</p>
<p align="center">
  <img src="docs/images/chat.png" alt="A conversation with the tutor about one block" width="49%">
  <img src="docs/images/memory.png" alt="The learning memory page" width="49%">
</p>
<p align="center"><sub>Screenshots use the bundled example course (<code>examples/group-theory.json</code>); the conversations are illustrative.</sub></p>

## Requirements

Ruby 3.3 (see `.ruby-version`), Python 3.9+ for the calculator, SQLite, and an
[OpenRouter](https://openrouter.ai) API key for the tutor.

## Quick start

```bash
git clone https://github.com/minimagate/valinor.git
cd valinor
export OPENROUTER_API_KEY=...        # from your shell profile, never from the browser
bin/valinor setup                    # gems, Python virtualenv with SymPy, database
bin/valinor doctor                   # checks everything, never prints the key
bin/valinor start                    # http://127.0.0.1:3000
```

To run `valinor` from anywhere: `ln -s "$PWD/bin/valinor" ~/.local/bin/valinor`
(`bin/valinor` resolves the link, so it keeps working from any directory).

## Create a course

Use Claude Code from the repository (or with the skills installed globally, see
below) and ask, for example: *"Create a Valinor course from these lecture notes."*
The skills in `.claude/skills/` drive the `valinor` CLI:

| Skill | Use it to |
|---|---|
| `create-course` | build a new course from notes, a chapter or a topic |
| `create-blocks` | add or improve blocks in an existing course |
| `organize-course` | reorder, rename, split or merge concepts and blocks |
| `review-progress` | see how you are doing and what to study next |

Install them for every project (and for both Claude Code config folders if you
use two accounts):

```bash
mkdir -p ~/.claude/skills
for skill in .claude/skills/*; do ln -sfn "$PWD/$skill" ~/.claude/skills/; done
```

To try it without writing anything, import the example course: `valinor course import examples/group-theory.json`.

You can also write the course file by hand: see [docs/course-format.md](docs/course-format.md),
then `valinor course import course.json`.

## The CLI

`valinor course|concept|block|progress|conversation|memory …`, with `--json` on
everything. Full reference: [docs/cli.md](docs/cli.md).

## Configuration

| Variable | Purpose | Default |
|---|---|---|
| `OPENROUTER_API_KEY` | Tutor and memory. Read from the environment only. | required |
| `OPENROUTER_MODEL` | Tutor model | `deepseek/deepseek-v4.1-flash-1017` |
| `OPENROUTER_MEMORY_MODEL` | Memory consolidation model | same as the tutor model |

There is deliberately no fallback to another model: if the configured model is
unavailable, the answer fails with a clear message and `valinor doctor` says why.

## Privacy

- Your data stays in `storage/` (SQLite). It is git-ignored; so are `exports/`,
  logs and `.venv`.
- The API key is read from the environment. It is never stored in the database,
  logs, exports, committed files or sent to the browser.
- The server listens on `127.0.0.1` only. There are no accounts.
- **What leaves your machine:** to answer, the tutor sends OpenRouter (and the
  model provider it routes to) your messages, the parts of the course the tutor
  looks up, and your learning memory. Memory consolidation sends conversation
  excerpts. Check OpenRouter's and the provider's data policies if the material
  is sensitive. The calculator runs locally.

## Development

```bash
bin/rails test        # full suite
bin/rubocop           # lint
bin/valinor doctor
```

Architecture: [docs/architecture.md](docs/architecture.md). Contributor notes
for Claude Code: [CLAUDE.md](CLAUDE.md). The landing page is an Astro site in
`website/`, deployed to GitHub Pages by `.github/workflows/pages.yml`.

## License

[MIT](LICENSE).
