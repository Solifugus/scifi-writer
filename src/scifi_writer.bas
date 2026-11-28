' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' scifi-writer -- build out a story from a plot the author designs.
'
' The three-pane window (design §4) over a story folder: its parts in a
' tree, a file edited in the memo and previewed, the checks; and, from
' stage 3, the Chat tab talking to a model about the story while the Packet
' tab shows exactly what each request sends.
'
' A request never blocks the window: Ollama is reached over the
' asynchronous `http` module and Claude Code through `process.start`, read
' by the pump timer; the mock streams from the same timer (design §6).
'
' Run:   gbasic src/scifi_writer.bas [story-folder]
' Test:  QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --self-test
' Live:  QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama
'        (or claude-code): one real question about the demo story, through
'        the same code the window uses; `make spikes` runs both. Add
'        --stay, on a display, to keep the window up afterwards.
'
' The window lives here rather than in a library, because a window declared
' in a library cannot be reached (docs/findings.md); so the program carries
' its own drive-through as `--self-test`, which `make test` compares with
' tests/app.out.
'
' Env:   SCIFI_STORIES   where new stories go (default ~/stories)
'        SCIFI_SETTINGS  the settings file (default
'                        ~/.config/scifi-writer/settings.md)
'        SCIFI_PROVIDER, SCIFI_OLLAMA_URL, SCIFI_OLLAMA_MODEL,
'        SCIFI_CLAUDE_MODEL  over the settings file

load http
load story from "story.bas"
load packet from "packet.bas"
load model from "model.bas"

window writer( title: "scifi-writer", width: 1200, height: 760 )

    menu "File"
        item act_new(  label: "New story...",  shortcut: "Ctrl+N" )
        item act_open( label: "Open story...", shortcut: "Ctrl+O" )
        separator()
        item act_save( label: "Save", shortcut: "Ctrl+S", enabled: false )
        separator()
        item act_quit( label: "Quit", shortcut: "Ctrl+Q" )
    end menu

    menu "Chapter"
        item act_new_chapter( label: "Start this chapter's file", enabled: false )
    end menu

    menu "View"
        item act_preview( label: "Preview", shortcut: "Ctrl+P" )
    end menu

    menu "AI"
        item act_send(   label: "Send", shortcut: "Ctrl+Return" )
        item act_stop(   label: "Stop", enabled: false )
        item act_forget( label: "New conversation" )
        separator()
        item use_ollama( label: "Use Ollama", checkable: true )
        item use_claude( label: "Use Claude Code", checkable: true )
        item use_mock(   label: "Use the mock", checkable: true )
    end menu

    split across
        tree parts to show rows
            field label( label: "No story open" )
            field depth( depth: true )
        end tree

        column( spacing: 4 )
            text file_label( label: "Open or start a story from the File menu." )
            memo prose( label: "" )
            markdown preview()
            row
                button toggle( text: "Preview" )
                stretch()
                text words( label: "" )
            end row
        end column

        column
            tabs side
                tab "Checks"
                    table checks to show problems
                        field where( label: "Where" )
                        field what(  label: "What to look at" )
                    end table
                end tab
                tab "Chat"
                    markdown chat_log()
                    memo ask( label: "", max_height: 6 rows )
                    row
                        text chat_about( label: "" )
                        stretch()
                        button stop_talk( text: "Stop" )
                        button send( text: "Send" )
                    end row
                end tab
                tab "Packet"
                    text packet_head( label: "" )
                    table packet_parts to show packet_rows
                        field size( label: "Chars" )
                        field part( label: "Part" )
                        field how(  label: "Sent as" )
                    end table
                    memo packet_text( label: "" )
                end tab
                tab "Critique"
                    text critique_later( label: "Critique and revise arrive in stage 6." )
                end tab
            end tabs
        end column
    end split

    status
        text model( label: "No model yet · idle" )
        text checks_count( label: "" )
        text msg( label: "" )
        stretch()
        text where( label: "" )
    end status

    on act_new.pressed
        ask_new_story()
    end on

    on act_open.pressed
        ask_open_story()
    end on

    on act_save.pressed
        save_current()
    end on

    on act_quit.pressed
        ok = writer.close()
    end on

    on act_new_chapter.pressed
        start_chapter()
    end on

    on checks.chosen
        go_to_problem(writer.selected("checks"))
    end on

    on act_preview.pressed
        toggle_preview()
    end on

    on toggle.pressed
        toggle_preview()
    end on

    on parts.chosen
        show_part(writer.selected("parts"))
        chat_about()
    end on

    on send.pressed
        send_chat()
    end on

    on act_send.pressed
        send_chat()
    end on

    on stop_talk.pressed
        stop_talk("Stopped.")
    end on

    on act_stop.pressed
        stop_talk("Stopped.")
    end on

    on act_forget.pressed
        forget_chat()
    end on

    on use_ollama.pressed
        use_provider("ollama")
    end on

    on use_claude.pressed
        use_provider("claude-code")
    end on

    on use_mock.pressed
        use_provider("mock")
    end on

    ' The Packet tab is rebuilt whenever it is looked at, and while it is in
    ' view, whenever what it shows could change.
    on side.changed
        packet_if_shown()
    end on

    on ask.changed
        packet_if_shown()
    end on

    on prose.changed
        if not g.loading and g.current != "" then
            keep_current()
            update_marks()
        end if
    end on

    ' However the window closes, unsaved text is kept under .history/.
    on writer.closed
        stash_unsaved()
        stop_talk("")
        ui.stop()
    end on
