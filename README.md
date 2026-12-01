# scifi-writer

A desktop application for writing one-off stories: you design the plot, and
AI models write the prose. It is written in gBASIC, on its Qt user interface,
partly as a showcase for gBASIC; every gap the platform shows while building
it is logged in [docs/findings.md](docs/findings.md) for improving gBASIC.

## How it works

**A story is a folder of Markdown files**, outside this repository:
`story.md` (the premise), `plot.md` (chapters and their beats, the events
each must contain), and characters, settings, rules, style and chapters,
each a file. Edit them here or in any editor; the application keeps no state
the files do not hold. Each story is also a git repository, committed to at
every save and every AI change, naming the model that made it.

**One window, three panes:** the story's parts with each chapter's status;
an editor with a Markdown preview; and tabs for Checks (missing beats,
unknown names, files that disagree), Chat (talking the story over with a
model), Packet (exactly what the next request sends), Critique and Style.

**Each chapter goes round a cycle:**

1. **Draft:** a model writes it from its beats, inventing no events.
2. **Critique:** a model lists separate points against the plot, the
   characters, the rules and the style; a model's habitual phrasings are
   caught by patterns, not judged by a model.
3. **Revise:** tick the points to act on, the model rewrites with them, and
   you compare the two versions word by word, then keep, edit or discard.
   The old text is always kept before an AI replaces it.

**The voice comes from a style library** (`~/stories/.style/`): passages by
authors whose prose works, studied into measured traits (sentence length,
dialogue share, adverbs) and described ones (named by a model, edited by
you). A story ticks the traits it wants; a draft is sent their descriptions
and target measures, never an author's name or a passage, and its measures
are shown against the targets. Five public-domain authors come as a starter
set.

**Compile** turns the chapters, in plot order, into a manuscript, a typeset
6x9 inch PDF and an EPUB.

**Models:** Ollama (mistral-nemo, local and free) by default; the Claude
subscription through the Claude Code CLI; and a mock for tests. Nothing is
sent without being shown in the Packet tab first, and answers stream in
without freezing the window. Settings are in
`~/.config/scifi-writer/settings.md` (`templates/settings.md` lists them).

## More

- [docs/design.md](docs/design.md): the design. Read it first.
- [docs/findings.md](docs/findings.md): what building this in gBASIC cost.

Status: stages 0 to 7 of the design (§10) are done. Stage 8, moving the
story core into a library shared with Hello Earth, waits for that port.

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
