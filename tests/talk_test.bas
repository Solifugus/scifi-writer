' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Talking, without a model: what a chat packet holds with and without a
' chapter in view, how it is cut back to fit, the settings, and the reading
' of each provider's stream from canned bytes split at awkward places.

load story from "../src/story.bas"
load packet from "../src/packet.bas"
load model from "../src/model.bas"

function show(p)
    print "  size: " + packet.size_line(p)
    for each part in p.parts
        print "  " + part.part + " · " + part.how + " · " + string(part.chars)
    end for
    for each c in p.cut
        print "  cut: " + c
    end for
    return nothing
end function

' Feed a stream to a take function in pieces of `n` bytes, as a slow
' network would deliver it.
function feed_ollama(text, n)
    buf = ""
    got = []
    done = false
    failed = ""
    at = 0
    while at < len(text)
        r = model.ollama_take(buf + mid(text, at, n))
        buf = r.rest
        got = concat(got, r.pieces)
        done = done or r.done
        failed = r.error if r.error != "" else failed
        at = at + n
    end while
    return { text: join(got, ""), pieces: count(got), done: done, error: failed, rest: buf }
end function

function feed_claude(text, n)
    buf = ""
    got = []
    result = unknown
    is_error = false
    at = 0
    while at < len(text)
        r = model.claude_take(buf + mid(text, at, n))
        buf = r.rest
        got = concat(got, r.pieces)
        if not is_unknown(r.result) then
            result = r.result
            is_error = r.is_error
        end if
        at = at + n
    end while
    return { text: join(got, ""), pieces: count(got), result: result, is_error: is_error }