end window

' ---------------------------------------------------------------- stories

function ask_new_story()
    g.asking = true
    path = writer.choose_save({ title: "Name the new story's folder",
                                folder: g.stories, name: "untitled-story" })
    g.asking = false
    if is_unknown(path) then
        return nothing
    end if
    return new_story_at(path)
end function

function new_story_at(path)
    made = story.create(path, story.title_from_name(file_name(path)), g.templates)
    if not made.ok then
        tell("Could not start the story: " + made.error)
        return nothing
    end if
    return open_story(path)
end function

function ask_open_story()
    g.asking = true
    path = writer.choose_folder({ title: "Open a story folder", folder: g.stories })
    g.asking = false
    if is_unknown(path) then
        return nothing
    end if
    return open_story(path)
end function

function open_story(folder)
    if not story.is_story(folder) then
        tell("There is no story.md in " + folder + ".")
        return nothing
    end if
    before = count(g.stashed)
    stash_unsaved()
    g.folder = folder
    g.current = ""
    g.disk = ""
    g.unsaved = []
    stop_talk("")
    g.chat = []
    show_chat()
    reread()
    writer.set("parts", "headings", false)
    writer.set("where", "text", folder)
    tell("")
    if count(g.stashed) > before then
        tell("Unsaved text from the last story was kept in its .history folder.")
    end if
    writer.select("parts", 0)
    return nothing
end function

' Read the whole story again and redraw the tree and the checks from it.
' The selection is left to the caller.
function reread()
    g.story = story.read_story(g.folder)
    g.title = g.story.title
    g.loading = true
    replace_rows(story.parts(g.story))
    drew = writer.refresh("parts")
    shown = []
    for each p in g.story.problems
        shown = append(shown, { where: file_name(p.path) + (":" + string(p.line) if p.line > 0 else ""),
                                what: p.what, path: p.path, line: p.line })
    end for
    replace_problems(shown)
    drew = writer.refresh("checks")
    writer.invoke("checks", "fit_columns")
    g.loading = false
    n = count(problems)
    writer.set("checks_count", "text", "· " + ("no checks" if n = 0 else (string(n) + " check" + ("" if n = 1 else "s"))))
    packet_if_shown()
    return nothing
end function

' Replace a table's rows IN PLACE: a table's subject is a variable in main,
' which a handler cannot rebind, so it is emptied and refilled instead.
function replace_rows(new_rows)
    while count(rows) > 0
        remove(rows, count(rows) - 1)
    end while
    for each r in new_rows
        append(rows, r)
    end for
    return nothing
end function

function replace_problems(new_rows)
    while count(problems) > 0
        remove(problems, count(problems) - 1)
    end while
    for each r in new_rows
        append(problems, r)
    end for
    return nothing
end function

' Choosing a check opens its file at its line.
function go_to_problem(at)
    if is_unknown(at) then
        return nothing
    end if
    p = problems[at]
    row = row_of(p.path)
    if is_unknown(row) then
        return nothing
    end if
    writer.select("parts", row)
    if p.line > 0 then
        writer.caret_to("prose", p.line, 1)
    end if
    return nothing
end function

' Start the file for the planned chapter chosen in the tree.
function start_chapter()
    at = writer.selected("parts")
    if is_unknown(at) or rows[at].kind != "planned" then
        return nothing
    end if
    planned = rows[at]
    heading = story.plot_chapter(g.story, planned.number)
    made = story.new_chapter(g.folder, planned.number, heading.title, g.templates)
    if not made.ok then
        tell("Could not start the chapter: " + made.error)
        return nothing
    end if
    reread()
    writer.select("parts", row_of(made.path))
    tell("Started " + made.path + ".")
    return nothing
end function

' ---------------------------------------------------------------- the editor

function show_part(at)
    if is_unknown(at) or g.folder = "" then
        return nothing
    end if
    keep_current()
    row = rows[at]
    g.loading = true
    if row.path = "" then
        g.current = ""
        g.disk = ""
        writer.write("prose", planned_text(row) if row.kind = "planned" else "")
        writer.set("prose", "read_only", true)
        writer.write("file_label", row.label)
    else
        g.current = row.path
        g.disk = read(join_path(g.folder, row.path))
        writer.write("prose", unsaved_text(row.path, g.disk))
        writer.set("prose", "read_only", false)
    end if
    g.loading = false
    if g.previewing then
        writer.set("preview", "text", story.body(writer.read("prose")))
    end if
    update_marks()
    return nothing
end function

