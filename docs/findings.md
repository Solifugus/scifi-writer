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
