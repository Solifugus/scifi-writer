# scifi-writer

A desktop application, written in gBASIC, for building out one-off stories
whose plot you design. You write the beats; the AI drafts each chapter from
them, critiques it, and revises it on request; you edit until it is yours;
then it compiles into a manuscript, a PDF and an EPUB.

Stories are folders of Markdown files, kept outside this repository. The
model is local Ollama by default, or Claude through your Claude subscription
(the Claude Code CLI) or the Claude API, and nothing is sent to any of them
without being shown to you first.

- [docs/design.md](docs/design.md) — the design. Read it first.
- [docs/findings.md](docs/findings.md) — what building this in gBASIC cost,
  for improving gBASIC.

Status: stage 1 of the design (§10), the skeleton, is done. The window opens
a story folder or starts a new one from `templates/`, lists its parts in a
tree (chapters with their status), edits a file in the memo with a modified
marker, previews it as Markdown, and saves it; unsaved text is kept under the
story's `.history/` rather than lost. No model is connected yet.

    make run                          start it
    make run STORY=examples/stories/the-signal
    make test                         offline checks, including the window's
                                      own drive-through (--self-test)
    make spikes                       the live Ollama and Claude checks

## License

Copyright 2026 Matthew C. Tedder. Licensed under the GNU General Public
License, version 2 only, with an additional permission for gBASIC. See
[LICENSE](LICENSE) for the license and [EXCEPTION](EXCEPTION) for the
permission. SPDX: `GPL-2.0-only WITH LicenseRef-gBASIC-exception`.