end function

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    demo = story.read_story(join_path(here, "../examples/stories/the-signal"))
    long = story.read_story(join_path(here, "fixtures/stories/long"))

    print "== named in"
    for each text in ["Ada shows the director, Halvorsen.", "At Carrow Hill, nothing.", "an okafor; ADA", "Nobody at all."]
        names = []
        for each p in story.named_in(demo, text)
            names = append(names, p.name)
        end for
        print "  " + text + " -> " + string(names)
    end for
    print "  paragraphs of chapter 1: " + string(count(story.paragraphs(read(join_path(demo.folder, "chapters/01-the-signal.md")))))

    print "== chat, no chapter in view"
    p = packet.chat(demo, "", [], "Does the ending land?", [], 7000)
    show(p)
    print "  messages: " + string(count(p.messages)) + ", last " + p.messages[0].role + ": " + p.messages[0].content

    print "== chat about chapter 2, with an unsaved edit and a conversation"
    history = [{ role: "user", content: "Is Ada likeable?" },
               { role: "assistant", content: "She is dry, which reads as guarded." }]
    edits = [{ path: "chapters/01-the-signal.md", text: "---" + nl + "title: The Signal" + nl + "---" + nl + nl + "EDITED IN THE WINDOW." + nl }]
    p = packet.chat(demo, "2", history, "Does chapter 2 move too fast?", edits, 7000)
    show(p)
    print "  edit sent: " + string(find(p.system, "EDITED IN THE WINDOW.") != nothing)
    print "  looking at: " + string(find(p.system, "The author is looking at chapter 2: Nobody Believes Her.") != nothing)
    print "  roles: " + p.messages[0].role + ", " + p.messages[1].role + ", " + p.messages[2].role

    print "== the long story, chapter 5 in view"
    p = packet.chat(long, "5", [], "Where should Wren land?", [], 7000)
    show(p)
    ends = mid(p.system, find(p.system, "----- chapters/03-a-ship.md"), 400)
    print "  ends: " + string(find(ends, "paragraph 2.") != nothing and find(ends, "paragraph 3.") = nothing and find(ends, "[…]") != nothing and find(ends, "paragraph 6.") != nothing)

    print "== the long story, no chapter in view, cut to fit"
    whole = packet.chat(long, "", [], "Too long?", [], 100000)
    print "  whole: " + packet.size_line(whole)
    p = packet.chat(long, "", history, "Too long?", [], whole.tokens - 100)
    show(p)
    p = packet.chat(long, "", history, "Too long?", [], 300)
    show(p)
    p = packet.chat(long, "", history, "Too long?", [], 50)
    print "  " + packet.size_line(p) + ", fits " + string(p.fits)

    print "== rendered"
    p = packet.chat(demo, "1", [], "Hello?", [], 7000)
    for each line in split(packet.render(p), nl)
        if starts_with(line, "=====") or starts_with(line, "-----") then
            print "  " + line
        end if
    end for

    print "== settings"
    cfg = model.settings("")
    print "  defaults: " + model.label(cfg) + ", context " + string(model.context(cfg)) + ", budget " + string(model.budget(cfg)) + ", " + cfg.ollama_url
    cfg = model.settings(join_path(here, "fixtures/settings/settings.md"))
    print "  file: " + model.label(cfg) + ", context " + string(model.context(cfg)) + ", reply " + string(cfg.reply_tokens) + ", ollama " + cfg.ollama_model + " " + string(cfg.ollama_context) + " [" + cfg.problem + "]"
    cfg.provider = "ollama"
    print "  switched: " + model.label(cfg) + ", context " + string(model.context(cfg))
    cfg = model.settings(join_path(here, "fixtures/settings/bad.md"))
    print "  bad: " + model.label(cfg) + " [" + cfg.problem + "]"
    cfg = model.settings(join_path(here, "fixtures/settings/broken.md"))
    print "  broken: " + model.label(cfg) + " [" + cfg.problem + "]"
    print "  missing: " + model.label(model.settings(join_path(here, "fixtures/settings/none.md")))

    print "== the ollama request"
    cfg = model.settings(join_path(here, "fixtures/settings/settings.md"))
    p = packet.chat(demo, "2", history, "Does chapter 2 move too fast?", [], 7000)
    r = model.ollama_request(cfg, p)
    body = json_decode(r.body)
    print "  " + r.method + " " + r.url + ", timeout " + string(r.timeout)
    print "  model " + body.model + ", stream " + string(body.stream) + ", options " + string(body.options)
    roles = []
    for each m in body.messages
        roles = append(roles, m.role)
    end for
    print "  roles: " + string(roles) + ", system is the packet's: " + string(body.messages[0].content = p.system)

    print "== the ollama stream"
    lines = ""
    for each w in ["The ", "first ", "two ", "beats ", "share a scene."]
        lines = lines + json_encode({ model: "mistral-nemo", message: { role: "assistant", content: w }, done: false }) + nl
    end for
    lines = lines + json_encode({ model: "mistral-nemo", message: { role: "assistant", content: "" }, done: true, eval_count: 9 }) + nl
    for each n in [1, 7, 64, 100000]
        got = feed_ollama(lines, n)
        print "  in " + string(n) + "-byte reads: " + string(got.pieces) + " pieces, done " + string(got.done) + ": " + got.text + " [" + got.rest + "]"
    end for
    got = feed_ollama(json_encode({ error: "model 'mistral-nemo' not found" }) + nl, 5)
    print "  error: " + got.error + ", done " + string(got.done)
    got = feed_ollama("{" + chr(34) + "message", 3)
    print "  a partial line waits: [" + got.rest + "]"

    print "== the claude code call"
    cfg.provider = "claude-code"
    print "  args: " + join(model.claude_args(cfg, "/tmp/system.md"), " | ")
    cfg.claude_model = ""
    print "  no model: " + string(count(model.claude_args(cfg, "s.md"))) + " args"
    for each line in split(model.claude_prompt(p), nl)
        print "  > " + line
    end for
    one = packet.chat(demo, "", [], "Just this.", [], 7000)
    print "  one message: " + model.claude_prompt(one)

    print "== the claude code stream"
    lines = json_encode({ type: "system", subtype: "init" }) + nl
    for each w in ["She ", "counts ", "things."]
        lines = lines + json_encode({ type: "stream_event", event: { type: "content_block_delta", index: 0, delta: { type: "text_delta", text: w } } }) + nl
    end for
    lines = lines + json_encode({ type: "stream_event", event: { type: "message_stop" } }) + nl
    lines = lines + json_encode({ type: "assistant", message: { content: [{ type: "text", text: "She counts things." }] } }) + nl
    lines = lines + json_encode({ type: "result", subtype: "success", is_error: false, result: "She counts things." }) + nl
    for each n in [1, 13, 100000]
        got = feed_claude(lines, n)
        print "  in " + string(n) + "-byte reads: " + string(got.pieces) + " pieces: " + got.text + " | result " + got.result + ", error " + string(got.is_error)
    end for
    got = feed_claude(json_encode({ type: "result", subtype: "error", is_error: true, result: "Not logged in" }) + nl, 9)
    print "  error: " + got.result + ", error " + string(got.is_error) + ", pieces " + string(got.pieces)

    print "== the mock"
    cfg = model.settings("")
    cfg.provider = "mock"
    p = packet.chat(demo, "2", [], "Does chapter 2 move too fast?", [], 7000)
    answer = model.mock_answer(cfg, p)
    print "  " + answer
    pieces = model.mock_pieces(answer)
    print "  " + string(count(pieces)) + " pieces, rejoined " + string(join(pieces, "") = answer) + ", first [" + pieces[0] + "]"
    cfg.mock_answers = join_path(here, "fixtures/mock")
    print "  from a file: " + replace(model.mock_answer(cfg, p), nl, " ")
end program
