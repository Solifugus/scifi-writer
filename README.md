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

Status: designed; nothing built yet.

## License

Copyright 2026 Matthew C. Tedder. Licensed under the GNU General Public
License, version 2 only, with an additional permission for gBASIC. See
[LICENSE](LICENSE) for the license and [EXCEPTION](EXCEPTION) for the
permission. SPDX: `GPL-2.0-only WITH LicenseRef-gBASIC-exception`.