' What a chapter the plot names but no file holds yet shows: its beats.
function planned_text(row)
    heading = story.plot_chapter(g.story, row.number)
    if is_unknown(heading) then
        return ""
    end if
    text = "Chapter " + heading.number + ": " + heading.title + chr(10) + chr(10)
    text = text + "Not written yet. Its beats in plot.md:" + chr(10) + chr(10)
    for each b in heading.beats
        text = text + "- " + b.text + chr(10)
    end for
    return text + chr(10) + "Chapter > Start this chapter's file begins it." + chr(10)
end function

' Hold the memo's text against the file it came from: kept in `g.unsaved`
' while it differs from the disk, dropped again when it matches.
function keep_current()
    if g.current = "" then
        return nothing
    end if
    text = writer.read("prose")
    kept = []
    for each u in g.unsaved
        if u.path != g.current then
            kept = append(kept, u)
        end if
    end for
    if text != g.disk then
        kept = append(kept, { path: g.current, text: text })
    end if
    g.unsaved = kept
    return nothing
end function

function unsaved_text(path, fallback)
    for each u in g.unsaved
        if u.path = path then
            return u.text
        end if
    end for
    return fallback
end function

function is_unsaved(path)
    for each u in g.unsaved
        if u.path = path then
            return true
        end if
    end for
    return false
end function

' The modified markers: on the file's label, on the window title while any
' file is unsaved, and on Save.
function update_marks()
    dirty = g.current != "" and is_unsaved(g.current)
    if g.current != "" then
        writer.write("file_label", g.current + (" •" if dirty else ""))
        writer.write("words", string(story.words(writer.read("prose"))) + " words")
    else
        writer.write("words", "")
    end if
    title = "scifi-writer — " + g.title
    if count(g.unsaved) > 0 then
        title = title + " •"
    end if
    writer.set("writer", "title", title)
    writer.set("act_save", "enabled", dirty)
    at = writer.selected("parts")
    writer.set("act_new_chapter", "enabled", not is_unknown(at) and count(rows) > at and rows[at].kind = "planned")
    return nothing
end function

function save_current()
    if g.current = "" then
        return nothing
    end if
    text = writer.read("prose")
    done = write({file}join_path(g.folder, g.current), text)
    g.disk = text
    keep_current()
    ' A save can change what the tree shows (a chapter's title or status, a
    ' character's name), the story's title and the checks, so the whole
    ' story is read again.
    at = writer.selected("parts")
    reread()
    for i = 0 to count(rows) - 1
        if rows[i].path = g.current then
            at = i
        end if
    end for
    writer.select("parts", at)
    tell("Saved " + g.current + ".")
    update_marks()
    return nothing
end function

function toggle_preview()
    g.previewing = not g.previewing
    if g.previewing then
        writer.set("preview", "text", story.body(writer.read("prose")))
    end if
    writer.set("prose", "visible", not g.previewing)
    writer.set("preview", "visible", g.previewing)
    writer.set("toggle", "text", "Edit" if g.previewing else "Preview")
    return nothing
end function

' Every unsaved file goes to .history/ rather than being lost.
function stash_unsaved()
    keep_current()
    for each u in g.unsaved
        g.stashed = append(g.stashed, story.stash(g.folder, u.path, u.text))
    end for
    g.unsaved = []
    return nothing
end function

function tell(text)
    writer.set("msg", "text", text)
    return nothing
end function

' ---------------------------------------------------------------- talking

' The chapter the author is looking at, by number, or "" for none: the
' chat is about it, and the packet is built around it (design §5).
function focus()
    at = writer.selected("parts")
    if is_unknown(at) or count(rows) <= at then
        return ""
    end if
    if rows[at].kind = "chapter" or rows[at].kind = "planned" then
        return rows[at].number
    end if
    return ""
end function

function chat_about()
    f = focus()
    if g.folder = "" then
        writer.write("chat_about", "")
    else if f = "" then
        writer.write("chat_about", "About the whole story")
    else
        writer.write("chat_about", "About chapter " + f)
    end if
    packet_if_shown()
    return nothing
end function

' The packet the question would send now.
function chat_packet(question)
    keep_current()
    return packet.chat(g.story, focus(), history(), question, g.unsaved, model.budget(g.cfg))
end function

' The conversation so far as messages: each question with its answer,
' leaving out a question that got none.
function history()
    out = []
    for i = 0 to count(g.chat) - 2
        a = g.chat[i]
        b = g.chat[i + 1]
        if a.role = "user" and b.role = "assistant" and trim(b.content) != "" then
            out = append(out, { role: "user", content: a.content })
            out = append(out, { role: "assistant", content: b.content })
        end if
    end for
    return out
end function

function send_chat()
    if g.talk.busy then
        tell("A request is already running; Stop ends it.")
        return nothing
    end if
    if g.folder = "" then
        tell("Open a story first.")
        return nothing
    end if
    question = trim(writer.read("ask"))
    if question = "" then
        tell("Type a question to send.")
        return nothing
    end if
    p = chat_packet(question)
    packet_if_shown()
    if not p.fits then
        tell("The packet is too big for " + model.label(g.cfg) + ", even cut back: see the Packet tab.")
        return nothing
    end if
    failed = start_request(p)
    if failed != "" then
        tell(failed)
        return nothing
    end if
    f = focus()
    g.chat = append(g.chat, { role: "user", content: question,
                              about: ("chapter " + f if f != "" else "the whole story"), note: "" })
    writer.write("ask", "")
    tell("")
    show_chat()
    busy_marks()
    return nothing
