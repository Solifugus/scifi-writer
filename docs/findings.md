# Findings — what building scifi-writer in gBASIC cost

Append-only. When writing this application in gBASIC (a human, Claude Code, or
Codex) hits a surprise, a limitation, a bug or a missing feature, or when an AI
agent stumbles (writes the wrong idiom, trusts a wrong document, gets no
answer from `gbasic --doc`), add an entry here **before continuing**. Newest at
the bottom. When something is later fixed, add a `Status:` line; do not
rewrite the entry.

Findings reach `~/development/gbasic` through that repository's own process;
this repository never edits it. Design context: [design.md](design.md) §9.

## Entry template

```
## <YYYY-MM-DD> — [human|CC|Codex] — while: <what you were doing>
- **Type:** language-surprise | bug | missing-feature | perf | doc-gap | agent-stumble
- **Severity:** low | medium | high
- **What:** <what actually happened, with a minimal snippet if useful>
- **Workaround:** <what you did instead, or "resolved in <commit>">
```

---

## 2026-11-28 — CC — while: designing, before any code
- **Type:** missing-feature
- **Severity:** high
- **What:** `stdlib/llm.bas` sends over `webclient`, which blocks; under
  `ui.run()` a blocked call freezes the window for the length of a model
  request. `llm.with_transport` cannot help, because a transport must return
  the response synchronously. gProperties met the same wall in a request
  handler and copied llm.bas's request-building into its own
  `src/llmwire.bas` to send over async `http`. This would be the second copy.
- **Workaround:** planned: the same arrangement as gProperties. Asked for: a
  pure request/response split exported by `llm.bas`, or an asynchronous send.

## 2026-11-28 — CC — while: designing, before any code
- **Type:** missing-feature
- **Severity:** medium
- **What:** no YAML reader in gBASIC, so Markdown frontmatter (the format
  Whatif already uses for its canon) has no reader.
- **Workaround:** planned: a parser for a declared subset, refusing anything
  outside it by line number.

## 2026-11-28 — CC — while: designing, before any code
- **Type:** missing-feature
- **Severity:** medium
- **What:** `gpdf` has no book layout: mirrored margins, running heads,
  hyphenation, justification. gBASIC's own book series is typeset with Python,
  HTML/CSS and Pandoc (`~/development/gbasic-books/tools/`), not with gBASIC.
  No EPUB or DOCX writer either, and no token streaming in `webclient`/`http`.
- **Workaround:** planned: a plain `gpdf` draft PDF, an EPUB built with `zip`,
  no DOCX, a whole-answer model call with a running indicator.
- **Status (same day):** the streaming half of this entry was wrong; see the
  agent-stumble entry below. `http` streams.

## 2026-11-28 — CC — while: checking `process.start` for the `claude-code` provider
- **Type:** doc-gap
- **Severity:** low
- **What:** docs/reference.md's Process Module section documents an `env`
  option ("merged over the inherited environment ... `nothing` to unset it")
  and, about eighty lines later, says "Environment is inherited from the
  interpreter (no per-call environment override in this version)." One of
  the two is stale. An agent reading the second stops looking.
- **Workaround:** planned: trust the `env` option and prove it in the stage 0
  spike that runs `claude` with `env: { ANTHROPIC_API_KEY: nothing }`.
- **Status (same day):** the `env` option works; `spikes/claude_stream.bas`
  unsets the key with it. The "no per-call environment override" sentence is
  the stale one.

## 2026-11-28 — CC — while: writing spike B (Ollama streaming)
- **Type:** agent-stumble
- **Severity:** medium
- **What:** I wrote into the design and into the first entry of this log that
  `webclient` and `http` "give a whole answer", so model output could not
  stream. `http` delivers `data` events as bytes arrive (docs/reference.md,
  HTTP Module), and Ollama's NDJSON streams through it: 125 chunks in
  `spikes/ollama_stream.bas`. I had generalised from `llm.bas`'s design note
  ("Token streaming ... depends on `webclient` streaming support") to the
  `http` module without reading the `http` section.
- **Workaround:** corrected design §6. Lesson for agents: `llm_design.md`
  speaks for `llm.bas` only; read the transport's own section.

