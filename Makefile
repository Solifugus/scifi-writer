# SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception

.PHONY: test check spikes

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
	gbasic spikes/frontmatter_canon.bas