end function

' Start a request on the provider in use. Returns "" or what went wrong.
' What arrives is taken by `pump` (claude-code, mock) and `on_http` (ollama).
function start_request(p)
    t = { busy: true, provider: g.cfg.provider, label: model.label(g.cfg),
          started: monotonic(), shown: -1, buf: "", text: "", failure: "",
          result: "", is_error: false, stderr: "", pieces: [],
          handle: unknown, child: unknown, id: -1 }
    if t.provider = "ollama" then
        h = http.start(model.ollama_request(g.cfg, p))
        t.handle = h
        t.id = h.id
    else if t.provider = "claude-code" then
        if is_unknown(process.which("claude")) then
            return "Claude Code is not installed here: there is no claude on the PATH."
        end if
        system_file = join_path(g.tmp, "system.md")
        done = write({file}system_file, p.system)
        ' A key in the environment would take precedence over the
        ' subscription's login, so the child is started without one.
        child = process.start({ command: "claude", args: model.claude_args(g.cfg, system_file),
                                env: { ANTHROPIC_API_KEY: nothing }, stdin: "pipe" })
        n = child.write(model.claude_prompt(p))
        closed = child.close_stdin()
        t.child = child
    else
        t.pieces = model.mock_pieces(model.mock_answer(g.cfg, p))
    end if
    g.talk = t
    return ""
end function

' Every tick of the pump timer: a dialog answered in the self-test, and a
' running request advanced.
function pump()
    ' `ui.answer` raises when no dialog is open, and nothing says whether
    ' one is, so the dialogs mark themselves with g.asking.
    if g.testing and g.asking then
        ok = ui.answer(g.answer)
    end if
    if not g.talk.busy then
        return nothing
    end if
    if g.talk.provider = "mock" then
        took = 0
        while took < 3 and count(g.talk.pieces) > 0
            g.talk.text = g.talk.text + g.talk.pieces[0]
            g.talk.pieces = _rest(g.talk.pieces)
            took = took + 1
        end while
        show_chat()
        if count(g.talk.pieces) = 0 then
            finish_talk("")
            return nothing
        end if
    else if g.talk.provider = "claude-code" then
        st = g.talk.child.poll()
        out = g.talk.child.read()
        g.talk.stderr = g.talk.stderr + out.stderr
        got = model.claude_take(g.talk.buf + out.stdout + (chr(10) if not st.running else ""))
        g.talk.buf = got.rest
        if count(got.pieces) > 0 then
            g.talk.text = g.talk.text + join(got.pieces, "")
            show_chat()
        end if
        if not is_unknown(got.result) then
            g.talk.result = got.result
            g.talk.is_error = got.is_error
        end if
        if not st.running then
            failure = ""
            if g.talk.is_error then
                failure = "Claude Code: " + g.talk.result
            else if st.exit_code != 0 then
                failure = "claude exited with " + string(st.exit_code) + (": " + trim(g.talk.stderr) if trim(g.talk.stderr) != "" else "")
            else if trim(g.talk.text) = "" then
                g.talk.text = g.talk.result
            end if
            finish_talk(failure)
            return nothing
        end if
    end if
    busy_marks()
    return nothing
end function

' What `http.events` delivers for the Ollama request in flight.
function on_http(e)
    if not g.talk.busy or g.talk.provider != "ollama" or e.id != g.talk.id then
        return nothing
    end if
    if e.kind = "data" then
        got = model.ollama_take(g.talk.buf + http.read(e.handle).body)
        g.talk.buf = got.rest
        g.talk.text = g.talk.text + join(got.pieces, "")
        if got.error != "" then
            g.talk.failure = got.error
        end if
        show_chat()
    else if e.kind = "done" then
        ' The last bytes can arrive with the completion, without a newline.
        got = model.ollama_take(g.talk.buf + http.read(e.handle).body + chr(10))
        g.talk.text = g.talk.text + join(got.pieces, "")
        failure = g.talk.failure
        if got.error != "" then
            failure = got.error
        end if
        st = e.handle.poll()
        if failure = "" and not st.transport_ok then
            failure = "could not reach Ollama at " + g.cfg.ollama_url + ": " + string(default(st["error"], "no answer"))
        else if failure = "" and e.status != 200 then
            failure = "Ollama answered " + string(e.status)
        end if
        finish_talk(("Ollama: " + failure) if failure != "" else "")
    end if
    return nothing
end function

' The answer is in (or the request failed, or was stopped): it joins the
' conversation, with a note saying how it ended.
function finish_talk(note)
    g.talk.busy = false
    g.chat = append(g.chat, { role: "assistant", content: g.talk.text,
                              about: g.talk.label, note: note })
    if not is_unknown(g.talk.handle) then
        released = g.talk.handle.release()
    end if
    if not is_unknown(g.talk.child) then
        released = g.talk.child.release()
    end if
    g.talk.handle = unknown
    g.talk.child = unknown
    show_chat()
    busy_marks()
    packet_if_shown()
    if note = "" then
        tell("Answered.")
    else if note != "stopped" then
        tell(note)
    end if
    return nothing
