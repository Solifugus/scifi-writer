' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' model -- the three ways a request reaches a model (design §6), as pure
' parts: settings, the request to start, and the reading of what streams
' back. Nothing here sends or waits. The program starts the request with
' `http.start` or `process.start` and feeds what arrives to the `take_*`
' functions, so the window never blocks and every part here can be tested
' with canned bytes.
'
'   ollama       Ollama's /api/chat, streamed as one JSON object per line
'   claude-code  the author's Claude subscription, through `claude -p`
'                with stream-json; the story goes in a system-prompt file
'                and the question on stdin, so neither meets the 128 KiB
'                limit Linux puts on one argument
'   mock         answers from files, or describes what it was sent
'
' Keys and logins are never read here: Ollama needs none, and Claude Code
' keeps its own login.

library model

    load frontmatter from "frontmatter.bas"

    function defaults()
        return { provider: "ollama",
                 ollama_url: "http://localhost:11434", ollama_model: "mistral-nemo",
                 ollama_context: 8192,
                 claude_model: "", claude_context: 200000,
                 mock_answers: "", mock_context: 8192,
                 reply_tokens: 1024, git: "yes", problem: "" }
    end function

    ' The settings: the defaults, then the front matter of `path` (the
    ' settings file, design §6) where it exists, then the environment.
    ' A file that does not read is reported in `problem`, never fatal.
    function settings(path)
        cfg = defaults()
        if path != "" and exists(path) then
            doc = frontmatter.parse(read(path))
            if doc.ok then
                f = frontmatter.fields(doc)
                for each k in keys(f)
                    if has(cfg, k) and k != "problem" and type(f[k]) = "string" and trim(f[k]) != "" then
                        cfg[k] = trim(f[k])
                    end if
                end for
            else
                cfg.problem = file_name(path) + " line " + string(doc.line) + ": " + doc.error
            end if
        end if
        for each pair in [["SCIFI_PROVIDER", "provider"], ["SCIFI_OLLAMA_URL", "ollama_url"],
                          ["SCIFI_OLLAMA_MODEL", "ollama_model"], ["SCIFI_CLAUDE_MODEL", "claude_model"]]
            v = env(pair[0])
            if not is_unknown(v) and v != "" then
                cfg[pair[1]] = v
            end if
        end for
        for each k in ["ollama_context", "claude_context", "mock_context", "reply_tokens"]
            cfg[k] = _whole(cfg[k], defaults()[k])
        end for
        if not contains(providers(), cfg.provider) then
            cfg.problem = "unknown provider " + chr(34) + cfg.provider + chr(34) + "; using ollama"
            cfg.provider = "ollama"
        end if
        return cfg
    end function

    function providers()
        return ["ollama", "claude-code", "mock"]
    end function

    ' What the status bar calls it: "Ollama · mistral-nemo".
    function label(cfg)
        if cfg.provider = "ollama" then
            return "Ollama · " + cfg.ollama_model
        else if cfg.provider = "claude-code" then
            return "Claude Code" + ("" if cfg.claude_model = "" else " · " + cfg.claude_model)
        end if
        return "Mock"
    end function

    ' The model's context window, and what a packet may use of it.
    function context(cfg)
        if cfg.provider = "ollama" then
            return cfg.ollama_context
        else if cfg.provider = "claude-code" then
            return cfg.claude_context
        end if
        return cfg.mock_context
    end function

    function budget(cfg)
        return context(cfg) - cfg.reply_tokens
    end function

    ' ------------------------------------------------------------ ollama

    ' The record for `http.start`. `num_ctx` is sent because Ollama's own
    ' default window is far smaller than a story.
    function ollama_request(cfg, p)
        messages = [{ role: "system", content: p.system }]
        for each m in p.messages
            messages = append(messages, m)
        end for
        body = json_encode({ model: cfg.ollama_model, stream: true, messages: messages,
                             options: { num_ctx: cfg.ollama_context,
                                        num_predict: (p.reply if p.reply > 0 else cfg.reply_tokens) } })
        return { url: _trim_slash(cfg.ollama_url) + "/api/chat", method: "POST",
                 headers: { "Content-Type": "application/json" },
                 body: body, timeout: 900 }
    end function

    ' Split complete lines off a buffer of Ollama's NDJSON. Returns
    ' { rest, pieces, done, error }: the unfinished tail, the text the
    ' complete lines carried, whether the answer is finished, and the
    ' error Ollama sent, if any ("" when none).
    function ollama_take(buf)
        pieces = []
        done = false
        failed = ""
        nl = find(buf, chr(10))
        while nl != nothing
            line = trim(mid(buf, 0, nl))
            buf = mid(buf, nl + 1, len(buf) - nl - 1)
            if starts_with(line, "{") then
                msg = json_decode(line)
                if not is_unknown(msg["error"]) then
                    failed = string(msg["error"])
                end if
                content = msg["message"]
                if not is_unknown(content) and not is_unknown(content["content"]) then
                    pieces = append(pieces, content.content)
                end if
                if default(msg["done"], false) = true then
                    done = true
                end if
            end if
            nl = find(buf, chr(10))
        end while
        return { rest: buf, pieces: pieces, done: done, error: failed }
    end function

    ' ------------------------------------------------------------ claude code

    ' The arguments for `claude`, with the system prompt in a file. They make
    ' it a plain completion: no tools, no MCP servers, no settings, no
    ' session kept, and no Claude Code system prompt.
    function claude_args(cfg, system_file)
        args = ["-p", "--system-prompt-file", system_file, "--tools", "",
                "--strict-mcp-config", "--setting-sources", "",
                "--no-session-persistence", "--output-format", "stream-json",
                "--verbose", "--include-partial-messages"]
        if cfg.claude_model != "" then
            args = concat(args, ["--model", cfg.claude_model])
        end if
        return args
    end function

    ' What goes on stdin: `claude -p` takes one prompt, so the conversation
    ' so far is written out ahead of the new question.
    function claude_prompt(p)
        nl = chr(10)
        last = p.messages[count(p.messages) - 1].content
        if count(p.messages) = 1 then
            return last
        end if
        out = "The conversation so far:" + nl
        for i = 0 to count(p.messages) - 2
            m = p.messages[i]
            out = out + nl + ("Author: " if m.role = "user" else "You: ") + m.content + nl
        end for
        return out + nl + "The author now says:" + nl + nl + last
    end function

    ' Split complete lines off a buffer of Claude Code's stream-json. Returns
    ' { rest, pieces, result, is_error }: the unfinished tail, the text
    ' deltas, and the final result's text (`unknown` until it comes).
    function claude_take(buf)
        pieces = []
        result = unknown
        is_error = false
        nl = find(buf, chr(10))
        while nl != nothing
            line = trim(mid(buf, 0, nl))
            buf = mid(buf, nl + 1, len(buf) - nl - 1)
            if starts_with(line, "{") then
                msg = json_decode(line)
                if msg["type"] = "stream_event" then
                    ev = msg.event
                    if ev["type"] = "content_block_delta" and ev.delta["type"] = "text_delta" then
                        pieces = append(pieces, ev.delta.text)
                    end if
                else if msg["type"] = "result" then
                    result = string(default(msg["result"], ""))
                    is_error = default(msg["is_error"], false) = true
                end if
            end if
            nl = find(buf, chr(10))
        end while
        return { rest: buf, pieces: pieces, result: result, is_error: is_error }
    end function

    ' ------------------------------------------------------------ mock

    ' The mock's answer: `<mock_answers>/<kind>.md` when there is one, else
    ' a description of the packet, which is enough to see it arrive.
    function mock_answer(cfg, p)
        if cfg.mock_answers != "" then
            file = join_path(cfg.mock_answers, p.kind + ".md")
            if exists(file) then
                return trim(read(file))
            end if
        end if
        names = []
        for each part in p.parts
            names = append(names, part.part)
        end for
        question = p.messages[count(p.messages) - 1].content
        return "This is the mock model, which answers without reading. You asked: “" + trim(question) + "” The packet held " + string(count(p.parts)) + " parts, about " + string(p.tokens) + " tokens: " + join(names, ", ") + "."
    end function

    ' An answer as the pieces a stream would deliver: a word at a time.
    function mock_pieces(text)
        words = split(text, " ")
        pieces = []
        for i = 0 to count(words) - 1
            pieces = append(pieces, words[i] + ("" if i = count(words) - 1 else " "))
        end for
        return pieces
    end function

    ' ------------------------------------------------------------ helpers

    function _whole(v, fallback)
        if type(v) = "number" then
            return v
        end if
        t = trim(string(v))
        if t = "" then
            return fallback
        end if
        for i = 0 to len(t) - 1
            c = code(mid(t, i, 1))
            if c < 48 or c > 57 then
                return fallback
            end if
        end for
        return number(t)
    end function

    function _trim_slash(url)
        while ends_with(url, "/")
            url = mid(url, 0, len(url) - 1)
        end while
        return url
    end function

end library
