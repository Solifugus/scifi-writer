# scifi-writer — notes for agents

A desktop application in gBASIC for building out one-off stories from a plot
the author designs. Read `docs/design.md` first; it is authoritative, and a
contradiction with it is reported to the author, never silently edited
either way.

## Standing rules

- **Before writing gBASIC**, read `~/development/gbasic/docs/ai/START-HERE.md`
  and follow it (RULES, then UNLEARN). Ask the binary before guessing:
  `gbasic --doc NAME`, then `gbasic --check FILE` until clean, then run. The
  binary outranks every page, including the agent docs.
- **Log findings as they happen**, in `docs/findings.md`, *before continuing*:
  gBASIC bugs, missing features, doc gaps and surprises, **and your own
  stumbles** (a wrong idiom, a document you trusted that was wrong, a question
  `gbasic --doc` could not answer). The stumbles are as wanted as the bugs;
  write them plainly. This log is how gBASIC gets better for AI programmers.
- **Never edit `~/development/gbasic`.** Findings reach it through that
  repository's own process.
- **Every library lives in `src/`**, loaded as `load NAME from "../src/NAME.bas"`
  from tests and spikes. One file loaded by two spellings of its path is two
  libraries.
- **Tests never touch the network or a model.** `make test` runs offscreen
  (`QT_QPA_PLATFORM=offscreen`) and compares each `tests/*.bas` with its
  `.out` byte for byte. Live checks belong in `make spikes`.
- **Every `.bas` file starts with**
  `' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception`
  and `' Copyright 2026 Matthew C. Tedder`.
- **Build skeleton first** (design §10): each stage a working program, thin
  everywhere, before any part is thick.

## gBASIC traps met here

- State a `ui` handler changes lives in one record's fields (`g.count = ...`);
  a plain assignment in a handler makes a local. A function given a record
  gets a copy: return the new value and let the owner assign it.
- `watch` goes inside `program`, and is declared before the thing it watches
  starts (`http.events` before `http.start`).
- `ui.stop()` does not stop timers: `timer.stop` every repeating timer or
  the program never exits.
- A `markdown` part is shown with `win.set(part, "text", t)`. The `memo` is
  the source of a file's text.
- `find` misses with `nothing`: test `!= nothing`. `len`, `find` and `mid`
  count characters, not bytes.
- `"\"` does not close: a backslash is `chr(92)`. `max` takes one array.
- `1 = true` is true: branch on `type(v) = "boolean"` where a value may be a
  number. Front matter values are text for this reason.
- A `window` declared in a library cannot be reached, so the window lives in
  `src/scifi_writer.bas` and is tested by its own `--self-test` (golden:
  `tests/app.out`). Put logic that needs no window in `src/story.bas` and
  friends.
- A `tree`'s subject is a plain variable (`rows`), never `g.rows`: replace
  its contents in place (`replace_rows`) and `win.refresh("parts")`.
- A dialog raised inside a handler stops the timers, so a self-test calls
  `ask_*` functions directly with a timer answering, never through
  `win.invoke` of a menu item. Errors go to the status bar, not a dialog.
- `to`, `load`, `error`, `on` and `new` are reserved (`from` is not);
  `copy(a, b)` copies a file. There is no `int`: `floor` (undocumented)
  truncates.
- `sort(xs)`, `unique(xs)` and `reverse(xs)` CHANGE `xs` as well as
  returning it (ruled to stay for 1.0, docs/compatibility_1_0.md §5.1), as
  `insert`/`remove` do. Use them on a value whose old order you do not need,
  or on a copy: `unique(sort(concat([], xs)))`.
- Renamed before 1.0, refused at run time (not by `--check`): `timer.stop`
  (was `cancel`), `delete_tree` (was `remove_tree`), and the caret and
  selection as properties: `win.read(part, "caret")`,
  `win.set(part, "selection", { line, column, line2, column2 })`.
- `tests/git_test.bas` needs git and a git identity. The self-test sets
  `git: no` so its output does not depend on git; `--live mock --git`
  drives the window's commits. Never commit to a story folder without its
  own `.git` (the demo sits inside this repository).
- Critique items are a `to edit` table whose boolean field is a check box
  (`items.changed` writes each tick through to `critiques/<chapter>.md`,
  which stays the record; a test ticks with `writer.cell(t, row, field,
  value)`). `use` is reserved.
- A draft streams into the editor with `writer.append`, which keeps the
  view; the `progress working` bar (under the editor: a status bar holds
  only `text` and `stretch`) counts its words against the chapter's length,
  or shows busy.
- A file shown that is not in the tree (a library traits file, an absolute
  path in `g.current`) leaves the tree's row as it was.
- The style library lives outside the repository (`SCIFI_STYLE`, default
  `<stories>/.style`); tests and `--live --study` use a temporary one.
  Passages there may be private: never copy them into the repository.
- A regex in a string literal doubles its backslashes: `"\\bdelve\\b"`.
  `try regex(p)` then `if error` catches a pattern that does not compile.
- Arrays join with `concat(a, b)`, never `+`; there are no `=>` lambdas.
- `upper`/`lower` fold ASCII only, so name checks treat only A-Z as capitals.
- The Claude Code child is started with `env: { ANTHROPIC_API_KEY: nothing }`;
  a key in the environment overrides the subscription login. The story goes
  in `--system-prompt-file` and the question on stdin (128 KiB per argument).
- A field a JSON line may lack is read with `default(msg["x"], false) = true`:
  comparing `unknown` gives `unknown`, and an `unknown` condition raises.
- One pump timer (`timer.every(0.05)` in main) advances a running request
  and, in the self-test, answers dialogs. `ui.answer` raises when no dialog
  is open, so dialogs set `g.asking`. A test waits for a request with
  `wait until not g.talk.busy for 10 seconds`.
- `src/model.bas` and `src/packet.bas` are pure: the program does every
  `http.start` and `process.start`, so both are tested with canned bytes
  (`tests/talk_test.bas`). `--live ollama|claude-code` runs one real chat.

## Commands

    make run       the application (make run STORY=~/stories/x)
    make test      golden tests, offscreen, no network
    make check     gbasic --check on every program
    make spikes    live: the Ollama box, the Claude subscription, the Whatif canon