end function

function stop_talk(why)
    if not g.talk.busy then
        return nothing
    end if
    if not is_unknown(g.talk.handle) then
        stopped = http.stop(g.talk.handle)
    end if
    if not is_unknown(g.talk.child) then
        st = process.stop(g.talk.child, { force_after: 2 })
    end if
    finish_talk("stopped")
    if why != "" then
        tell(why)
    end if
    return nothing
end function

function forget_chat()
    stop_talk("")
    g.chat = []
    show_chat()
    packet_if_shown()
    tell("A new conversation.")
    return nothing
end function

function use_provider(name)
    if g.talk.busy then
        tell("Stop the running request before changing models.")
        busy_marks()
        return nothing
    end if
    g.cfg.provider = name
    busy_marks()
    packet_if_shown()
    tell("Using " + model.label(g.cfg) + ".")
    return nothing
end function

' The conversation as Markdown, with the answer still arriving at the end.
function show_chat()
    nl = chr(10)
    md = ""
    for each t in g.chat
        if t.role = "user" then
            md = md + "**You**, about " + t.about + ":" + nl + nl + t.content + nl + nl
        else
            md = md + "**" + t.about + "**:" + nl + nl + (t.content if trim(t.content) != "" else "*(no answer)*") + nl + nl
            if t.note != "" then
                md = md + "*(" + t.note + ")*" + nl + nl
            end if
        end if
    end for
    if g.talk.busy then
        md = md + "**" + g.talk.label + "**:" + nl + nl + g.talk.text + " …" + nl
    end if
    g.chat_md = md
    writer.set("chat_log", "text", md)
    return nothing
end function

' The status bar's model and state, and what may be pressed while a
' request runs. The seconds are redrawn only when they change.
function busy_marks()
    busy = g.talk.busy
    if busy then
        secs = floor(monotonic() - g.talk.started)
        if secs = g.talk.shown then
            return nothing
        end if
        g.talk.shown = secs
        writer.set("model", "text", g.talk.label + " · answering, " + string(secs) + " s")
    else
        writer.set("model", "text", model.label(g.cfg) + " · idle")
    end if
    for each part in ["send", "act_send", "use_ollama", "use_claude", "use_mock"]
        writer.set(part, "enabled", not busy)
    end for
    writer.set("stop_talk", "enabled", busy)
    writer.set("act_stop", "enabled", busy)
    writer.set("use_ollama", "checked", g.cfg.provider = "ollama")
    writer.set("use_claude", "checked", g.cfg.provider = "claude-code")
    writer.set("use_mock", "checked", g.cfg.provider = "mock")
    return nothing
end function

' ---------------------------------------------------------------- the packet

function packet_if_shown()
    if g.folder != "" and writer.read("side", "index") = 2 then
        show_packet()
    end if
    return nothing
end function

function show_packet()
    p = chat_packet(writer.read("ask"))
    g.packet = p
    shown = []
    for each part in p.parts
        shown = append(shown, { part: part.part, how: part.how, size: string(part.chars) })
    end for
    while count(packet_rows) > 0
        remove(packet_rows, count(packet_rows) - 1)
    end while
    for each r in shown
        append(packet_rows, r)
    end for
    drew = writer.refresh("packet_parts")
    writer.invoke("packet_parts", "fit_columns")
    head = "Chat, to " + model.label(g.cfg) + ": " + packet.size_line(p) + "."
    for each c in p.cut
        head = head + chr(10) + "Cut: " + c + "."
    end for
    writer.write("packet_head", head)
    writer.write("packet_text", packet.render(p))
    return nothing
end function

function _rest(items)
    out = []
    for i = 1 to count(items) - 1
        out = append(out, items[i])
    end for
    return out
end function

' ---------------------------------------------------------------- self-test

