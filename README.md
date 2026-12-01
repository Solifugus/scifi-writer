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

Status: stage 7 of the design (§10) is done. The window opens a story folder
or starts a new one from `templates/`, reads the whole story into records,
and lists its parts in a tree: chapters come from the plot and the chapter
files together, each with its status, and a chapter the plot names but no
file holds yet can be started from the Chapter menu. The Checks tab lists
what is missing or disagrees (a chapter with no beats, a file no plot heading
names, a title or number that differs, a beat naming someone with no
character file, front matter that does not read), and choosing one opens the
file at its line. Files are edited in the memo with a modified marker,
previewed as Markdown and saved; unsaved text is kept under the story's
`.history/` rather than lost.

The Chat tab talks about the story with a model, about the chapter chosen in
the tree or the whole story, and the answer streams in while the window stays
usable (Stop ends it). The Packet tab shows exactly what the next request
sends: each part, how it is sent (whole, by its ends, by its summary), its
size against the model's context window, and what was cut back to fit. The
AI menu switches between Ollama (mistral-nemo by default), the Claude
subscription through Claude Code, and a mock that needs neither. Settings
live in `~/.config/scifi-writer/settings.md`; `templates/settings.md` lists
them.

Chapter > Draft from its beats (Ctrl+D) has the model write the chapter
chosen in the tree, streaming into the editor; when it is in, the text the
file had is kept under `.history/`, the file is marked drafted, and a second
request writes its summary into the front matter for later chapters' packets.
Chapter > Bring back the previous version undoes it. The Critique tab checks
the chapter against `patterns.md` (the story's, or the defaults in
`templates/`), highlighting each match in the editor, and shows its measured
traits: sentence and paragraph length, dialogue share, adverbs, dialogue tags,
repeated words and phrases.

The voice comes from a style library beside the stories (`~/stories/.style/`):
passages by authors whose prose works, studied into measured traits (counted
here) and described ones (named by the model, edited by you). Style > Install
the starter excerpts adds public-domain passages from Wells, Conan Doyle,
London, Shelley and Burroughs. The Style tab studies an author, adds their
traits to a story's `style.md` to be ticked, and sets its targets from their
measures; a draft is sent the ticked traits' descriptions and the targets,
never an author's name or a passage, and the Critique tab shows the draft's
measures against the targets. Passages you paste in from books you own stay in
that folder: never committed, shipped, or sent with a draft.

Critique (in the Critique tab, or the Chapter menu) has the model weigh the
chapter against its beats, people, earlier chapters, rules and style, as
separate points in `critiques/<chapter>.md`, with the pattern matches as points
of their own. Tick the ones to act on and Revise: the revision arrives as an
unsaved edit, Compare shows what changed word by word, and Save keeps it (the
old text going to `.history/`) or Discard drops it.

Story > Compile the book (Ctrl+B) writes `build/manuscript.md`, a 6x9 inch
`build/book.pdf` (an embedded serif font, justified, with chapter openings,
running heads and page numbers) and `build/book.epub`, checked by `epubcheck`
when it is installed.

A new story is a git repository when git is installed (turn it off with
`git: no` in the settings), and every save, draft, critique and kept revision
is a commit saying what happened and which model did it. Moving the story core into a library shared with Hello
Earth is the last stage.

    make run                          start it
    make run STORY=examples/stories/the-signal
    make test                         offline checks, including the window's
                                      own drive-through (--self-test)
    make spikes                       the live Ollama and Claude checks,
                                      including one real chat through the
                                      window's own code (--live)
    make drafts                       chapter 2 of the demo drafted live by
                                      each model, for comparing them
    make studies                      H. G. Wells studied live by each model
    make revisions                    a draft critiqued and revised live by
                                      each model

## License

Copyright 2026 Matthew C. Tedder. Licensed under the GNU General Public
License, version 2 only, with an additional permission for gBASIC. See
[LICENSE](LICENSE) for the license and [EXCEPTION](EXCEPTION) for the
permission. SPDX: `GPL-2.0-only WITH LicenseRef-gBASIC-exception`.