## 2026-11-28 — CC — while: checking `llm.ask` before relying on it
- **Type:** doc-gap
- **Severity:** high
- **What:** docs/ai/COOKBOOK.md (the agent-facing idioms) says
  "`llm.ask(m, prompt)` returns `{ok, text, message}` — failure is a VALUE".
  The binary says `llm.ask(m, system, prompt)` returning "the assistant's
  text (a string, or unknown on an empty completion)" (`gbasic --doc
  llm.ask`; stdlib/llm.bas:1037), as llm_design.md §3 does. An agent following
  the cookbook passes two arguments and reads `.ok` off a string.
- **Workaround:** none needed here (scifi-writer does not call `llm.ask`);
  reported so the cookbook line is corrected.

## 2026-11-28 — CC — while: writing spike A (the window)
- **Type:** doc-gap
- **Severity:** medium
- **What:** two things about the `markdown` part. (1) `win.write("preview",
  text)` raises "a `markdown` has no `text` option", while
  `win.set("preview", "text", text)` works; the message names the very option
  that `set` accepts, and `write` is the verb every other text part takes.
  (2) The reference says `text` on a markdown part is "the markdown written",
  but it reads back Qt's re-serialisation: `* * *` comes back as `- - -`, a
  blank line after it is dropped, and two newlines are added at the end.
- **Workaround:** `set(..., "text", ...)` to show; never read source back
  from the preview (the `memo` is the source).

## 2026-11-28 — CC — while: writing the frontmatter reader
- **Type:** doc-gap
- **Severity:** medium
- **What:** docs/ai/UNLEARN.md says strings are "length-counts-bytes", but
  `len("a—b: c")` is 6 (codepoints; the bytes are 8), and `find` and `mid` count
  codepoints too, so the three agree. An agent believing UNLEARN would write
  byte arithmetic that is wrong on any non-ASCII text. Separately,
  `gbasic --doc find` says "`-1` / `nothing` when absent" where RULES.md #12
  says "never `-1`".
- **Workaround:** measured before writing slicing code; used `!= nothing`.

## 2026-11-28 — CC — while: writing the frontmatter reader
- **Type:** agent-stumble
- **Severity:** low
- **What:** wrote `"\"` for a backslash (and `"\\"`, `"\" + chr(34)`), from C
  and Python habit; in gBASIC `\` escapes the quote, so the literal never
  closes. `gbasic --check` reported "syntax error, unexpected string,
  expecting `then`" at line 276, three lines below the cause (273), which sent
  me to the wrong line first. Also called `max(1, n)`; gBASIC's `max` takes
  one array (`max([1, n])`). That one's message was clear.
- **Workaround:** `chr(92)`. A lexer hint on a string that swallows the rest
  of its line ("a backslash escapes the next character; for a backslash write
  ...") would have pointed at the cause.

## 2026-11-28 — CC — while: writing spike A (the window)
- **Type:** language-surprise
- **Severity:** low
- **What:** a raise inside an `on <part>.pressed` handler (fired by
  `win.invoke`) printed its runtime error and the program carried on, where a
  raise in a `watch` body stops the program (UNLEARN). Not checked whether the
  `ui` reference documents this. Separately, every offscreen run prints "This
  plugin does not support propagateSizeHints()" on stderr (Qt's offscreen
  platform), which a test runner has to filter or ignore.
- **Workaround:** none needed; tests/run.sh discards stderr.

## 2026-11-28 — CC — while: starting stage 1 (the skeleton window)
- **Type:** bug
- **Severity:** medium
- **What:** a `window` block inside a `library ... end library` passes
  `gbasic --check` cleanly, but nothing can reach it at run time: inside the
  library `ui.open(win)` raises "undefined variable: win", and from the
  loader both `ui.open(w.win)` and `w.win.invoke(...)` raise "library 'w' has
  no function 'win'". So a window and its handlers cannot be put in a
  library, which is what would let a test program load the application's
  window and drive it. Neither the reference nor the ui cookbook says whether
  a library may declare a window; --check should refuse it if it may not.
- **Workaround:** the window stays in the program file, and the program has a
  `--self-test` mode that drives it (the cookbook's "check idiom"); the golden
  test runs that mode.

## 2026-11-28 — CC — while: building the stage 1 window
- **Type:** language-surprise
- **Severity:** low
- **What:** a `tree` or `table` subject must be a plain variable:
  `tree parts to show g.rows` is a parse error ("unexpected `.`"). Since a
  handler cannot rebind `main`'s variables, replacing the whole list (opening
  another story) means emptying it in place with `remove` in a loop and
  refilling it with `append`, then `win.refresh`. It works, but a
  `clear(array)` or a subject that may be a record field would say it
  directly; the cookbook only shows a list growing.
- **Workaround:** `replace_rows` in src/scifi_writer.bas.

## 2026-11-28 — CC — while: building the stage 1 window
- **Type:** doc-gap
- **Severity:** low
- **What:** `copy(from, to)` copies a file and works, but `gbasic --doc copy`
  says "a builtin the reference does not describe yet". I found it only
  because the reference mentions it in passing under `file_mtime`. There is
  no `copy_tree`; copying a folder is a loop over `files(d, "**/*")`.
- **Workaround:** `copy_tree` helper in the program.

## 2026-11-28 — CC — while: building the stage 1 window
- **Type:** agent-stumble
- **Severity:** low
- **What:** named a function's parameters `(from, to)`; `to` is reserved.
  `--check` said so plainly ("'to' is a reserved word and cannot be used as a
  name"), which is the kind of message that costs nothing.
- **Workaround:** `(source, target)`.

## 2026-11-28 — CC — while: checking the stage 1 window by eye
- **Type:** missing-feature
- **Severity:** low
- **What:** there is no verb that saves a window's image (`ui.render_svg`
  draws SVG only). An agent checking a layout it cannot see has to start the
  program on the real display and capture the screen with the desktop's own
  tool (spectacle here), which needs a display, a sleep and a guess at
  timing. `win.grab(file)` (QWidget::grab, which works offscreen) would let
  a self-test or an agent look at what it built.
- **Workaround:** `spectacle -b -n -a -o shot.png` while the program runs.

## 2026-11-28 — CC — while: checking plot beats for unknown names
- **Type:** missing-feature
- **Severity:** low
- **What:** `upper` and `lower` fold ASCII only (documented: "ASCII case
  folding"), so `lower("É")` is `"É"` and there is no way to ask whether a
  character is an upper-case letter outside A-Z. Fiction is full of names
  like Émile, Øyvind, Łucja; a check for "a capitalised word that is no known
  character" misses every one of them. A Unicode-aware `is_upper`/`is_letter`
  (or folding) would close it.
- **Workaround:** the check treats only A-Z as capitals and says so.

## 2026-11-28 — CC — while: writing stage 2 (the story read into records)
- **Type:** agent-stumble
- **Severity:** low
- **What:** three habits from other languages in one sitting, each caught
  with a clear message: a library function named `load` (reserved: "'load'
  is a reserved word and cannot be used as a name"); `a + b` to join two
  arrays (runtime: "'+' expected number but got array"; the word is
  `concat(a, b)`); and `filter(xs, r => r.on)` (parse error at `>`: there is
  no arrow lambda). The `+` one surfaces only at run time, on the first call
  that reaches it; `--check` passed the file. Also called `compare(a, b)`
  for strings expecting -1/0/1; gBASIC's `compare` takes an operator
  (`compare(a, "<", b)`), and plain `<` already orders text.
- **Workaround:** `concat`, a loop, plain `<`. RULES.md or UNLEARN could
  list `concat` beside "no `+` on arrays".

## 2026-11-28 — CC — while: estimating a packet's tokens (stage 3)
- **Type:** agent-stumble
- **Severity:** low
- **What:** wrote `int(x)` to truncate, as in BASIC and Python. There is no
  `int`; `--check` passed the file and the call failed at run time
  ("undefined function: int"). `floor` exists and works, but
  `gbasic --doc floor` answers "no entry for floor (a builtin the reference
  does not describe yet)", so the binary knows the name and the docs do not.
  A `--check` that resolved call names against builtins and loaded
  libraries would catch this class (and `+` on arrays is the same story at
  the type level).
- **Workaround:** `floor((chars + 3) / 4)`.

## 2026-11-28 — CC — while: sorting chapters by number (stage 3)
- **Type:** doc-gap
- **Severity:** low
- **What:** `insert(array, index, value)` changes the array it is given *and*
  returns it, while a function written in gBASIC gets a copy of what it is
  passed. `gbasic --doc insert` gives the signature only, so whether to write
  `insert(out, i, x)` or `out = insert(out, i, x)` takes an experiment. Both
  work.
- **Workaround:** `out = insert(out, at, c)`, which reads right either way.

## 2026-11-28 — CC — while: writing the model and talking code (stage 3)
- **Type:** agent-stumble
- **Severity:** low
- **What:** two more reserved words used as names, each refused at parse
  time with a clear message: `error = ""` ("'error' is a reserved word")
  and `on = []` ("'on' is a reserved word"). With `to` and `load` from
  earlier stages, that is four ordinary English words an agent reaches for
  as variable names. A list of reserved words in `--doc` (there is no
  `gbasic --doc reserved`) would let an agent check before writing.
- **Workaround:** `failed`, `ticked`.

## 2026-11-28 — CC — while: reading Ollama's stream (stage 3)
- **Type:** agent-stumble
- **Severity:** medium
- **What:** `if msg["done"] = true then` raises "unknown cannot be used as a
  condition" when the line has no `done` field, as Ollama's error line
  (`{"error": "..."}`) does not. Comparing an unknown gives unknown, and an
  unknown condition raises. Correct by the language's rules, but the stage 0
  spike carried this line for a day without meeting a line that lacked the
  field, so the trap is latent until a model is missing. The same shape
  waited in the Claude Code reader (`msg["is_error"] = true`).
- **Workaround:** `default(msg["done"], false) = true`. A test that feeds an
  error line through each reader now covers both.

## 2026-11-28 — CC — while: one pump timer for the window (stage 3)
- **Type:** missing-feature
- **Severity:** low
- **What:** the program has one repeating timer that advances a running
  request and, in the self-test, answers dialogs with `ui.answer`. Before
  stage 3 its ticks only arrived during a dialog; with `wait until` they
  arrive all the time, and `ui.answer` raises "no dialog is open". Nothing
  says whether a dialog is open (`ui.asking()` or similar), so the program
  sets a flag of its own around each `choose_*` call.
- **Workaround:** `g.asking`, set and cleared around each dialog.

## 2026-11-28 — CC — while: the self-test of the Chat tab (stage 3)
- **Type:** language-surprise (a good one)
- **Severity:** low
- **What:** `wait until not g.talk.busy for 10 seconds`, inside a function the
  program calls, runs the event loop with every watch of the program still
  live, so a test can start an asynchronous request, wait for it, and read
  the window afterwards, without `ui.run()`. This made a deterministic test
  of streaming (mock provider, pump timer, Stop halfway) take a dozen lines.
  Worth a recipe in the ui cookbook: it is not mentioned there.
- **Workaround:** none needed.

## 2026-11-28 — CC — while: counting repeated words and phrases (stage 4)
- **Type:** bug (or an undocumented surprise)
- **Severity:** high
- **What:** `unique(xs)` and `reverse(xs)` change the array they are given,
  as well as returning the result, when `xs` is a variable in the caller's
  frame:
  ```basic
  items = ["a", "a", "b"]
  u = unique(items)      ' items is now ["a", "b"]
  r = reverse(items)     ' items is now ["b", "a"]
  ```
  `sort(xs)` does not. A word-frequency count written the obvious way,
  `for each w in unique(words)` then counting `w` in `words`, counts every
  word once, silently: the "repeated words" measure reported "none" on every
  draft until a phrase test with known repeats caught it. Nothing in
  `gbasic --doc unique` (`reverse(array) / unique(array) / sort(array
  [, options])`, one line for all three) says two of the three mutate. With
  `insert`/`remove` (which do, by design), the rule an agent has to learn is
  per-function, and the language's own rule (a function gets a copy) points
  the other way.
- **Workaround:** `unique(sort(words))`: the temporary from `sort` is what
  gets changed.

## 2026-11-28 — CC — while: writing stage 4
- **Type:** agent-stumble
- **Severity:** low
- **What:** `new` is reserved too ("'new' is a reserved word"), joining `to`,
  `load`, `error` and `on`. And regular expressions in string literals need
  `\\s`, `\\b`, `\\x{80}`: a single backslash before a letter is kept but
  warned about by `--check` (GB_DIAG_STRING_LITERAL), which is how I found
  out; the warning text says exactly what to write.
- **Workaround:** renamed; doubled the backslashes.

## 2026-11-28 — CC — while: opening a library file in the editor (stage 5)
- **Type:** missing-feature / doc-gap
- **Severity:** low
- **What:** a `tree` cannot be left with no row chosen. `win.select("parts",
  unknown)` raises "ui.select: that tree has no such row" (and -1 the same),
  although the reference says of `win.select(table, row)` that "`unknown`
  chooses nothing". So when the editor shows a file that is not in the tree
  (an author's traits file from the style library), the tree goes on
  highlighting the chapter it showed before.
- **Workaround:** leave the tree's row; Save does not reselect it for a
  library file, since choosing the row would switch the editor back.

## 2026-11-28 — CC — while: writing the style library (stage 5)
- **Type:** language-surprise (a good one)
- **Severity:** low
- **What:** `--check` noted that a library function named `compare` shadows
  the built-in inside the library only ("unqualified calls use this
  function, outside it they use the built-in"). Exactly the kind of quiet
  trap an agent walks into; reported before it could bite.
- **Workaround:** renamed it `against`.

## 2026-11-28 — CC — while: a checklist of critique items (stage 6)
- **Type:** missing-feature
- **Severity:** medium
- **What:** a `table ... to edit rows` with a boolean field draws check boxes,
  but a program cannot use them as a checklist: `win.cell` reads a tick
  back as the text `"false"` (type lost), `win.subject` refuses a table
  ("has no form bound"), a table has no `changed` event (refused by name),
  and nothing sets a cell from the program, so a self-test cannot tick one.
  Also `field use(...)` is a parse error: `use` is reserved.
- **Workaround:** the checklist is a Markdown file (`critiques/<chapter>.md`,
  `- [ ] **Name**: text`), shown in a `to show` table with a ✓ column; a
  button (or a double-click, `activated`) flips the chosen item in the file.
  Files are the truth anyway, and the author can tick them in any editor.

## 2026-11-28 — CC — while: setting the book as a PDF (stage 7)
- **Type:** missing-feature
- **Severity:** medium
- **What:** `gpdf.paragraph` draws a paragraph in one font, ragged right, so
  a word in italics inside a line, a first-line indent, and justification
  all need the caller to measure and place words itself; `number_pages`
  numbers every page (a book leaves the title page and chapter openings
  unnumbered); there are no running heads and no mirrored margins; and
  nothing hyphenates. None of it was hard on top of `text_width` and
  `text_at` (about 150 lines in `src/book.bas`, and fast: 2,000 words set
  in 0.1 s), but every book-shaped program will write the same 150 lines.
  A `gpdf.flow(doc, runs, options)` taking styled runs with `indent`,
  `align: "justify"`, and a page hook for heads and numbers would cover it.
  Hyphenation is the remaining gap: a justified line without it can run
  loose.
- **Workaround:** the layout lives in `src/book.bas` (`_set`, `_next_page`).

## 2026-11-28 — CC — while: the EPUB (stage 7)
- **Type:** doc-gap
- **Severity:** low
- **What:** `gbasic --doc zip` answers "no entry for zip"; the module is
  documented in the reference (under CSV, "The members of a ZIP file") and
  `zip.write` is exactly what an EPUB needs (members in order, identical
  bytes for identical members; `mimetype` is stored because it does not
  shrink, which is what EPUB requires). Also `sha256(s)` answers the raw
  digest bytes, not hex; the doc line ("message digests") does not say
  which, and an identifier built from it came out as binary until wrapped in
  `hex_encode`.
- **Workaround:** found it by grepping the reference; `hex_encode(sha256(..))`.

## 2026-11-28 — CC — while: writing src/book.bas (stage 7)
- **Type:** agent-stumble
- **Severity:** low
- **What:** four habits from other languages, each caught clearly:
  `n % 16` ("'%' is not an operator; the remainder is mod(a, b)"); a
  `return` whose expression continues over several lines ending in `+`
  ("unexpected end of line": wrap it in parentheses, as a `print` would be);
  `continue` in a loop (no such statement; restructured as `if/else`); and
  `hex(n)` (no such function; wrote one with `mod`).
- **Workaround:** as said.

## 2026-12-01 — human + CC — while: drafting a real story (Elliptic Moon)
- **Type:** missing-feature
- **Severity:** medium
- **What:** a draft streams into a `memo` by `win.write`ing the whole text
  again with each piece, and each write puts the view back at the top: the
  author could not see the text arrive below the fold, and a scroll down was
  undone by the next piece. There is no append verb for a `memo`, and nothing
  that says "keep the view where it is". Separately, there is no busy or
  progress widget, so a two-minute request had nothing on screen that moved
  except the seconds in the status bar, which the author did not notice. (A
  progress bar is under development in gBASIC, the author says.)
- **Workaround:** `win.scrolled` before the write and `win.scroll_to` after:
  follow the end while the author has not scrolled, stay where they put the
  view when they have, follow again when they come back to the end (tested
  offscreen at 2,000 words). The line above the editor shows a turning mark,
  the words so far and the seconds; to be replaced by the progress bar when
  it lands. Asked for: `win.append(part, text)` that keeps the view, or a
  `follow` property on a memo.

## 2026-12-06 — CC — while: bringing scifi-writer up to the 1.0 renames
- **Type:** missing-feature (before 1.0)
- **Severity:** medium
- **What:** of the renames this project met, `--check` reports one
  (`remove_tree` -> `delete_tree`, with a clear message naming the new
  word) and passes the rest: `timer.cancel` (now `timer.stop`), and
  `win.caret`, `win.caret_to`, `win.selection`, `win.select_text` (now the
  `caret` and `selection` properties). Each is refused only when the line
  runs, with an equally clear message, so a program that passes `--check`
  can still fail the first time a dialog, a timer's end or a checks row is
  reached. After 1.0, when renames give way to deprecations, the same gap
  would hide them too. Measured with a five-line program: `--check` exit 0;
  running it, "timer.cancel is now timer.stop (renamed before 1.0)".
- **Workaround:** grepped for every old name in the compatibility list and
  ran every golden test and live path. Asked for: `--check` to know module
  verbs and window methods the way it knows builtins.

## 2026-12-06 — CC — while: the same
- **Type:** language-surprise (a good one)
- **Severity:** low
- **What:** the 1.0 sweep read this log (docs/compatibility_1_0.md §5.1)
  and fixed or ruled on most of it: the tree accepting `unknown`, the
  `markdown` part's read-back (the window spike now records that `text`
  reads back as written), `--doc` entries for `copy`, `floor`, `zip`,
  `insert` and `--doc reserved`, a raise in a handler setting the exit
  status, and new parts this project asked for (memo append, a progress
  bar, a checklist). Bringing the project up to date took nine renamed
  calls and one golden.
- **Workaround:** none needed.

## 2026-12-06 — CC — while: taking up the parts 1.0 built from this log
- **Type:** language-surprise (a good one), with one small gap
- **Severity:** low
- **What:** three workarounds went: `win.append` replaces the
  scrolled/scroll_to following (it keeps the view itself: follows the end,
  stays where a reader scrolled, follows again at the end; measured
  offscreen over a 2,000-word stream); `progress working( max: n )` replaces
  the turning mark (words against the chapter's length, busy for a chat);
  and a `to edit` table's boolean field is now a real check box, read back
  as a boolean, with a `changed` event and `writer.cell(t, row, field,
  value)` to tick one from a test, so the Tick button went. The gap: a
  `status` bar refuses a `progress` ("holds `text` and `stretch`"), where
  a status bar is the usual home of one (Qt's QStatusBar takes any widget).
- **Workaround:** the bar sits in the row under the editor.