' Drive the window the way a person would, on a copy of the demo story, and
' print what it shows. Nothing here touches the network or a model.
function self_test(here)
    work = string(temp_dir())
    demo = join_path(work, "the-signal")
    copy_tree(join_path(here, "../examples/stories/the-signal"), demo)

    ' A dialog has nobody to answer it, so the pump timer answers for one
    ' (the ui cookbook's pattern) while g.testing is set. It is asked from
    ' here rather than through a menu item, because a dialog raised inside a
    ' handler stops the timer too.

    print "-- opened with no story"
    print "title:      " + writer.read("writer", "title")
    print "save on:    " + string(writer.read("act_save", "enabled"))
    print "menus:      " + string(writer.menus(0))

    print "-- open the demo story"
    open_story(demo)
    print "title:      " + writer.read("writer", "title")
    print "shows:      " + writer.read("file_label") + ", " + writer.read("words")
    print_tree()

    print "-- choose chapter 1"
    writer.select("parts", row_of("chapters/01-the-signal.md"))
    print "shows:      " + writer.read("file_label") + ", " + writer.read("words")
    print "memo:       " + first_line(writer.read("prose")) + " ..."
    print "editable:   " + string(not writer.read("prose", "read_only"))

    print "-- preview it"
    writer.invoke("toggle", "press")
    print "memo shown: " + string(writer.read("prose", "visible"))
    print "preview:    " + string(writer.read("preview", "visible"))
    shown = writer.read("preview", "shown_text")
    print "no front:   " + string(find(shown, "status:") = nothing)
    print "emphasis:   " + string(find(shown, "*interference*") = nothing and find(shown, "interference") != nothing)
    print "button:     " + writer.read("toggle", "text")
    writer.invoke("act_preview", "press")
    print "back:       " + writer.read("toggle", "text") + ", memo shown " + string(writer.read("prose", "visible"))

    print "-- edit, look away, come back"
    original = writer.read("prose")
    edited = original + chr(10) + "Ada did not log the second one." + chr(10)
    writer.write("prose", edited)
    print "shows:      " + writer.read("file_label") + ", " + writer.read("words")
    print "title:      " + writer.read("writer", "title")
    print "save on:    " + string(writer.read("act_save", "enabled"))
    writer.select("parts", row_of("plot.md"))
    print "plot:       " + writer.read("file_label") + ", save on " + string(writer.read("act_save", "enabled"))
    print "title:      " + writer.read("writer", "title")
    writer.select("parts", row_of("chapters/01-the-signal.md"))
    print "came back:  " + writer.read("file_label") + ", edit kept " + string(writer.read("prose") = edited)
    print "disk:       " + string(read(join_path(demo, "chapters/01-the-signal.md")) = original)

    print "-- undo by hand clears the marker"
    writer.write("prose", original)
    print "shows:      " + writer.read("file_label") + ", title " + writer.read("writer", "title")
    writer.write("prose", edited)

    print "-- save"
    writer.invoke("act_save", "press")
    print "disk:       " + string(read(join_path(demo, "chapters/01-the-signal.md")) = edited)
    print "shows:      " + writer.read("file_label") + ", save on " + string(writer.read("act_save", "enabled"))
    print "title:      " + writer.read("writer", "title")
    print "says:       " + writer.read("msg")

    print "-- a save relabels the tree"
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    writer.write("prose", replace(writer.read("prose"), "status: planned", "status: drafted"))
    writer.invoke("act_save", "press")
    print "row:        " + rows[writer.selected("parts")].label
    print "still on:   " + writer.read("file_label")

    print "-- a heading row"
    writer.select("parts", row_of_label("Characters"))
    print "shows:      " + writer.read("file_label") + ", memo [" + writer.read("prose") + "]"
    print "read only:  " + string(writer.read("prose", "read_only"))

    print "-- the checks"
    print "status:     " + writer.read("checks_count")
    for i = 0 to count(problems) - 1
        print "  " + writer.cell("checks", i, "where") + "  " + writer.cell("checks", i, "what")
    end for
    writer.select("checks", 0)
    print "jumped to:  " + writer.read("file_label") + " line " + string(writer.caret("prose").line)

    print "-- a chapter the plot names but no file holds"
    writer.select("parts", row_of_label("3 The Answer · not written"))
    print "shows:      " + writer.read("file_label")
    print "read only:  " + string(writer.read("prose", "read_only"))
    print "start on:   " + string(writer.read("act_new_chapter", "enabled"))
    for each line in split(trim(writer.read("prose")), chr(10))
        print "  | " + line
    end for
    writer.invoke("act_new_chapter", "press")
    print "says:       " + writer.read("msg")
    print "shows:      " + writer.read("file_label") + ", editable " + string(not writer.read("prose", "read_only"))
    print "row:        " + rows[writer.selected("parts")].label
    print "start on:   " + string(writer.read("act_new_chapter", "enabled"))

    print "-- name Halvorsen as known, and the check goes"
    writer.select("parts", row_of("story.md"))
    writer.write("prose", replace(writer.read("prose"), "status: drafting", "known: [Halvorsen]" + chr(10) + "status: drafting"))
    writer.invoke("act_save", "press")
    print "status:     " + writer.read("checks_count") + " rows " + string(writer.read("checks", "count"))

    print "-- talk about chapter 2, with the mock"
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    writer.set("side", "index", 1)
    print "about:      " + writer.read("chat_about")
    print "model:      " + writer.read("model")
    print "checked:    " + checked_items()
    writer.write("ask", "Does chapter 2 move too fast?")
    writer.invoke("send", "press")
    print "asking:     " + writer.read("model")
    print "send on:    " + string(writer.read("send", "enabled")) + ", stop on " + string(writer.read("stop_talk", "enabled")) + ", ask [" + writer.read("ask") + "]"
    print "streaming:  " + string(find(g.chat_md, " …") != nothing)
    wait until not g.talk.busy for 10 seconds
    print "model:      " + writer.read("model")
    print "says:       " + writer.read("msg")
    print "send on:    " + string(writer.read("send", "enabled")) + ", stop on " + string(writer.read("stop_talk", "enabled"))
    print_chat()

    print "-- the packet for the next question"
    writer.write("ask", "And chapter 3?")
    writer.set("side", "index", 2)
    print "tab:        " + writer.tabs("side")[writer.read("side", "index")]
    print_packet()
    writer.select("parts", row_of("chapters/01-the-signal.md"))
    print "chapter 1:  " + writer.read("packet_head")
    writer.select("parts", row_of_label("3 The Answer · planned"))
    print "chapter 3:  " + writer.read("packet_head")
    writer.write("ask", "And chapter 3? Tell me.")
    print "typed:      " + writer.read("packet_head")

    print "-- the second question carries the first exchange"
    writer.invoke("act_send", "press")
    wait until not g.talk.busy for 10 seconds
    print "turns:      " + string(count(g.chat))
    print "packet:     " + writer.read("packet_head")
    print "last:       " + g.chat[count(g.chat) - 1].content

    print "-- stop an answer halfway"
    writer.write("ask", "Tell me everything.")
    writer.invoke("send", "press")
    wait until g.talk.text != "" for 10 seconds
    writer.invoke("stop_talk", "press")
    print "model:      " + writer.read("model") + ", says " + writer.read("msg")
    last = g.chat[count(g.chat) - 1]
    print "kept:       " + last.note + ", partial " + string(last.content != "" and count(model.mock_pieces(last.content)) < 30)

    print "-- a packet too big for the model"
    g.cfg.mock_context = 400
    g.cfg.reply_tokens = 100
    writer.write("ask", "Will this fit?")
    print "packet:     " + writer.read("packet_head")
    writer.invoke("send", "press")
    print "says:       " + writer.read("msg")
    print "busy:       " + string(g.talk.busy) + ", turns " + string(count(g.chat))
    g.cfg.mock_context = 8192
    g.cfg.reply_tokens = 1024

    print "-- choose a model"
    writer.invoke("use_claude", "press")
    print "model:      " + writer.read("model") + ", checked " + checked_items()
    print "packet:     " + writer.read("packet_head")
    writer.invoke("use_ollama", "press")
    print "model:      " + writer.read("model") + ", checked " + checked_items()
    writer.invoke("use_mock", "press")
    print "model:      " + writer.read("model") + ", checked " + checked_items()

    print "-- a new conversation"
    writer.invoke("act_forget", "press")
    print "turns:      " + string(count(g.chat)) + ", log [" + g.chat_md + "], says " + writer.read("msg")
    writer.set("side", "index", 0)

    print "-- open a folder that is not a story"
    g.answer = work
    ask_open_story()
    print "says:       " + replace(writer.read("msg"), work, "<work>")
    print "title:      " + writer.read("writer", "title")

    print "-- cancel a dialog"
    g.answer = false
    ask_new_story()
    print "title:      " + writer.read("writer", "title")

    print "-- unsaved text survives switching stories"
    writer.select("parts", row_of("story.md"))
    writer.write("prose", writer.read("prose") + "One more line." + chr(10))
    print "title:      " + writer.read("writer", "title")

    print "-- new story"
    g.answer = join_path(work, "the-long-dark")
    ask_new_story()
    print "title:      " + writer.read("writer", "title")
    print "says:       " + writer.read("msg")
    print_tree()
    print "stashed:    " + string(count(g.stashed)) + " " + stash_shape(g.stashed)
    for each f in sort(file_names(join_path(work, "the-long-dark")))
        print "  " + f
    end for
    print "refused:    " + string(not story.create(join_path(work, "the-long-dark"), "x", g.templates).ok)

    print "-- close with an unsaved edit"
    writer.select("parts", row_of("plot.md"))
    writer.write("prose", "## 1. A beginning" + chr(10))
    ok = writer.close()
    print "open:       " + string(writer.is_open())
    print "stashed:    " + string(count(g.stashed)) + " " + stash_shape([g.stashed[1]])
    print "kept text:  " + string(read(join_path(join_path(work, "the-long-dark"), g.stashed[1])) = "## 1. A beginning" + chr(10))

    gone = remove_tree({dir}work)
    return nothing
