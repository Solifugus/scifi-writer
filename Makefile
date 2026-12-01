# SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception

.PHONY: run test check spikes drafts studies revisions

# The application. A story folder may follow: make run STORY=~/stories/x
run:
	gbasic src/scifi_writer.bas $(STORY)

# Golden tests: offscreen, no network, no model.
test: check
	tests/run.sh

# Every program parses and loads cleanly.
check:
	@for f in src/*.bas tests/*.bas spikes/*.bas; do gbasic --check "$$f" || exit 1; done

# The live spikes: they reach the Ollama box and the Claude subscription,
# so they are never part of `make test`.
spikes:
	QT_QPA_PLATFORM=offscreen gbasic spikes/ollama_stream.bas
	QT_QPA_PLATFORM=offscreen gbasic spikes/claude_stream.bas
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live claude-code
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live mock --compile
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live mock --git
	gbasic spikes/frontmatter_canon.bas

# Chapter 2 of the demo story drafted live by each model, with its critique,
# for comparing their prose. Minutes, not seconds.
drafts:
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama --draft
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live claude-code --draft

# H. G. Wells's starter passages studied live by each model, in a library of
# their own: the traits each model names, for comparing them.
studies:
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama --study
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live claude-code --study

# The fixture draft of chapter 2 critiqued, its first three points ticked,
# and revised, live by each model: the points and the changes, compared.
revisions:
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama --revise
	QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live claude-code --revise
