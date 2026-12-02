# scifi-writer — design

A desktop application, written in gBASIC, for building out one-off stories
whose plot the author designs. The author decides what happens; the AI turns
each part of the plot into prose, critiques it, and revises it on request; the
author edits until the words are theirs. When the story is done, it compiles
into a manuscript and a book.

It is also a gBASIC showcase: a real desktop application on the `ui` module,
written to find out what gBASIC lacks. What it lacks is a finding, not a
failure (§9).

---

## 1. Principles

1. **The plot is the author's.** The AI never invents a beat. It expands the
   beats it is given and may suggest others, which the author adds or ignores.
2. **Nothing reaches the model unseen.** Every request is shown as the exact
   packet that will be sent, with its size, before it is sent.
3. **Files are the truth.** A story is a folder of Markdown files with
   frontmatter, readable and editable in any text editor and kept under git if
   the author likes. The application holds no state a file does not.
4. **Every AI change can be undone.** Before the AI replaces any text, the old
   text is kept.
5. **Light for a short story, able for a novel.** A short story is a premise
   and a handful of beats; nothing else is required. Characters, setting and
   rules are added when the story needs them.
6. **Skeleton first.** Each stage is a working program, thin everywhere,
   before any part of it is thick ([§10](#10-stages)).

## 2. The workflow

```
premise ──▶ plot (beats) ──▶ build-out ──▶ critique ──▶ revise ──▶ compile
               ▲  characters, setting, rules: added as needed  │
               └────────────────── edit anywhere ──────────────┘
```

1. **Premise.** A paragraph: the what-if, the genre, the intended length.
2. **Plot.** The author writes the beats, in order, grouped into chapters. A
   beat is a sentence or a paragraph: what happens, and to whom. The author may
   talk the plot over with the AI in the chat panel, but only the author writes
   to `plot.md`.
3. **Cast, setting, rules.** Character files, setting files and the story's
   writing rules, each optional, each added when a beat needs it.
4. **Build-out.** The author picks a chapter; the AI drafts its prose from its
   beats and everything the packet holds (§5). The draft lands in the chapter
   file, marked as a draft, for the author to edit.
5. **Critique.** On request, the AI critiques a chapter against the rules, the
   characters and the plot: pacing, voice, consistency, whether each beat
   happened. Each point is a separate item.
6. **Revise.** The author ticks the critique items to act on and the AI
   revises the chapter with them. The author compares the two versions and
   keeps, edits, or discards the revision.
7. **Compile.** The chapters, in plot order, become a manuscript and a book
   (§7).

Steps 4 to 6 repeat per chapter in any order. The chat panel is available
throughout, for talking about the story without changing a file.

## 3. A story on disk

Stories live outside this repository, in a stories folder the author chooses
(default `~/stories/`). One folder per story:

```
<story>/
	story.md                  premise and settings for this story
	plot.md                   the author's plot: chapters and beats
	style.md                  the voice: chosen traits, tense, point of view (optional)
	patterns.md               phrasings to flag in drafts (optional; defaults offered)
	rules.md                  writing rules (optional; defaults offered)
	characters/<name>.md      (optional)
	settings/<name>.md        places, technology, history (optional)
	chapters/<nn>-<slug>.md   the prose, one file per chapter
	critiques/<nn>-<slug>.md  a chapter's critique items, a checklist (optional)
	notes/                    anything else; never sent unless asked
	.history/                 previous versions, kept before every AI change
	build/                    compiled output
```

**`story.md`** frontmatter: `title`, `author`, `genre`, `length` (`short` |
`novella` | `novel`), `target_words`, `pov`, `tense`, `status`, `known`. Its
body is the premise. `known` lists names the plot uses that are neither
characters nor settings ("Earth"), so the check for unknown names (§10, stage
2) passes them.

**`plot.md`** has no frontmatter. Each chapter is a `##` heading and each beat a
list item under it, so the author can write it as an outline:

```markdown
## 1. The Signal
- Ada hears the repeating pulse during her night shift and logs it as noise.
- The pulse answers her when she taps the console.

## 2. Nobody Believes Her
- ...
```

A chapter heading's number ties it to `chapters/<nn>-*.md`. Moving a chapter
in `plot.md` renumbers its file; the application offers the rename and does it
only when the author agrees.

**`chapters/<nn>-<slug>.md`** frontmatter: `chapter`, `title`, `status`
(`planned` | `drafted` | `revised` | `final`), `summary` (a few sentences, used
to keep long books inside the model's context, §5), `words`. The body is the
prose.

**`characters/*.md`** and **`settings/*.md`** follow Whatif's templates
(`~/development/whatif/templates/`) where the fields apply — name, role,
internal struggle, initial misbelief, intended arc, voice, relationships — so
that one story core can read both projects' files (§8). Fields a story does
not use stay empty.

**`rules.md`** is a list, one rule per item, each with an on/off box:

```markdown
- [x] Show, don't tell: emotion through action and dialogue.
- [x] Keep one point of view per scene.
- [ ] Roughly 30% narration, 70% dialogue.
```

A new story is offered the defaults from the earlier scifi-writer (show don't
tell, avoid clichés, realistic implications, consistent POV, dialogue balance).

**Frontmatter** is a subset of YAML: `key: value`, lists in `[a, b]` or `- a`
form, one level of nesting, `#` comments. gBASIC has no YAML reader, so the
story core carries a parser for exactly this subset and refuses anything
outside it by line number, rather than guessing (§9).

**`critiques/<nn>-<slug>.md`** is a chapter's critique: who made it and when
in its frontmatter, then one item per line, `- [ ] **Name**: what is wrong and
how to fix it`. The model's points come first, then one item per pattern match,
so a habit is revised away like any other point. Ticking an item (in the
Critique tab or any editor) marks it for the next revision. Critiquing again
keeps the previous critique under `.history/`.

**A revision** arrives in the editor as an unsaved edit of the chapter, marked
`status: revised`. Compare shows it against the saved text in the preview,
paragraph by paragraph and, within a changed paragraph, word by word: struck
through what goes, in bold what comes. Save keeps it (the text it replaces goes
to `.history/` first, and its summary is written again); Discard puts the saved
text back; or the author edits it first. Chapters are sent to the model as
their prose, without their frontmatter.

**Git.** A new story is made a git repository (branch `master`) when git is
installed, unless the settings say `git: no`; Story > Keep its history in git
does it for a story that is not one. The application then commits at the
natural points: a save, a chapter started, a draft with its summary, a
critique, a kept revision, a change to `style.md` from the Style tab. Each
commit names what happened and, for a model's work, which model did it.
`build/` and `.history/` are ignored. Only a folder with its own `.git` is
committed to, so a story inside another repository is left alone. Git is run,
never linked; a commit that fails (no git identity, say) is said in the status
line and nothing else stops.

**`.history/`** holds `<file>/<timestamp>.md`, one per AI change, written
before the change. Nothing in it is ever sent to a model.

## 4. The window

One window, three panes, on the `ui` module:

```
┌ scifi-writer — The Signal ───────────────────────────────────────────────┐
│ File  Story  Chapter  AI  View                                            │
├───────────────┬──────────────────────────────────┬────────────────────────┤
│ Story         │ chapters/01-the-signal.md        │ [Chat] [Packet] [Critique]
│ Plot          │ ──────────────────────────────── │                        │
│ Style · Rules │ The pulse came at 3:12, the way  │ You: does chapter 2    │
│ Characters    │ it always did...                 │ move too fast?         │
│   Ada         │                                  │                        │
│ Settings      │                                  │ AI: The first two      │
│ Chapters      │                                  │ beats share a scene... │
│ ▸ 1 drafted   │                                  │                        │
│   2 planned   │                                  │ ┌────────────────────┐ │
│   3 planned   │                                  │ │                    │ │
│               │ [Edit] [Preview]   1,842 words   │ └──────────── [Send] ┘ │
├───────────────┴──────────────────────────────────┴────────────────────────┤
│ Ollama · mistral-nemo · idle                               ~/stories/signal │
└───────────────────────────────────────────────────────────────────────────┘
```

- **Left:** the story's parts, with each chapter's status.
- **Middle:** the selected file in a `memo`, with a `markdown` preview beside
  or in place of it. Prose is Markdown; `memo` is plain text, and that is the
  intent: emphasis is `*italic*`, scene breaks are a line holding `* * *`.
- **Right:** tabs. *Chat* talks about the story. *Packet* shows exactly what
  the next request will send and its size, for every kind of request.
  *Critique* lists a chapter's critique items with a box each, and the Revise
  button.
- **Bottom:** the model in use and whether a request is running.

The window stays responsive while the model works (§6). Saving is explicit
(Ctrl+S) with a modified marker, plus a timed save of unsaved edits to
`.history/` so a crash loses nothing.

## 5. What the model is sent

The packet is assembled by one function per kind of request — chat, draft,
critique, revise, summarize — and the Packet tab shows its output before
anything is sent.

| Part | Sent |
|---|---|
| `story.md`, `style.md`, `rules.md` (enabled rules) | whole, always |
| `plot.md` | whole, always: the model must know where the story goes |
| characters and settings named in the chapter's beats | whole |
| the other characters and settings | whole, while there is room: the first thing left out |
| the chapter being worked on, and its beats | whole |
| the chapter before it | whole |
| the chapter before that | its first and last few paragraphs |
| every earlier chapter | its `summary` |
| `notes/` | only what the author attaches by hand |

A chapter's `summary` is written by the AI when the chapter is drafted or
revised and is the author's to edit; a chapter without one is sent as its
first paragraph. For a short story every chapter usually fits whole, and the
rules above change nothing.

Before sending, the size is checked against the model's context window, and
if it does not fit, the characters and settings the beats do not name are
left out first, then the earliest whole chapters are cut back to their
summaries, then the oldest exchanges of a conversation. The packet says what
was cut. (Unnamed settings are sent when they fit because a model that is not
told the observatory's name invents one: measured in stage 4.)

## 5a. Style: traits, not imitation

The author supplies concepts, not prose, so the voice comes from elsewhere: from
traits picked out of authors whose prose works, mixed per story. A trait is a
description and, where it can be, a measurement. Never the author's text.

**The style library** lives beside the stories, in `~/stories/.style/`, shared by
every story and never part of this repository:

```
.style/
	sources/<author>/<excerpt>.md    passages to study (see below)
	traits/<author>.md               what was found in them
```

**Studying a source.** For each author, a few passages of a page or two:

- public-domain authors (Wells, Verne, Doyle, London, Shelley, Burroughs and
  the like) can be studied freely, and a starter set of their excerpts can
  ship in `examples/style/`;
- passages from books the author owns, by living authors, are pasted into
  `sources/` for private study. They are never committed, never shipped, and
  never sent with a draft. A model sees them only when studying them.

Studying produces `traits/<author>.md` in two parts:

1. **Measured**, by gBASIC, with no model: sentence length (mean and spread),
   paragraph length, share of dialogue, words per dialogue line, how often
   sentences open with the subject, adverbs per thousand words, dialogue tags
   other than *said*, words a passage repeats. These are counts, so they are
   tested and they compare across authors.
2. **Described**, by the model, as short named traits, each with what it
   does and why it works: "enters scenes late and leaves early", "one concrete
   sensory detail per beat, never three", "lets dialogue carry exposition the
   characters would plausibly say". The author edits, deletes and renames
   them.

**Described in general terms.** A trait names a technique, not the
passage's own pictures: "the strange thing is shown only in fragments", never
"a flick of dark tendrils". A description that keeps the source's images (a
staircase, cabmen, an apple barrow) hands them to every draft that follows it,
which is the pastiche this design exists to avoid; the study request asks for
general terms, and the author edits any that slip through.

**Mixing.** A story's `style.md` takes traits by name from any number of
authors, plus tense and point of view, and target ranges for the measured
ones (for example a sentence-length spread at least as wide as one author's).
What a draft is sent is the traits' descriptions, never a source passage and
never "write like" a named author: a description is what the model can
follow, and it keeps the result from being a pastiche of one writer.

**On disk.** A traits file keeps the measures in its front matter
(`sentence_mean: 22.7`) above a readable list of them, then the described traits
as `- **Name**: what it does and why it works`, which is also the form the model
is asked to answer in. Studying an author again keeps the previous traits file
under `traits/.history/`. A story's `style.md` picks traits as a checklist under
`## Traits`, `- [x] H. G. Wells: Places named exactly`, so mixing is ticking; its
front matter holds `pov`, `tense` and the targets, each a range (`12-18`, `8-`
at least, `-6` at most); the rest of its body is the author's own notes on the
voice, sent as written. A pick the library cannot resolve (an author not
studied, a trait renamed) is a check in the Checks tab. The Style tab lists the
library's authors and studies one, adds its traits to the story unticked, or
sets the story's targets from its measures.

**The starter set** (`examples/style/`, installed into the library from the
Style menu): two passages each from H. G. Wells, Arthur Conan Doyle, Jack
London, Mary Shelley and Edgar Rice Burroughs, taken from the public-domain
texts with no transcriber's marks.

**Checking.** After a draft, the measured traits are computed on it and shown
against the targets, beside the pattern check below. A drift is shown, not
corrected; whether to revise is the author's call.

**`patterns.md`** lists phrasings to flag, one per item, each a plain
description and a match:

```markdown
- [x] "Not X but Y" turns: `wasn't .{1,60}, but`
- [x] A shiver down the spine: `shiver (ran|went) (down|up)`
- [x] Three adjectives in a row
- [x] A chapter that ends on a one-sentence paragraph
```

Most are regular expressions; a few, like the last two, are small built-in
checks named in words (so far only the one-sentence ending; a check the
application does not know is reported in the Checks tab rather than ignored).
Beside the patterns, the Critique tab shows the draft's measured traits,
including its repeated three-word phrases ("her heart pounding ×4"), which
catch a model's tics before any list names them. Matches are highlighted in the editor and counted in
the Critique tab. Nothing is judged by a model: a model's habits are what is
being caught, so a model is the wrong judge. The list grows whenever the
author notices a new habit, and a pattern can be marked as one model's
(`model: mistral-nemo`), so the list also becomes a record of each model's
tics.

## 6. The model

- **Providers.** Three, chosen in `~/.config/scifi-writer/settings.md`
  (front matter; `templates/settings.md` lists every key) and switchable
  for the session from the AI menu:
  - **`ollama`** (the default, with `mistral-nemo`): the local RTX 3070 box,
    through its own `/api/chat`, streamed. Free and private.
  - **`claude-code`**: the author's Claude subscription, through the
    installed Claude Code CLI run headless (`claude -p`). No API credit
    needed; requests count against the subscription's usage limits.
  - **`anthropic`** (designed, not built yet): the Claude API, when an `ANTHROPIC_API_KEY` with credit
    is present.

  Keys and logins stay where their own tools keep them; this application
  never reads, stores or passes one.
- **Not blocking the window.** `stdlib/llm.bas` calls `webclient`, which
  blocks, and under `ui.run()` a blocked call freezes the window. So:
  - for `ollama` and `anthropic`, a request is built and read with the pure
    parts of the wire format and sent over the asynchronous `http` module,
    with a watcher on `http.events` taking each piece and updating the window. This is the
    arrangement gProperties uses (its `llmwire.bas`), and copying it a second
    time is itself a finding (§9);
  - for `claude-code`, `process.start` launches `claude` and a timer polls
    the handle (`handle.poll()`, `handle.read()`, neither blocks).
- **The `claude-code` call.** Run so that it is a plain completion, not an
  agent, and stays small:
  `claude -p --system-prompt-file <file> --tools "" --strict-mcp-config
  --setting-sources "" --no-session-persistence --output-format stream-json
  --verbose --include-partial-messages`, with the question written to its
  stdin. Without these flags it brings Claude Code's own system prompt,
  tools and settings into every request. The story goes in a file and the
  question on stdin because Linux limits one argument to 128 KiB, and a
  novel's packet is larger. `claude -p` takes one prompt, so the
  conversation so far is written out ahead of the question. The child is
  started with `env: { ANTHROPIC_API_KEY: nothing }`, because a key in the
  environment takes precedence over the subscription login, and an
  unfunded key fails with "Credit balance is too low".
- **Streaming.** Both paths stream. `http` delivers `data` events as bytes
  arrive, and Ollama's `/api/chat` with `stream: true` sends one JSON line per
  piece; Claude Code's `--output-format stream-json` with
  `--include-partial-messages` does the same on the child's stdout. A draft
  appears in the editor as it is written. (`spikes/ollama_stream.bas`,
  `spikes/claude_stream.bas`.)
- **One request at a time**, cancellable from the status line.
- **Tests never touch the network.** A `mock` provider answers from fixture
  files, as `llm.offline` and gProperties' mock provider do.

## 7. Compiling

`Story → Compile the book` (Ctrl+B) writes into `build/`, from the saved
chapters in plot order (a plot chapter with no file, and a file no plot heading
names, are left out and said so):

- **`manuscript.md`** — title, author, then each chapter under its heading.
  The record, unchanged: compiling never edits prose.
- **`book.pdf`** — a 6×9 inch page set in a serif font embedded from those
  installed (Noto Serif, Liberation Serif or DejaVu Serif, with their italic
  and bold), or the core Times faces when none is. A title page; each chapter
  opening on a fresh, unnumbered page; first-line indents, italics and bold
  within a line, scene breaks; justified lines; margins mirrored, wider on the
  spine's side; running heads (the book's title on a left-hand page, the
  chapter's on a right-hand one) and page numbers on the pages after a
  chapter's first. `gpdf` draws a paragraph in one font, ragged right, so the
  lines are measured and placed in `src/book.bas`. A character the font cannot
  write stops the compile, named, before a page is set. Not done: hyphenation,
  so a justified line can run loose (§9).
- **`book.epub`** — EPUB 3, written with `zip.write`: `mimetype` first and
  stored, the container, the package with a stable identifier made from the
  title and author, the navigation, a title page and a page per chapter.
  When `epubcheck` is installed it checks the book in the background and its
  verdict is added to the status line (and kept in `build/epubcheck.txt`).

DOCX is not planned; there is no writer for it in gBASIC.

## 8. The story core, shared with Hello Earth

Whatif (perhaps to be renamed Hello Earth), to be ported to gBASIC later, works on the
same kinds of files: characters, settings, events, and prose built from an
author's plan by a model that is shown everything first. The parts both need
become one library, kept in this repository until the port begins, then moved
to where both can load it:

- the frontmatter parser and the readers for each kind of file,
- packet assembly, including thinning older text,
- the model wire format and asynchronous sending,
- critique and revise,
- the book compiler.

What stays in scifi-writer is the window and the plot-first workflow. What
stays in Hello Earth is transmissions, reader replies, spoiler gating and the
web server. Whatif's timeline checking (`world_tick`) belongs in the core and
is optional here.

## 9. Findings

`docs/findings.md` is this project's log of everything gBASIC made harder
than it should have been, kept as the work happens, in the entry shape of
`~/development/gbasic/DOGFOOD.md`. Two kinds of entry, equally wanted:

1. **Platform:** a bug, a missing feature, a documentation gap, a surprise.
2. **Agent stumbles:** where an AI agent writing this code wrote the wrong
   idiom, believed a document that was wrong, or asked `gbasic --doc`
   something it could not answer. These are how gBASIC becomes easier for AI
   programmers, and they are recorded plainly, including the embarrassing
   ones.

This repository never edits `~/development/gbasic`. Findings reach gBASIC
through that repository's own process.

Expected before any code is written:

- `llm.bas` has no asynchronous form, and no pure split of request-building
  from sending; gProperties had to copy the wire format to get one.
- No YAML reader, so no frontmatter reader.
- `gpdf` cannot yet lay out a printed book.
- No EPUB or DOCX writer.
- `ui` has one window; editors for characters and settings are panes, not
  windows.

## 10. Stages

Each stage ends with a program that runs and `make test` passing. Tests drive
the window offscreen (`QT_QPA_PLATFORM=offscreen`) with `ui.invoke`, as the
`ui` cookbook does, and the model through the mock provider.

0. **Spikes.** Four small programs that answer the risky questions: a `ui`
   window opened and driven offscreen in a test; an asynchronous `http` call
   to Ollama answered while `ui.run()` holds the thread, with the window still
   repainting; `claude -p` run by `process.start` and read by a timer the
   same way; the frontmatter subset read and written back unchanged. Start
   `docs/findings.md`.
1. **Skeleton.** The window with its three panes. New and open a story
   folder, list its parts, edit a file in the `memo`, preview it, save it. No
   model.
2. **The story.** Read every kind of file into records; chapter status in the
   tree; checks for what is missing (a chapter with no beats, a chapter file
   no heading names, a beat naming an unknown character).
3. **Talking.** The chat tab and the Packet tab, over the asynchronous model
   paths: mock, Ollama and Claude Code.
4. **Build-out.** Draft a chapter from its beats, with the story's traits;
   keep the previous text; write its summary; the pattern check and the
   measured traits shown on the draft.
5. **The style library.** Study a source into measured and described traits;
   mix traits into a story's `style.md`; a starter set of public-domain
   excerpts.
6. **Critique and revise.** Critique items with boxes; revise with the ticked
   ones; compare and keep or discard.
7. **Compile.** Manuscript, PDF, EPUB.
8. **The core.** Move the shared parts into their library when the Hello Earth
   port begins.

## 11. Repository layout

```
README.md
Makefile                  make run, make test
docs/design.md            this document
docs/findings.md          the gBASIC findings log
src/scifi_writer.bas      the program and its window
src/*.bas                 libraries, all in this one directory
templates/                a blank file for every kind of story file
tests/                    test programs, fixtures, mock model answers
examples/stories/         a small demo story the tests use
```

Every library lives in `src/`, so every load names it by the same path. gBASIC
treats one file loaded by two spellings of its path as two libraries.

## 12. Decided questions

- **Importing the Python scifi-writer's `.scifi` projects:** not done
  (2026-12-01). Stories start here.
- **A story folder as a git repository:** yes, by default when git is
  installed, and optional (§3, Git). `.history/` stays: it works without
  git, and it holds what was never saved.