end function

' One real question about chapter 2 of the demo story, on a live provider,
' through the same functions the window uses. Not a golden: a model's
' answer differs every time. Returns the copy of the story, for the caller
' to remove.
function live_test(here, provider)
    work = string(temp_dir())
    demo = join_path(work, "the-signal")
    copy_tree(join_path(here, "../examples/stories/the-signal"), demo)
    g.cfg = model.settings(g.settings)
    g.cfg.provider = provider
    busy_marks()
    open_story(demo)
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    writer.set("side", "index", 1)
    writer.write("ask", "In two sentences: what does chapter 2 need to accomplish, given the plot?")
    started = monotonic()
    send_chat()
    print "asked:      " + model.label(g.cfg) + ", " + packet.size_line(chat_packet(""))
    wait until not g.talk.busy for 600 seconds
    print "took:       " + string(round(monotonic() - started, 1)) + " s"
    print "status:     " + writer.read("model") + "; " + writer.read("msg")
    print_chat()
    return work
end function

function print_chat()
    for each line in split(trim(g.chat_md), chr(10))
        print "  | " + line
    end for
    return nothing
end function

function print_packet()
    print "head:       " + writer.read("packet_head")
    for i = 0 to count(packet_rows) - 1
        print "  " + writer.cell("packet_parts", i, "part") + " · " + writer.cell("packet_parts", i, "how") + " · " + writer.cell("packet_parts", i, "size")
    end for
    for each line in split(writer.read("packet_text"), chr(10))
        if starts_with(line, "=====") or starts_with(line, "-----") then
            print "  " + line
        end if
    end for
    print "text:       read only " + string(writer.read("packet_text", "read_only")) + ", ends with the question " + string(ends_with(trim(writer.read("packet_text")), "And chapter 3?"))
    return nothing
