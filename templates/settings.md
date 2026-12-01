---
# scifi-writer's settings. Copy to ~/.config/scifi-writer/settings.md
# (or point SCIFI_SETTINGS at a copy). Blank values keep the defaults.
provider: ollama              # ollama | claude-code | mock
ollama_url: http://localhost:11434
ollama_model: mistral-nemo
ollama_context: 8192          # tokens; sent to Ollama as num_ctx
claude_model:                 # blank: Claude Code's own default (or sonnet, opus...)
claude_context: 200000
reply_tokens: 1024            # room kept for the answer
mock_answers:                 # a folder of <kind>.md answers for the mock
git: yes                      # a new story is a git repository, when git is installed
---

No key or login is kept here, or anywhere in scifi-writer: Ollama needs
none, and Claude Code keeps its own.