end function

function checked_items()
    ticked = []
    for each part in ["use_ollama", "use_claude", "use_mock"]
        if writer.read(part, "checked") then
            ticked = append(ticked, part)
        end if
    end for
    return string(ticked)
end function

function print_tree()
    for each r in rows
        print "  " + repeat("  ", r.depth) + r.label
    end for
    return nothing
end function

function row_of(path)
    for i = 0 to count(rows) - 1
        if rows[i].path = path then
            return i
        end if
    end for
    return unknown
end function

function row_of_label(label)
    for i = 0 to count(rows) - 1
        if rows[i].label = label then
            return i
        end if
    end for
    return unknown
end function

function first_line(text)
    nl = find(text, chr(10))
    return text if nl = nothing else mid(text, 0, nl)
end function

' A stash's path without its timestamp, which differs on every run.
function stash_shape(paths)
    shapes = []
    for each p in paths
        shapes = append(shapes, directory_name(p) + "/<when>-unsaved.md")
    end for
    return string(shapes)
end function

function file_names(dir)
    names = []
    for each f in files(dir, "**/*")
        names = append(names, f.relative)
    end for
    for each d in folders(dir)
        names = append(names, d.name + "/")
    end for
    return names
end function

function copy_tree(source, target)
    for each f in files(source, "**/*")
        dest = join_path(target, f.relative)
        made = make_dir(directory_name(dest), { parents: true })
        done = copy(f.path, dest)
    end for
    return nothing
end function

' ---------------------------------------------------------------- main

program main(args)
    here = directory_name(program_file())
    g = { folder: "", story: {}, current: "", disk: "", title: "", unsaved: [],
          loading: false, previewing: false, stashed: [], answer: false,
          templates: join_path(here, "../templates"),
          stories: default(env("SCIFI_STORIES"), join_path(env("HOME"), "stories")),
          settings: default(env("SCIFI_SETTINGS"), join_path(env("HOME"), ".config/scifi-writer/settings.md")),
          cfg: model.defaults(), chat: [], chat_md: "", packet: {}, testing: false, asking: false,
          talk: { busy: false, provider: "", label: "", started: 0, shown: -1,
                  text: "", handle: unknown, child: unknown, id: -1 },
          tmp: string(temp_dir()) }
    rows = []
    problems = []
    packet_rows = []

    if not ui.can_display() then
        print "scifi-writer needs a display (or QT_QPA_PLATFORM=offscreen)."
        return
    end if

    ' Declared before anything starts: the loop holds a request's handle
    ' only if a watcher is already live.
    watch(http.events)
        while count(http.events) > 0
            e = take_first(http.events)
            on_http(e)
        end while
    end watch
    watch(timer.ticks)
        while count(timer.ticks) > 0
            ev = take_first(timer.ticks)
            pump()
        end while
    end watch

    ui.open(writer)
    writer.set("preview", "visible", false)
    writer.set("packet_text", "read_only", true)
    writer.set("packet_text", "wrap", true)
    sized = writer.resize_panes("parts", [250, 520, 430])
    beat = timer.every(0.05)

    if count(args) > 0 and args[0] = "--self-test" then
        ' The self-test's model is the mock, whatever the settings say.
        g.cfg.provider = "mock"
        g.testing = true
        busy_marks()
        self_test(here)
        cancelled = timer.cancel(beat)
        gone = remove_tree({dir}g.tmp)
        return
    end if
    if count(args) > 1 and args[0] = "--live" then
        work = live_test(here, args[1])
        ' `--stay` leaves the window up to be looked at, until it is closed.
        if count(args) > 2 and args[2] = "--stay" then
            rc = ui.run()
        end if
        gone = remove_tree({dir}work)
        cancelled = timer.cancel(beat)
        gone = remove_tree({dir}g.tmp)
        return
    end if

    g.cfg = model.settings(g.settings)
    busy_marks()
    made = make_dir(g.stories, { parents: true })
    if count(args) > 0 then
        open_story(args[0])
    end if
    if g.cfg.problem != "" then
        tell("Settings: " + g.cfg.problem + ".")
    end if
    rc = ui.run()
    stop_talk("")
    cancelled = timer.cancel(beat)
    gone = remove_tree({dir}g.tmp)
end program
