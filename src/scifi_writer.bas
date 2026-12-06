' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' scifi-writer -- build out a story from a plot the author designs.
'
' The three-pane window (design §4) over a story folder: its parts in a
' tree, a file edited in the memo and previewed, the checks; the Chat tab
' talking to a model about the story while the Packet tab shows exactly
' what each request sends; a chapter drafted from its beats, its old text
' kept, its summary written; and the Critique tab's pattern check and
' measured traits.
'
' A request never blocks the window: Ollama is reached over the
' asynchronous `http` module and Claude Code through `process.start`, read
' by the pump timer; the mock streams from the same timer (design §6).
'
' Run:   gbasic src/scifi_writer.bas [story-folder]
' Test:  QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --self-test
' Live:  QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --live ollama
'        (or claude-code): one real question about the demo story, through
'        the same code the window uses; `make spikes` runs both. With
'        --draft it drafts chapter 2 instead; with --study [author-slug] it
'        studies a starter author (H. G. Wells) in a library of its own;
'        with --revise it critiques a draft of chapter 2 and revises it with
'        the first three points; with --compile it compiles the demo (any
'        provider: no model is asked); with --git it starts a story kept in
'        git and prints the commits a save, a draft and a critique made. Add --stay, on a display, to
'        keep the window up afterwards.
'
' The window lives here rather than in a library, because a window declared
' in a library cannot be reached (docs/findings.md); so the program carries
' its own drive-through as `--self-test`, which `make test` compares with
' tests/app.out.
'
' Env:   SCIFI_STORIES   where new stories go (default ~/stories)
'        SCIFI_STYLE     the style library (default <stories>/.style)
'        SCIFI_SETTINGS  the settings file (default
'                        ~/.config/scifi-writer/settings.md)
'        SCIFI_PROVIDER, SCIFI_OLLAMA_URL, SCIFI_OLLAMA_MODEL,
'        SCIFI_CLAUDE_MODEL  over the settings file

load http
load story from "story.bas"
load packet from "packet.bas"
load model from "model.bas"
load measure from "measure.bas"
load patterns from "patterns.bas"
load style from "style.bas"
load critique from "critique.bas"
load book from "book.bas"
load vcs from "vcs.bas"
load gpdf

window writer( title: "scifi-writer", width: 1200, height: 760 )

    menu "File"
        item act_new(  label: "New story...",  shortcut: "Ctrl+N" )
        item act_open( label: "Open story...", shortcut: "Ctrl+O" )
        separator()
        item act_save( label: "Save", shortcut: "Ctrl+S", enabled: false )
        separator()
        item act_quit( label: "Quit", shortcut: "Ctrl+Q" )
    end menu

    menu "Story"
        item act_compile( label: "Compile the book", shortcut: "Ctrl+B" )
        separator()
        item act_git( label: "Keep its history in git", enabled: false )
    end menu

    menu "Chapter"
        item act_new_chapter( label: "Start this chapter's file", enabled: false )
        separator()
        item act_draft(   label: "Draft from its beats", shortcut: "Ctrl+D" )
        item act_critique( label: "Critique it" )
        item act_revise(  label: "Revise with the ticked items" )
        item act_compare( label: "Compare with the saved text" )
        item act_discard( label: "Discard the revision" )
        separator()
        item act_restore( label: "Bring back the previous version" )
    end menu

    menu "View"
        item act_preview( label: "Preview", shortcut: "Ctrl+P" )
    end menu

    menu "Style"
        item act_install( label: "Install the starter excerpts" )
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
                button draft_btn( text: "Draft from its beats" )
                stretch()
                progress working( label: "", max: 0 )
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
                    text crit_head( label: "Choose a chapter to check its prose." )
                    row
                        button critique_btn( text: "Critique" )
                        button revise_btn(   text: "Revise with the ticked" )
                        stretch()
                        button compare_btn(  text: "Compare" )
                        button discard_btn(  text: "Discard" )
                    end row
                    tabs crit_tabs
                        tab "Items"
                            table items to edit item_rows
                                field ticked( label: "✓" )
                                field name( label: "Item" )
                            end table
                            markdown item_view()
                        end tab
                        tab "Patterns"
                            table matches to show match_rows
                                field where( label: "Line" )
                                field found( label: "Found" )
                                field what(  label: "Pattern" )
                            end table
                        end tab
                        tab "Measures"
                            table measures to show measure_rows
                                field measure( label: "Measure" )
                                field value(   label: "Value" )
                                field target(  label: "Target" )
                            end table
                        end tab
                    end tabs
                end tab
                tab "Style"
                    text style_head( label: "" )
                    table authors to show author_rows
                        field name(     label: "Author" )
                        field excerpts( label: "Passages" )
                        field studied(  label: "Traits" )
                    end table
                    row
                        button study(        text: "Study" )
                        button use_author(   text: "Add to this story" )
                        button take_targets( text: "Take its targets" )
                        button edit_traits(  text: "Edit traits" )
                    end row
                    markdown traits_view()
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

    on act_draft.pressed
        draft_chapter()
    end on

    on draft_btn.pressed
        draft_chapter()
    end on

    on act_restore.pressed
        restore_previous()
    end on

    on act_git.pressed
        start_git()
    end on

    on act_compile.pressed
        compile_book()
    end on

    on critique_btn.pressed
        critique_chapter()
    end on

    on act_critique.pressed
        critique_chapter()
    end on

    ' A box ticked or unticked in the table is written to the critique file.
    on items.changed
        sync_ticks()
    end on

    on items.chosen
        show_item()
    end on

    on revise_btn.pressed
        revise_chapter()
    end on

    on act_revise.pressed
        revise_chapter()
    end on

    on compare_btn.pressed
        show_compare()
    end on

    on act_compare.pressed
        show_compare()
    end on

    on discard_btn.pressed
        discard_revision()
    end on

    on act_discard.pressed
        discard_revision()
    end on

    on act_install.pressed
        install_starter()
    end on

    on authors.chosen
        show_author()
    end on

    on study.pressed
        study_author()
    end on

    on use_author.pressed
        use_author()
    end on

    on take_targets.pressed
        take_targets()
    end on

    on edit_traits.pressed
        edit_traits()
    end on

    on matches.chosen
        go_to_match(writer.selected("matches"))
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
    ' Its history in git, by default, when git is installed.
    kept = ""
    if lower(g.cfg.git) != "no" and vcs.available() then
        got = vcs.init(path, "Start the story")
        kept = (" Its history is kept in git." if got.ok else " Git could not keep its history: " + got.error)
    end if
    open_story(path)
    if kept != "" then
        tell(trim(writer.read("msg") + kept))
    end if
    return nothing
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
    for each p in story_patterns().problems
        shown = append(shown, { where: "patterns.md:" + string(p.line), what: p.what,
                                path: "patterns.md", line: p.line })
    end for
    g.story.style = story_style()
    for each p in g.story.style.problems
        shown = append(shown, { where: "style.md:" + string(p.line), what: p.what,
                                path: "style.md", line: p.line })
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
        writer.set("prose", "caret", { line: p.line, column: 1 })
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
    commit_story("Start chapter " + planned.number)
    return nothing
end function

' ---------------------------------------------------------------- the editor

function show_part(at)
    if is_unknown(at) or g.folder = "" then
        return nothing
    end if
    g.comparing = false
    keep_current()
    row = rows[at]
    g.loading = true
    if row.path = "" then
        g.current = ""
        g.disk = ""
        writer.write("prose", planned_text(row) if row.kind = "planned" else "(" + row.label + " is a heading. Choose a file under it in the tree to read or edit it.)")
        writer.set("prose", "read_only", true)
        writer.write("file_label", row.label)
    else
        g.current = row.path
        g.disk = read(join_path(g.folder, row.path))
        writer.write("prose", unsaved_text(row.path, g.disk))
        writer.set("prose", "read_only", false)
    end if
    if g.draft.path != "" and row.path = g.draft.path then
        writer.write("prose", draft_preview())
        g.draft.shown = len(g.talk.text)
        writer.set("prose", "read_only", true)
    end if
    g.loading = false
    if g.previewing then
        writer.set("preview", "text", story.body(writer.read("prose")))
    end if
    update_marks()
    analyse()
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
    return text + chr(10) + "To write it: Draft from its beats (the button below, or Ctrl+D) has the model draft it; Chapter > Start this chapter's file starts an empty file to write it yourself." + chr(10)
end function

' Hold the memo's text against the file it came from: kept in `g.unsaved`
' while it differs from the disk, dropped again when it matches.
function keep_current()
    if g.current = "" or g.current = g.draft.path then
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
        writer.write("file_label", shown_path(g.current) + (" •" if dirty else ""))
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
    writer.set("act_git", "enabled", g.folder != "" and not vcs.is_repo(g.folder) and vcs.available())
    at = writer.selected("parts")
    writer.set("act_new_chapter", "enabled", not is_unknown(at) and count(rows) > at and rows[at].kind = "planned")
    return nothing
end function

function save_current()
    if g.current = "" then
        return nothing
    end if
    text = writer.read("prose")
    kept = ""
    if g.revision.path != "" and g.revision.path = g.current then
        ' Keeping a revision: the text it replaces goes to .history first.
        kept = story.keep(g.folder, g.current, read(file_of(g.current)))
    end if
    done = write({file}file_of(g.current), text)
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
    ' A library file is not in the tree, and choosing a row would leave it.
    if not starts_with(g.current, "/") then
        writer.select("parts", at)
    end if
    tell("Saved " + shown_path(g.current) + ".")
    if not starts_with(g.current, "/") then
        commit_story("Save " + g.current)
    end if
    update_marks()
    analyse()
    if starts_with(g.current, "/") then
        refresh_authors()
    end if
    if kept != "" then
        g.draft = { path: g.current, number: g.revision.number, old: "", words: 0, kept: kept, done: "Revised" }
        g.revision = { path: "", number: "" }
        start_summary(text)
    end if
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
        if starts_with(u.path, "/") then
            ' A file from the style library keeps its own .history beside it.
            g.stashed = append(g.stashed, story.stash(directory_name(u.path), file_name(u.path), u.text))
        else
            g.stashed = append(g.stashed, story.stash(g.folder, u.path, u.text))
        end if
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
          kind: p.kind, packet: p,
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
    show_bar(g.draft.words if (t.kind = "draft" or t.kind = "revise") else 0)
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
    if not is_unknown(g.checking.child) then
        check_epub()
    end if
    if not g.talk.busy then
        return nothing
    end if
    working()
    if g.talk.provider = "mock" then
        took = 0
        while took < 3 and count(g.talk.pieces) > 0
            g.talk.text = g.talk.text + g.talk.pieces[0]
            g.talk.pieces = _rest(g.talk.pieces)
            took = took + 1
        end while
        progress()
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
            progress()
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
        progress()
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
    hide_bar()
    if not is_unknown(g.talk.handle) then
        released = g.talk.handle.release()
    end if
    if not is_unknown(g.talk.child) then
        released = g.talk.child.release()
    end if
    g.talk.handle = unknown
    g.talk.child = unknown
    if g.talk.kind = "draft" then
        finish_draft(note)
    else if g.talk.kind = "summary" then
        finish_summary(note)
    else if g.talk.kind = "study" then
        finish_study(note)
    else if g.talk.kind = "critique" then
        finish_critique(note)
    else if g.talk.kind = "revise" then
        finish_revise(note)
    else
        g.chat = append(g.chat, { role: "assistant", content: g.talk.text,
                                  about: g.talk.label, note: note })
        show_chat()
        if note = "" then
            tell("Answered.")
        else if note != "stopped" then
            tell(note)
        end if
    end if
    busy_marks()
    packet_if_shown()
    return nothing
end function

' While a request runs, the bar in the status line moves: a draft or a
' revision by its words against the chapter's length, anything else as
' busy. The line above the editor says how far a draft has got.
function working()
    g.spin = g.spin + 1
    if mod(g.spin, 5) != 0 then
        return nothing
    end if
    words = story.words(g.talk.text)
    if g.bar > 0 then
        writer.write("working", words)
    end if
    if (g.talk.kind = "draft" or g.talk.kind = "revise") and g.current = g.draft.path then
        doing = "drafting" if g.talk.kind = "draft" else "revising"
        writer.write("file_label", g.draft.path + " · " + doing + " with " + g.talk.label + ", " + string(words) + " of about " + string(g.draft.words) + " words")
    end if
    return nothing
end function

' The bar shown for a request starting (`steps` words, or 0 for busy), or
' hidden when none runs.
function show_bar(steps)
    g.bar = steps
    writer.set("working", "max", steps)
    writer.write("working", 0)
    writer.set("working", "visible", true)
    return nothing
end function

function hide_bar()
    g.bar = 0
    writer.set("working", "visible", false)
    return nothing
end function

' What has arrived so far, shown where it belongs.
function progress()
    if g.talk.kind = "chat" then
        show_chat()
    else if (g.talk.kind = "draft" or g.talk.kind = "revise") and g.current = g.draft.path then
        ' Only what is new is appended: the editor keeps its view, following
        ' the end, or staying where the author scrolled to read.
        g.loading = true
        if is_unknown(g.draft["shown"]) or g.draft.shown > len(g.talk.text) then
            writer.write("prose", draft_preview())
        else if len(g.talk.text) > g.draft.shown then
            writer.append("prose", mid(g.talk.text, g.draft.shown, len(g.talk.text) - g.draft.shown))
        end if
        g.loading = false
        g.draft.shown = len(g.talk.text)
    else if g.talk.kind = "study" then
        writer.set("traits_view", "text", "*Studying " + g.studying.name + "…*" + chr(10) + chr(10) + g.talk.text)
    else if g.talk.kind = "critique" then
        writer.set("item_view", "text", "*Critiquing chapter " + g.crit.number + "…*" + chr(10) + chr(10) + g.talk.text)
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
    ' A draft says for itself what stopping left behind.
    chatting = g.talk.kind = "chat"
    finish_talk("stopped")
    if why != "" and chatting then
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
    if g.talk.busy and g.talk.kind = "chat" then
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
        doing = "answering"
        if g.talk.kind = "draft" then
            doing = "drafting chapter " + g.draft.number
        else if g.talk.kind = "summary" then
            doing = "summarising chapter " + g.draft.number
        else if g.talk.kind = "study" then
            doing = "studying " + g.studying.name
        else if g.talk.kind = "critique" then
            doing = "critiquing chapter " + g.crit.number
        else if g.talk.kind = "revise" then
            doing = "revising chapter " + g.draft.number
        end if
        writer.set("model", "text", g.talk.label + " · " + doing + ", " + string(secs) + " s")
    else
        writer.set("model", "text", model.label(g.cfg) + " · idle")
    end if
    for each part in ["send", "act_send", "use_ollama", "use_claude", "use_mock", "act_draft", "draft_btn", "study",
                      "critique_btn", "act_critique", "revise_btn", "act_revise"]
        writer.set(part, "enabled", not busy)
    end for
    writer.set("stop_talk", "enabled", busy)
    writer.set("act_stop", "enabled", busy)
    writer.set("use_ollama", "checked", g.cfg.provider = "ollama")
    writer.set("use_claude", "checked", g.cfg.provider = "claude-code")
    writer.set("use_mock", "checked", g.cfg.provider = "mock")
    return nothing
end function

' ---------------------------------------------------------------- drafting

' Draft the chapter chosen in the tree from its beats (design §2.4). A
' planned chapter gets its file first. The draft streams into the editor,
' read-only; when it is in, the old text is kept under .history/, the file
' is written with status drafted, and a second request writes its summary.
function draft_chapter()
    if g.talk.busy then
        tell("A request is already running; Stop ends it.")
        return nothing
    end if
    at = writer.selected("parts")
    if g.folder = "" or is_unknown(at) or (rows[at].kind != "chapter" and rows[at].kind != "planned") or rows[at].number = "" then
        tell("Choose a chapter in the tree to draft.")
        return nothing
    end if
    number = rows[at].number
    heading = story.plot_chapter(g.story, number)
    if is_unknown(heading) or count(heading.beats) = 0 then
        tell("Chapter " + number + " has no beats in plot.md to draft from.")
        return nothing
    end if
    path = rows[at].path
    if rows[at].kind = "planned" then
        made = story.new_chapter(g.folder, number, heading.title, g.templates)
        if not made.ok then
            tell("Could not start the chapter: " + made.error)
            return nothing
        end if
        reread()
        path = made.path
        writer.select("parts", row_of(path))
    end if
    if is_unsaved(path) then
        tell("Save " + path + " first, or undo its edits: the draft replaces the file.")
        return nothing
    end if
    old = read(join_path(g.folder, path))
    had = story.words(old)
    if had > 0 then
        g.asking = true
        sure = writer.confirm("Chapter " + number + " already has " + string(had) + " words. Draft it again from its beats? The text it has now is kept in .history and Chapter > Bring back the previous version restores it.")
        g.asking = false
        if not sure then
            return nothing
        end if
    end if

    words = packet.draft_words(g.story, number)
    reply = max([g.cfg.reply_tokens, words * 2])
    keep_current()
    p = packet.draft(g.story, number, words, g.unsaved, model.context(g.cfg) - reply, reply)
    if not p.fits then
        show_packet(p)
        tell("The draft's packet is too big for " + model.label(g.cfg) + ", even cut back: see the Packet tab.")
        return nothing
    end if
    g.draft = { path: path, number: number, old: old, words: words, kept: "", done: "Drafted" }
    failed = start_request(p)
    if failed != "" then
        g.draft.path = ""
        tell(failed)
        return nothing
    end if
    if g.current = path then
        writer.set("prose", "read_only", true)
        progress()
    end if
    busy_marks()
    packet_if_shown()
    tell("Drafting chapter " + number + " from its beats, about " + string(words) + " words.")
    return nothing
end function

' The chapter as it will be: its front matter with the draft so far.
function draft_preview()
    return story.with_body(g.draft.old, g.talk.text, {})
end function

function finish_draft(note)
    body = clean_draft(g.talk.text)
    if note = "" and body = "" then
        note = "the model sent no prose"
    end if
    if note != "" then
        path = g.draft.path
        g.draft.path = ""
        reload_current(path)
        tell(("Stopped" if note = "stopped" else "The draft failed: " + note) + "; chapter " + g.draft.number + " is as it was.")
        return nothing
    end if
    g.draft.kept = story.keep(g.folder, g.draft.path, g.draft.old)
    text = story.with_body(g.draft.old, body, { status: "drafted", words: string(story.words(body)) })
    done = write({file}join_path(g.folder, g.draft.path), text)
    g.talk.text = body
    start_summary(text)
    return nothing
end function

' Ask for the summary of the chapter in g.draft, just written to disk as
' `text`; the chapter stays read-only until it is in.
function start_summary(text)
    reply = 300
    p = packet.summary(g.story, g.draft.path, g.draft.number, text, model.context(g.cfg) - reply, reply)
    failed = start_request(p)
    if failed != "" then
        finish_summary(failed)
        return nothing
    end if
    if g.current = g.draft.path then
        writer.set("prose", "read_only", true)
    end if
    busy_marks()
    tell(g.draft.done + " chapter " + g.draft.number + "; writing its summary.")
    return nothing
end function

function finish_summary(note)
    path = g.draft.path
    file = join_path(g.folder, path)
    text = read(file)
    summary = trim(replace(replace(g.talk.text, chr(13), ""), chr(10), " "))
    while starts_with(summary, chr(34)) and ends_with(summary, chr(34)) and len(summary) > 1
        summary = trim(mid(summary, 1, len(summary) - 2))
    end while
    if note = "" and summary != "" then
        done = write({file}file, story.with_body(text, story.body(text), { summary: summary }))
    end if
    g.draft.path = ""
    reread()
    writer.select("parts", row_of(path))
    reload_current(path)
    said = g.draft.done + " chapter " + g.draft.number + ": " + string(story.words(read(file))) + " words. The text it had is kept as " + g.draft.kept + "."
    if note = "stopped" then
        said = said + " The summary was stopped."
    else if note != "" then
        said = said + " The summary failed: " + note
    end if
    tell(said)
    commit_story(g.draft.done + " chapter " + g.draft.number + ", by " + g.talk.label)
    return nothing
end function

' A draft as the chapter's body: a heading or a code fence the model put
' round it is taken off, since the file has its own title.
function clean_draft(text)
    lines = split(replace(trim(text), chr(13), ""), chr(10))
    while count(lines) > 0 and (starts_with(trim(lines[0]), "#") or starts_with(trim(lines[0]), "```") or trim(lines[0]) = "")
        lines = _rest(lines)
    end while
    while count(lines) > 0 and (starts_with(trim(lines[count(lines) - 1]), "```") or trim(lines[count(lines) - 1]) = "")
        lines = remove(lines, count(lines) - 1)
    end while
    return trim(join(lines, chr(10)))
end function

' Show a file afresh from the disk, if it is the one in the editor.
function reload_current(path)
    if g.current != path then
        return nothing
    end if
    g.loading = true
    g.disk = read(join_path(g.folder, path))
    writer.write("prose", g.disk)
    writer.set("prose", "read_only", false)
    g.loading = false
    keep_current()
    update_marks()
    analyse()
    return nothing
end function

' Put the newest kept version that differs from the editor's text back in
' the editor, unsaved: Save keeps it, and the text it replaces is still on
' disk until then.
function restore_previous()
    if g.current = "" or g.current = g.draft.path then
        tell("Choose a file to bring back an earlier version of.")
        return nothing
    end if
    now_text = writer.read("prose")
    for each v in story.versions(g.folder, g.current)
        text = read(join_path(g.folder, v))
        if text != now_text then
            writer.write("prose", text)
            update_marks()
            analyse()
            tell("Brought back the version kept as " + v + "; Save keeps it.")
            return nothing
        end if
    end for
    tell("No earlier version of " + g.current + " is kept.")
    return nothing
end function

' ---------------------------------------------------------------- critique

' The story's patterns: its patterns.md, or the defaults when it has none.
function story_patterns()
    file = join_path(g.folder, "patterns.md")
    if g.folder != "" and exists(file) then
        return merge(patterns.read_patterns(read(file)), { source: "patterns.md" })
    end if
    got = patterns.read_patterns(read(join_path(g.templates, "patterns.md")))
    return { patterns: got.patterns, problems: [], source: "the default patterns" }
end function

' The pattern check and the measured traits of the chapter in the editor,
' in the Critique tab, with each match highlighted in the editor.
function analyse()
    while count(match_rows) > 0
        remove(match_rows, count(match_rows) - 1)
    end while
    while count(measure_rows) > 0
        remove(measure_rows, count(measure_rows) - 1)
    end while
    g.matches = []
    if g.current = "" or not starts_with(g.current, "chapters/") or g.current = g.draft.path then
        writer.write("crit_head", "Choose a chapter to check its prose.")
        writer.highlight_text("prose", [])
    else
        text = writer.read("prose")
        pats = story_patterns()
        g.matches = patterns.check(pats.patterns, text)
        for each f in g.matches
            append(match_rows, { where: string(f.line), what: f.what, found: f.found })
        end for
        names = []
        for each c in g.story.characters
            names = append(names, c.name)
        end for
        m = measure.measures(text, names)
        rows_now = measure.rows(m)
        for each c in style.against(m, g.story.style.targets)
            label = target_row(c.key)
            for i = 0 to count(rows_now) - 1
                if rows_now[i].measure = label then
                    rows_now[i].target = default(rows_now[i]["target"], "") + ("; " if default(rows_now[i]["target"], "") != "" else "") + target_text(c)
                end if
            end for
        end for
        for each r in rows_now
            append(measure_rows, merge({ target: "" }, r))
        end for
        n = count(g.matches)
        writer.write("crit_head", file_name(g.current) + ": " + ("no pattern matches" if n = 0 else string(n) + " pattern match" + ("" if n = 1 else "es")) + ", checked against " + pats.source + ".")
        ranges = []
        for each f in g.matches
            ranges = append(ranges, { line: f.line, column: f.column, line2: f.line2, column2: f.column2 })
        end for
        writer.highlight_text("prose", ranges)
    end if
    load_items()
    drew = writer.refresh("matches")
    drew = writer.refresh("measures")
    writer.invoke("matches", "fit_columns")
    writer.invoke("measures", "fit_columns")
    return nothing
end function

' Choosing a match selects it in the editor.
function go_to_match(at)
    if is_unknown(at) or at >= count(g.matches) then
        return nothing
    end if
    f = g.matches[at]
    writer.set("prose", "selection", { line: f.line, column: f.column, line2: f.line2, column2: f.column2 })
    return nothing
end function

' ---------------------------------------------------------------- critique and revise

' The chapter in the editor, if it is one: { path, number, title } or unknown.
function current_chapter()
    if g.current = "" or not starts_with(g.current, "chapters/") then
        return unknown
    end if
    for each c in g.story.chapters
        if c.path = g.current then
            return { path: c.path, number: c.number, title: c.title }
        end if
    end for
    return unknown
end function

' The current chapter's critique items, in the Items table.
function load_items()
    g.loading_items = true
    while count(item_rows) > 0
        remove(item_rows, count(item_rows) - 1)
    end while
    g.items = []
    c = current_chapter()
    if not is_unknown(c) then
        file = join_path(g.folder, critique.file_for(c.path))
        if exists(file) then
            g.items = critique.read_items(read(file))
        end if
    end if
    for each it in g.items
        append(item_rows, { ticked: it.on, name: it.name })
    end for
    drew = writer.refresh("items")
    g.loading_items = false
    if is_unknown(c) then
        writer.set("item_view", "text", "")
    else if count(g.items) = 0 then
        writer.set("item_view", "text", "*No critique of chapter " + c.number + " yet: Critique asks the model for one.*")
    else
        n = 0
        for each it in g.items
            if it.on then
                n = n + 1
            end if
        end for
        writer.set("item_view", "text", "*" + string(count(g.items)) + " items, " + string(n) + " ticked. Choose one to read it; tick its box (or press Space) to revise with it.*")
    end if
    return nothing
end function

function show_item()
    at = writer.selected("items")
    if is_unknown(at) or at >= count(g.items) then
        return nothing
    end if
    it = g.items[at]
    writer.set("item_view", "text", ("✓ " if it.on else "") + "**" + it.name + "**" + chr(10) + chr(10) + it.text)
    return nothing
end function

' The boxes in the Items table written to the critique file, which stays
' the record. Anything else edited in the table (an item's name) is put back
' as the file has it: edit the file to change an item.
function sync_ticks()
    c = current_chapter()
    if g.loading_items or is_unknown(c) then
        return nothing
    end if
    file = join_path(g.folder, critique.file_for(c.path))
    text = read(file)
    flipped = false
    for i = 0 to min([count(item_rows), count(g.items)]) - 1
        v = writer.cell("items", i, "ticked")
        if type(v) = "boolean" and v != g.items[i].on then
            text = critique.toggle(text, g.items[i].line)
            flipped = true
        end if
    end for
    at = writer.selected("items")
    if flipped then
        done = write({file}file, text)
    end if
    load_items()
    if not is_unknown(at) and at < count(g.items) then
        writer.select("items", at)
        show_item()
    end if
    return nothing
end function

' Ask the model to critique the chapter in the editor (design §2.5).
function critique_chapter()
    if g.talk.busy then
        tell("A request is already running; Stop ends it.")
        return nothing
    end if
    c = current_chapter()
    if is_unknown(c) then
        tell("Choose a chapter to critique.")
        return nothing
    end if
    if story.words(writer.read("prose")) = 0 then
        tell("Chapter " + c.number + " has no prose to critique yet.")
        return nothing
    end if
    keep_current()
    reply = 1200
    p = packet.critique(g.story, c.number, g.unsaved, model.context(g.cfg) - reply, reply)
    if not p.fits then
        show_packet(p)
        tell("The critique's packet is too big for " + model.label(g.cfg) + ", even cut back: see the Packet tab.")
        return nothing
    end if
    g.crit = { path: c.path, number: c.number, title: c.title, file: critique.file_for(c.path) }
    failed = start_request(p)
    if failed != "" then
        tell(failed)
        return nothing
    end if
    writer.set("crit_tabs", "index", 0)
    busy_marks()
    packet_if_shown()
    tell("Critiquing chapter " + c.number + ".")
    return nothing
end function

function finish_critique(note)
    if note != "" then
        load_items()
        tell(("Stopped" if note = "stopped" else "The critique failed: " + note) + "; the chapter's critique is as it was.")
        return nothing
    end if
    found = style.suggestions(g.talk.text)
    if count(found) = 0 then
        writer.set("item_view", "text", "*The answer named no points in the form asked for, so nothing was written. It said:*" + chr(10) + chr(10) + g.talk.text)
        tell("The model's answer had no points in the form - **Name**: text; nothing was written.")
        return nothing
    end if
    file = join_path(g.folder, g.crit.file)
    kept = ""
    if exists(file) then
        kept = story.keep(g.folder, g.crit.file, read(file))
    end if
    made = make_dir(directory_name(file), { parents: true })
    matches = g.matches if g.current = g.crit.path else []
    done = write({file}file, critique.items_file(g.crit.number, g.crit.title, g.talk.label, mid(string(now()), 0, 10), found, matches))
    load_items()
    commit_story("Critique of chapter " + g.crit.number + ", by " + g.talk.label)
    tell("Critiqued chapter " + g.crit.number + ": " + string(count(found)) + " points" + (" and " + string(count(matches)) + " pattern matches" if count(matches) > 0 else "") + ", in " + g.crit.file + ". Tick the ones to act on, then Revise." + (" The last critique is kept as " + kept + "." if kept != "" else ""))
    return nothing
end function

' Revise the chapter with its ticked items (design §2.6). The revision
' arrives in the editor as an unsaved edit: Compare shows what changed,
' Save keeps it (the text it replaces going to .history), Discard drops it.
function revise_chapter()
    if g.talk.busy then
        tell("A request is already running; Stop ends it.")
        return nothing
    end if
    c = current_chapter()
    if is_unknown(c) then
        tell("Choose a chapter to revise.")
        return nothing
    end if
    ticked = []
    for each it in g.items
        if it.on then
            ticked = append(ticked, it)
        end if
    end for
    if count(ticked) = 0 then
        tell("Tick the critique items to revise with first.")
        return nothing
    end if
    if is_unsaved(c.path) then
        tell("Save or discard the edits to " + c.path + " first: the revision is made from the saved text.")
        return nothing
    end if
    old = read(join_path(g.folder, c.path))
    words = story.words(old)
    reply = max([g.cfg.reply_tokens, words * 2])
    p = packet.revise(g.story, c.number, ticked, words, g.unsaved, model.context(g.cfg) - reply, reply)
    if not p.fits then
        show_packet(p)
        tell("The revision's packet is too big for " + model.label(g.cfg) + ", even cut back: see the Packet tab.")
        return nothing
    end if
    g.draft = { path: c.path, number: c.number, old: old, words: words, kept: "", done: "Revised" }
    failed = start_request(p)
    if failed != "" then
        g.draft.path = ""
        tell(failed)
        return nothing
    end if
    writer.set("prose", "read_only", true)
    progress()
    busy_marks()
    packet_if_shown()
    tell("Revising chapter " + c.number + " with " + string(count(ticked)) + " item" + ("" if count(ticked) = 1 else "s") + ".")
    return nothing
end function

function finish_revise(note)
    path = g.draft.path
    body = clean_draft(g.talk.text)
    if note = "" and body = "" then
        note = "the model sent no prose"
    end if
    g.draft.path = ""
    if note != "" then
        reload_current(path)
        tell(("Stopped" if note = "stopped" else "The revision failed: " + note) + "; chapter " + g.draft.number + " is as it was.")
        return nothing
    end if
    text = story.with_body(g.draft.old, body, { status: "revised", words: string(story.words(body)) })
    g.revision = { path: path, number: g.draft.number }
    if g.current = path then
        writer.set("prose", "read_only", false)
        ' Written as an edit, so the editor holds it unsaved.
        writer.write("prose", text)
        keep_current()
        update_marks()
        analyse()
        show_compare()
    else
        g.unsaved = append(g.unsaved, { path: path, text: text })
        update_marks()
    end if
    tell("Revised chapter " + g.draft.number + ". Compare shows what changed; Save keeps the revision (the saved text going to .history), Discard puts the saved text back.")
    return nothing
end function

' The editor's text against the saved file, in the preview pane: struck
' through what goes, in bold what comes.
function show_compare()
    if g.current = "" then
        tell("Choose a file to compare.")
        return nothing
    end if
    d = critique.differences(story.body(g.disk), story.body(writer.read("prose")))
    head = "*Against the saved text: " + string(d.changed) + " paragraph" + ("" if d.changed = 1 else "s") + " changed, " + string(d.added) + " added, " + string(d.removed) + " removed, " + string(d.kept) + " the same. Edit goes back to the text.*"
    g.previewing = true
    g.comparing = true
    writer.set("preview", "text", head + chr(10) + chr(10) + d.markdown)
    writer.set("prose", "visible", false)
    writer.set("preview", "visible", true)
    writer.set("toggle", "text", "Edit")
    return nothing
end function

' Put the saved text back over a revision (or any edit) in the editor.
function discard_revision()
    if g.current = "" or not is_unsaved(g.current) then
        tell("There is nothing unsaved to discard.")
        return nothing
    end if
    writer.write("prose", g.disk)
    keep_current()
    if g.revision.path = g.current then
        g.revision = { path: "", number: "" }
    end if
    if g.previewing then
        toggle_preview()
    end if
    update_marks()
    analyse()
    tell("Discarded; " + g.current + " is as saved.")
    return nothing
end function

' ---------------------------------------------------------------- history in git

' Commit the story's changes, if it is a git repository of its own. A
' commit that fails says so after whatever the status line already says.
function commit_story(message)
    if g.folder = "" or not vcs.is_repo(g.folder) then
        return nothing
    end if
    got = vcs.commit(g.folder, message)
    if not got.ok then
        tell(trim(writer.read("msg") + " Git did not commit it: " + got.error))
    end if
    return nothing
end function

' Make the open story a git repository (Story > Keep its history in git).
function start_git()
    if g.folder = "" or vcs.is_repo(g.folder) then
        return nothing
    end if
    if not vcs.available() then
        tell("Git is not installed here.")
        return nothing
    end if
    got = vcs.init(g.folder, "Keep the story's history in git")
    update_marks()
    tell(("The story's history is kept in git from now on, in " + g.folder + "/.git." if got.ok else "Git could not keep its history: " + got.error))
    return nothing
end function

' ---------------------------------------------------------------- compiling

' Compile the story into build/ (design §7): the manuscript, the PDF and the
' EPUB, from the saved chapters in plot order. epubcheck, when it is
' installed, checks the EPUB in the background and adds its verdict.
function compile_book()
    if g.folder = "" then
        tell("Open a story first.")
        return nothing
    end if
    if count(g.unsaved) > 0 then
        tell("Save first: compiling uses the saved files, and " + ("one file has" if count(g.unsaved) = 1 else string(count(g.unsaved)) + " files have") + " unsaved edits.")
        return nothing
    end if
    b = book.gather(g.story)
    if count(b.chapters) = 0 then
        tell("There is no chapter file to compile yet.")
        return nothing
    end if
    if is_unknown(g.faces) then
        g.faces = book.faces(book.font_dirs())
    end if
    cannot = book.unwritable(b, g.faces)
    if cannot != "" then
        tell("Not compiled: " + cannot + ".")
        return nothing
    end if
    build = join_path(g.folder, "build")
    made = make_dir(build, { parents: true })
    done = write({file}join_path(build, "manuscript.md"), book.manuscript(b))
    d = book.pdf(b, g.faces, (unknown if g.testing else now()))
    done = gpdf.save(d, join_path(build, "book.pdf"))
    stamp = replace(mid(string(now()), 0, 19), " ", "T") + "Z"
    done = zip.write({file}join_path(build, "book.epub"), book.epub(b, ("2026-01-01T00:00:00Z" if g.testing else stamp)))
    said = "Compiled " + string(count(b.chapters)) + " chapter" + ("" if count(b.chapters) = 1 else "s") + ", " + string(b.words) + " words, into build/: manuscript.md, book.pdf (" + string(gpdf.page_count(d)) + " pages, " + g.faces.name + "), book.epub."
    for each m in b.missing
        said = said + " Not in it: " + m + ", which has no file."
    end for
    for each p in b.left_out
        said = said + " Left out: " + p + ", which no plot heading names."
    end for
    tell(said)
    start_epubcheck(join_path(build, "book.epub"), said)
    return nothing
end function

function start_epubcheck(file, said)
    ' The self-test's output must not depend on what is installed here.
    if g.testing or not is_unknown(g.checking.child) or is_unknown(process.which("epubcheck")) then
        return nothing
    end if
    g.checking = { child: process.start({ command: "epubcheck", args: [file] }), out: "", said: said }
    return nothing
end function

' Read the running epubcheck, from the pump; its verdict joins the message.
function check_epub()
    st = g.checking.child.poll()
    got = g.checking.child.read()
    g.checking.out = g.checking.out + got.stdout + got.stderr
    if st.running then
        return nothing
    end if
    released = g.checking.child.release()
    done = write({file}join_path(join_path(g.folder, "build"), "epubcheck.txt"), g.checking.out)
    verdict = "epubcheck found no errors or warnings."
    if find(g.checking.out, "No errors or warnings detected") = nothing then
        m = match(g.checking.out, "Messages: ([0-9]+) fatals? / ([0-9]+) errors? / ([0-9]+) warnings?")
        verdict = "epubcheck: " + (m.groups[0] + " fatal, " + m.groups[1] + " errors, " + m.groups[2] + " warnings" if not is_unknown(m) else "see build/epubcheck.txt") + " (build/epubcheck.txt)."
    end if
    if writer.read("msg") = g.checking.said then
        tell(g.checking.said + " " + verdict)
    end if
    g.checking = { child: unknown, out: "", said: "" }
    return nothing
end function

' ---------------------------------------------------------------- style

' A path as the window shows it: a story file relative, a library file
' with the home folder as ~.
function shown_path(path)
    home = default(env("HOME"), "")
    if home != "" and starts_with(path, home + "/") then
        return "~" + mid(path, len(home), len(path))
    end if
    return path
end function

' The file a path names: relative to the story, or absolute (the library).
function file_of(path)
    if starts_with(path, "/") then
        return path
    end if
    return join_path(g.folder, path)
end function

' The story's style.md resolved against the library: what a draft is sent
' for it, its targets and its problems. `text` is "" with no style.md.
function story_style()
    file = join_path(g.folder, "style.md")
    if g.folder = "" or not exists(file) then
        return { text: "", how: "", targets: [], problems: [] }
    end if
    st = style.read_style(unsaved_text("style.md", read(file)))
    r = style.resolve(st, g.lib)
    how = string(count(r.traits)) + " trait" + ("" if count(r.traits) = 1 else "s") + " and " + string(count(st.targets)) + " target" + ("" if count(st.targets) = 1 else "s") + ", by description"
    return { text: style.sent(st, r.traits), how: how, targets: st.targets, problems: r.problems }
end function

function target_row(key)
    rows_for = { sentence_mean: "Sentence length", sentence_spread: "Sentence length",
                 paragraph_mean: "Paragraph length", dialogue_share: "Dialogue",
                 words_per_line: "Dialogue", subject_first: "Opens with its subject",
                 adverbs_per_1000: "Adverbs" }
    return rows_for[key]
end function

function target_text(c)
    short = { sentence_mean: "length", sentence_spread: "spread", paragraph_mean: "length",
              dialogue_share: "share", words_per_line: "per line", subject_first: "share",
              adverbs_per_1000: "per 1,000" }
    return short[c.key] + " " + c.target + ": " + (c.verdict if c.verdict = "within" else c.verdict + " ⚠")
end function

' The authors in the library, in the Style tab.
function refresh_authors()
    g.authors = style.authors(g.lib)
    while count(author_rows) > 0
        remove(author_rows, count(author_rows) - 1)
    end while
    for each a in g.authors
        append(author_rows, { name: a.name, excerpts: string(count(a.excerpts)),
                              studied: (string(count(style.read_traits(read(a.traits)).traits)) + " traits" if a.traits != "" else "not studied") })
    end for
    drew = writer.refresh("authors")
    writer.invoke("authors", "fit_columns")
    if count(g.authors) = 0 then
        writer.write("style_head", "The style library at " + shown_path(g.lib) + " is empty: Style > Install the starter excerpts, or put passages in sources/<author>/.")
    else
        writer.write("style_head", "The style library at " + shown_path(g.lib) + ": " + string(count(g.authors)) + " author" + ("" if count(g.authors) = 1 else "s") + ".")
    end if
    return nothing
end function

function chosen_author()
    at = writer.selected("authors")
    if is_unknown(at) or at >= count(g.authors) then
        tell("Choose an author in the Style tab first.")
        return unknown
    end if
    return g.authors[at]
end function

' The chosen author's traits, or what there is to study.
function show_author()
    at = writer.selected("authors")
    if is_unknown(at) or at >= count(g.authors) then
        writer.set("traits_view", "text", "")
        return nothing
    end if
    a = g.authors[at]
    if a.traits != "" then
        writer.set("traits_view", "text", story.body(read(a.traits)))
    else
        names = []
        for each p in a.excerpts
            names = append(names, file_name(p))
        end for
        writer.set("traits_view", "text", "*" + a.name + " has not been studied yet.* Study measures these passages and asks the model to name their traits:" + chr(10) + chr(10) + "- " + join(names, chr(10) + "- "))
    end if
    return nothing
end function

function install_starter()
    n = style.install(g.examples, g.lib)
    refresh_authors()
    tell(("Installed " + string(n) + " public-domain passages in " + shown_path(g.lib) + ".") if n > 0 else "The starter passages are already in the library.")
    return nothing
end function

' Study an author: measure their passages here, and ask the model to name
' and describe their traits (design §5a). The traits file is written when
' the answer is in.
function study_author()
    a = chosen_author()
    if is_unknown(a) then
        return nothing
    end if
    if g.talk.busy then
        tell("A request is already running; Stop ends it.")
        return nothing
    end if
    if count(a.excerpts) = 0 then
        tell(a.name + " has no passages in " + shown_path(join_path(join_path(g.lib, "sources"), a.slug)) + " to study.")
        return nothing
    end if
    passages = []
    for each p in a.excerpts
        passages = append(passages, { part: file_name(p), text: read(p) })
    end for
    reply = 1200
    p = packet.study(a.name, passages, model.context(g.cfg) - reply, reply)
    if not p.fits then
        tell("Even one of " + a.name + "'s passages is too big for " + model.label(g.cfg) + ".")
        return nothing
    end if
    g.studying = a
    failed = start_request(p)
    if failed != "" then
        tell(failed)
        return nothing
    end if
    busy_marks()
    packet_if_shown()
    tell("Studying " + a.name + ": measuring the passages, and asking " + model.label(g.cfg) + " to describe them.")
    return nothing
end function

function finish_study(note)
    a = g.studying
    if note != "" then
        show_author()
        tell(("Stopped" if note = "stopped" else "The study failed: " + note) + "; " + a.name + "'s traits are as they were.")
        return nothing
    end if
    found = style.suggestions(g.talk.text)
    if count(found) = 0 then
        writer.set("traits_view", "text", "*The answer named no traits in the form asked for, so nothing was written. It said:*" + chr(10) + chr(10) + g.talk.text)
        tell("The model's answer had no traits in the form - **Name**: description; nothing was written.")
        return nothing
    end if
    dir = join_path(g.lib, "traits")
    made = make_dir(dir, { parents: true })
    file = join_path(dir, a.slug + ".md")
    kept = ""
    if exists(file) then
        ' Studying again replaces the traits, so the old file is kept.
        kept = story.keep(dir, a.slug + ".md", read(file))
    end if
    m = style.measured(a.excerpts)
    done = write({file}file, style.traits_file(a.name, a.excerpts, m, found, mid(string(now()), 0, 10)))
    refresh_authors()
    for i = 0 to count(g.authors) - 1
        if g.authors[i].slug = a.slug then
            writer.select("authors", i)
        end if
    end for
    show_author()
    tell("Studied " + a.name + ": " + string(count(found)) + " traits, in " + shown_path(file) + "." + (" The previous traits are kept in " + kept + "." if kept != "" else ""))
    return nothing
end function

' The story's style.md, made from the template if it has none. Returns its
' text, or unknown (having said why) when it cannot be changed now.
function style_md_text()
    if g.folder = "" then
        tell("Open a story first.")
        return unknown
    end if
    if is_unsaved("style.md") then
        tell("Save style.md first: this changes it.")
        return unknown
    end if
    file = join_path(g.folder, "style.md")
    if exists(file) then
        return read(file)
    end if
    return read(join_path(g.templates, "style.md"))
end function

' Open style.md in the editor after changing it.
function show_style_md(text, said)
    done = write({file}join_path(g.folder, "style.md"), text)
    reread()
    writer.select("parts", row_of("style.md"))
    tell(said)
    commit_story("Style: " + said)
    return nothing
end function

' Add the chosen author's traits to style.md, unticked: ticking is mixing.
function use_author()
    a = chosen_author()
    if is_unknown(a) then
        return nothing
    end if
    if a.traits = "" then
        tell(a.name + " has not been studied yet: Study first.")
        return nothing
    end if
    text = style_md_text()
    if is_unknown(text) then
        return nothing
    end if
    added = style.add_author(text, a.name, style.read_traits(read(a.traits)).traits)
    if added.added = 0 then
        tell("style.md already lists every one of " + a.name + "'s traits.")
        return nothing
    end if
    show_style_md(added.text, "Added " + string(added.added) + " of " + a.name + "'s traits to style.md, unticked: tick the ones to use.")
    return nothing
end function

' Set style.md's targets from the chosen author's measures.
function take_targets()
    a = chosen_author()
    if is_unknown(a) then
        return nothing
    end if
    if count(a.excerpts) = 0 and a.traits = "" then
        tell(a.name + " has nothing to measure.")
        return nothing
    end if
    text = style_md_text()
    if is_unknown(text) then
        return nothing
    end if
    ms = style.read_traits(read(a.traits)).measures if a.traits != "" else style.measured(a.excerpts)
    ranges = style.targets_from(ms)
    show_style_md(style.set_targets(text, ranges), "Set style.md's targets from " + a.name + "'s measures: " + join(values_of(ranges), ", ") + ".")
    return nothing
end function

function values_of(r)
    out = []
    for each k in keys(r)
        out = append(out, k + " " + r[k])
    end for
    return out
end function

' Open the chosen author's traits file in the editor, to edit, rename or
' delete traits. It is saved with Save like any file.
function edit_traits()
    a = chosen_author()
    if is_unknown(a) then
        return nothing
    end if
    if a.traits = "" then
        tell(a.name + " has not been studied yet: Study first.")
        return nothing
    end if
    keep_current()
    g.loading = true
    g.current = a.traits
    g.disk = read(a.traits)
    writer.write("prose", unsaved_text(a.traits, g.disk))
    writer.set("prose", "read_only", false)
    g.loading = false
    ' The tree keeps its row: a tree cannot be left with none chosen.
    update_marks()
    analyse()
    tell("Editing " + a.name + "'s traits; Save keeps them.")
    return nothing
end function

' ---------------------------------------------------------------- the packet

function packet_if_shown()
    if g.folder != "" and writer.read("side", "index") = 2 then
        if g.talk.busy and g.talk.kind != "chat" then
            show_packet(g.talk.packet)
        else
            show_packet(chat_packet(writer.read("ask")))
        end if
    end if
    return nothing
end function

' Show a packet: the next chat question's, or the request running now.
function show_packet(p)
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
    what = "Chat"
    if p.kind = "draft" then
        what = "Drafting chapter " + g.draft.number
    else if p.kind = "summary" then
        what = "Summarising chapter " + g.draft.number
    else if p.kind = "study" then
        what = "Studying " + g.studying.name
    else if p.kind = "critique" then
        what = "Critiquing chapter " + g.crit.number
    else if p.kind = "revise" then
        what = "Revising chapter " + g.draft.number
    end if
    head = what + ", to " + model.label(g.cfg) + ": " + packet.size_line(p) + "."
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
    print "jumped to:  " + writer.read("file_label") + " line " + string(writer.read("prose", "caret").line)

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

    print "-- draft chapter 2 from its beats, with the mock"
    g.cfg.mock_answers = join_path(here, "../tests/fixtures/mock")
    writer.set("side", "index", 3)
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    print "critique:   " + writer.read("crit_head") + " " + string(count(match_rows)) + " matches"
    writer.invoke("act_draft", "press")
    print "model:      " + writer.read("model")
    print "says:       " + writer.read("msg")
    print "read only:  " + string(writer.read("prose", "read_only")) + ", draft on " + string(writer.read("act_draft", "enabled"))
    wait until find(writer.read("prose"), "Halvorsen's office") != nothing for 10 seconds
    wait until find(writer.read("file_label"), "drafting with") != nothing for 10 seconds
    print "working:    " + replace(writer.read("file_label"), regex(", [0-9]+ of about"), ", <n> of about") + "; bar shown " + string(writer.read("working", "visible")) + ", of " + string(writer.read("working", "max"))
    print "streaming:  into the memo, title " + writer.read("writer", "title") + ", disk untouched " + string(read(join_path(demo, "chapters/02-nobody-believes-her.md")) = g.draft.old)
    writer.set("side", "index", 2)
    wait until g.talk.kind = "summary" for 10 seconds
    print "summary:    " + writer.read("model") + ", " + writer.read("msg")
    print "packet:     " + writer.read("packet_head")
    wait until g.draft.path = "" for 10 seconds
    print "says:       " + masked(writer.read("msg"))
    print "row:        " + rows[writer.selected("parts")].label
    print "shows:      " + writer.read("file_label") + ", " + writer.read("words") + ", read only " + string(writer.read("prose", "read_only")) + ", title " + writer.read("writer", "title")
    print "as on disk: " + string(writer.read("prose") = read(join_path(demo, "chapters/02-nobody-believes-her.md")))
    f = g.story.chapters[1].fields
    print "fields:     status " + f.status + ", words " + f.words
    print "summary:    " + f.summary
    print "body:       " + first_line(trim(story.body(writer.read("prose")))) + " ..."
    print "kept:       " + string(count(story.versions(demo, "chapters/02-nobody-believes-her.md"))) + " version, holding the old text " + string(read(join_path(demo, story.versions(demo, "chapters/02-nobody-believes-her.md")[0])) = g.draft.old)
    print "chat:       " + string(count(g.chat)) + " turns, bar shown " + string(writer.read("working", "visible"))
    print "-- its critique"
    print "head:       " + writer.read("crit_head")
    for i = 0 to count(match_rows) - 1
        print "  " + writer.cell("matches", i, "where") + "  " + writer.cell("matches", i, "what") + ": " + writer.cell("matches", i, "found")
    end for
    for i = 0 to count(measure_rows) - 1
        print "  " + writer.cell("measures", i, "measure") + ": " + writer.cell("measures", i, "value")
    end for
    print "highlights: " + string(count(writer.highlights("prose")))
    writer.select("matches", 1)
    print "selected:   " + writer.read("prose", "selection").text

    print "-- bring back the previous version"
    drafted = writer.read("prose")
    writer.invoke("act_restore", "press")
    print "says:       " + masked(writer.read("msg"))
    print "shows:      " + writer.read("file_label") + ", " + writer.read("words") + ", old text " + string(writer.read("prose") = g.draft.old)
    writer.write("prose", drafted)
    print "undone:     " + writer.read("file_label")

    print "-- drafting a chapter that has prose asks first"
    writer.select("parts", row_of("chapters/01-the-signal.md"))
    before = writer.read("prose")
    g.answer = false
    draft_chapter()
    print "declined:   busy " + string(g.talk.busy) + ", unchanged " + string(writer.read("prose") = before)

    print "-- stop a draft halfway"
    writer.select("parts", row_of("chapters/03-the-answer.md"))
    before = writer.read("prose")
    writer.invoke("act_draft", "press")
    wait until g.talk.text != "" for 10 seconds
    writer.invoke("act_stop", "press")
    print "says:       " + writer.read("msg")
    print "as it was:  memo " + string(writer.read("prose") = before) + ", disk " + string(read(join_path(demo, "chapters/03-the-answer.md")) = before) + ", editable " + string(not writer.read("prose", "read_only")) + ", kept " + string(count(story.versions(demo, "chapters/03-the-answer.md")))

    print "-- drafting needs a chapter"
    writer.select("parts", row_of("plot.md"))
    writer.invoke("act_draft", "press")
    print "says:       " + writer.read("msg")
    g.cfg.mock_answers = ""
    writer.set("side", "index", 0)

    print "-- critique chapter 2, with the mock"
    g.cfg.mock_answers = join_path(here, "../tests/fixtures/mock")
    writer.set("side", "index", 3)
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    print "items:      " + string(count(item_rows)) + "; " + writer.read("item_view", "shown_text")
    writer.invoke("revise_btn", "press")
    print "revise:     " + writer.read("msg")
    writer.invoke("critique_btn", "press")
    print "model:      " + writer.read("model") + ", critique on " + string(writer.read("critique_btn", "enabled"))
    wait until not g.talk.busy for 10 seconds
    print "says:       " + writer.read("msg")
    for i = 0 to count(item_rows) - 1
        print "  [" + ("x" if writer.cell("items", i, "ticked") else " ") + "] " + writer.cell("items", i, "name")
    end for
    print "file:       " + string(exists(join_path(demo, "critiques/02-nobody-believes-her.md"))) + ", tree unchanged " + string(is_unknown(row_of("critiques/02-nobody-believes-her.md")))
    writer.select("items", 2)
    print "item:       " + first_line(writer.read("item_view", "shown_text"))
    writer.cell("items", 2, "ticked", true)
    writer.cell("items", 0, "ticked", true)
    writer.cell("items", 5, "ticked", true)
    writer.cell("items", 5, "ticked", false)
    writer.cell("items", 1, "name", "Renamed in the table")
    print "ticked:     " + string(writer.cell("items", 0, "ticked")) + " " + string(writer.cell("items", 1, "ticked")) + " " + string(writer.cell("items", 2, "ticked")) + " " + string(writer.cell("items", 5, "ticked")) + "; " + string(count(critique.read_items(read(join_path(demo, "critiques/02-nobody-believes-her.md"))))) + " items, name kept: " + writer.cell("items", 1, "name")
    for each line in split(read(join_path(demo, "critiques/02-nobody-believes-her.md")), chr(10))
        if starts_with(line, "- [x]") then
            print "  | " + mid(line, 0, 60) + "..."
        end if
    end for

    print "-- revise with the ticked items"
    before = read(join_path(demo, "chapters/02-nobody-believes-her.md"))
    writer.invoke("revise_btn", "press")
    print "model:      " + writer.read("model") + ", read only " + string(writer.read("prose", "read_only"))
    wait until not g.talk.busy for 10 seconds
    print "says:       " + writer.read("msg")
    print "shows:      " + writer.read("file_label") + ", title " + writer.read("writer", "title") + ", disk untouched " + string(read(join_path(demo, "chapters/02-nobody-believes-her.md")) = before)
    print "compare:    preview " + string(writer.read("preview", "visible")) + ", button " + writer.read("toggle", "text")
    shown = writer.read("preview", "shown_text")
    print "  " + first_line(shown)
    print "  struck and new: " + string(find(writer.read("preview", "text"), "~~A shiver ran down her spine as~~") != nothing) + " " + string(find(writer.read("preview", "text"), "**She counted the seconds before**") != nothing)
    writer.invoke("toggle", "press")
    print "edit:       memo shown " + string(writer.read("prose", "visible")) + ", status " + string(find(writer.read("prose"), "status: revised") != nothing)

    print "-- discard it, then revise again and keep it"
    writer.invoke("discard_btn", "press")
    print "says:       " + writer.read("msg")
    print "shows:      " + writer.read("file_label") + ", as saved " + string(writer.read("prose") = before)
    writer.invoke("act_revise", "press")
    wait until not g.talk.busy for 10 seconds
    writer.invoke("act_save", "press")
    print "saving:     " + writer.read("model")
    wait until g.draft.path = "" for 10 seconds
    print "says:       " + masked(writer.read("msg"))
    print "disk:       revised " + string(find(read(join_path(demo, "chapters/02-nobody-believes-her.md")), "She counted the seconds") != nothing) + ", status " + g.story.chapters[1].fields.status
    v = story.versions(demo, "chapters/02-nobody-believes-her.md")
    print "kept:       " + string(count(v)) + " versions, newest the text before " + string(read(join_path(demo, v[0])) = before)
    print "patterns:   " + writer.read("crit_head")
    g.cfg.mock_answers = ""
    writer.set("side", "index", 0)

    print "-- the style library"
    writer.set("side", "index", 4)
    print "tab:        " + writer.tabs("side")[writer.read("side", "index")]
    print "head:       " + replace(writer.read("style_head"), g.lib, "<lib>")
    writer.invoke("act_install", "press")
    print "says:       " + replace(writer.read("msg"), g.lib, "<lib>")
    for i = 0 to count(author_rows) - 1
        print "  " + writer.cell("authors", i, "name") + " · " + writer.cell("authors", i, "excerpts") + " · " + writer.cell("authors", i, "studied")
    end for
    writer.invoke("use_author", "press")
    print "no choice:  " + writer.read("msg")
    writer.select("authors", 2)
    print "chosen:     " + first_line(writer.read("traits_view", "shown_text"))
    writer.invoke("use_author", "press")
    print "unstudied:  " + writer.read("msg")

    print "-- study an author, with the mock"
    g.cfg.mock_answers = join_path(here, "../tests/fixtures/mock")
    writer.invoke("study", "press")
    print "model:      " + writer.read("model") + ", study on " + string(writer.read("study", "enabled"))
    wait until not g.talk.busy for 10 seconds
    print "says:       " + replace(writer.read("msg"), g.lib, "<lib>")
    print "row:        " + writer.cell("authors", 2, "name") + " · " + writer.cell("authors", 2, "studied")
    print "shows:      " + first_line(writer.read("traits_view", "shown_text"))
    print "chat:       " + string(count(g.chat)) + " turns"
    writer.invoke("study", "press")
    wait until not g.talk.busy for 10 seconds
    print "again:      " + masked(replace(writer.read("msg"), g.lib, "<lib>"))

    print "-- add its traits to the story, and take its targets"
    writer.invoke("use_author", "press")
    print "says:       " + writer.read("msg")
    print "shows:      " + writer.read("file_label")
    print_tree()
    writer.invoke("use_author", "press")
    print "again:      " + writer.read("msg")
    writer.invoke("take_targets", "press")
    print "says:       " + writer.read("msg")
    writer.write("prose", replace(writer.read("prose"), "- [ ] H. G. Wells: Places named exactly", "- [x] H. G. Wells: Places named exactly"))
    writer.write("prose", replace(writer.read("prose"), "- [ ] H. G. Wells: Delay before the reveal", "- [x] H. G. Wells: Delay before the reveal"))
    writer.write("prose", writer.read("prose") + "- [x] Jack London: Anything" + chr(10))
    writer.invoke("act_save", "press")
    for each line in split(writer.read("prose"), chr(10))
        if starts_with(line, "- [") or starts_with(line, "sentence_") or starts_with(line, "dialogue_") or starts_with(line, "adverbs_") then
            print "  | " + line
        end if
    end for
    print "checks:     " + writer.read("checks_count")
    for i = 0 to count(problems) - 1
        print "  " + writer.cell("checks", i, "where") + "  " + writer.cell("checks", i, "what")
    end for

    print "-- what a draft is sent for style.md"
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    p = packet.draft(g.story, "2", 2000, g.unsaved, 8000, 4000)
    for each part in p.parts
        if part.part = "style.md" then
            print "part:       " + part.part + " · " + part.how
        end if
    end for
    at = find(p.system, "----- style.md")
    for each line in split(trim(mid(p.system, at, find(p.system, "----- plot.md") - at)), chr(10))
        print "  > " + line
    end for
    print "no author:  " + string(find(p.system, "Wells") = nothing)

    print "-- the draft against its targets"
    writer.set("side", "index", 3)
    for i = 0 to count(measure_rows) - 1
        if writer.cell("measures", i, "target") != "" then
            print "  " + writer.cell("measures", i, "measure") + ": " + writer.cell("measures", i, "value") + " | " + writer.cell("measures", i, "target")
        end if
    end for

    print "-- edit an author's traits"
    writer.set("side", "index", 4)
    writer.invoke("edit_traits", "press")
    print "shows:      " + replace(writer.read("file_label"), g.lib, "<lib>") + ", says " + writer.read("msg")
    writer.write("prose", replace(writer.read("prose"), "**Places named exactly**", "**Exact places**"))
    print "marked:     " + replace(writer.read("file_label"), g.lib, "<lib>")
    writer.invoke("act_save", "press")
    print "saved:      " + replace(writer.read("msg"), g.lib, "<lib>") + " " + string(find(read(join_path(g.lib, "traits/h-g-wells.md")), "**Exact places**") != nothing)
    print "checks:     " + writer.read("checks_count")
    for i = 0 to count(problems) - 1
        print "  " + writer.cell("checks", i, "where") + "  " + writer.cell("checks", i, "what")
    end for
    g.cfg.mock_answers = ""
    writer.set("side", "index", 0)

    print "-- compile the book"
    g.faces = book.core_faces()
    writer.select("parts", row_of("story.md"))
    writer.write("prose", writer.read("prose") + " ")
    writer.invoke("act_compile", "press")
    print "unsaved:    " + writer.read("msg")
    writer.write("prose", trim(writer.read("prose")) + chr(10))
    writer.invoke("act_save", "press")
    writer.invoke("act_compile", "press")
    print "says:       " + writer.read("msg")
    for each f in sort(file_names(join_path(demo, "build")))
        print "  " + f
    end for
    print "manuscript: " + first_line(read(join_path(demo, "build/manuscript.md"))) + ", chapter 2 revised in it " + string(find(read(join_path(demo, "build/manuscript.md")), "She counted the seconds") != nothing)
    print "pdf:        " + mid(read(join_path(demo, "build/book.pdf")), 0, 8)
    print "epub:       " + string(count(zip.members({file}join_path(demo, "build/book.epub")))) + " members"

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

    gone = delete_tree({dir}work)
    return nothing
end function

' One real question about chapter 2 of the demo story, on a live provider,
' through the same functions the window uses. Not a golden: a model's
' answer differs every time. Returns the copy of the story, for the caller
' to remove.
function live_test(here, provider, mode, args_author)
    work = string(temp_dir())
    demo = join_path(work, "the-signal")
    copy_tree(join_path(here, "../examples/stories/the-signal"), demo)
    g.cfg = model.settings(g.settings)
    g.cfg.provider = provider
    busy_marks()
    open_story(demo)
    writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
    started = monotonic()
    if mode = "--study" then
        ' A library of its own, so the author's is never touched.
        g.lib = join_path(work, ".style")
        n = style.install(g.examples, g.lib)
        refresh_authors()
        writer.set("side", "index", 4)
        who = (args_author if args_author != "" else "h-g-wells")
        for i = 0 to count(g.authors) - 1
            if g.authors[i].slug = who then
                writer.select("authors", i)
            end if
        end for
        study_author()
        print "studying:   " + model.label(g.cfg) + ", " + packet.size_line(g.talk.packet)
        wait until not g.talk.busy for 900 seconds
        print "took:       " + string(round(monotonic() - started, 1)) + " s"
        print "status:     " + writer.read("model") + "; " + replace(writer.read("msg"), g.lib, "<lib>")
        print "---"
        t = join_path(join_path(g.lib, "traits"), who + ".md")
        if exists(t) then
            print trim(story.body(read(t)))
        else
            print g.talk.text
        end if
        return work
    end if
    if mode = "--git" then
        ' A new story kept in git, written to as an author would: a save, a
        ' chapter started and drafted (with the mock's draft), a critique.
        g.cfg.mock_answers = join_path(here, "../tests/fixtures/mock")
        folder = join_path(work, "kept-in-git")
        new_story_at(folder)
        print "says:       " + replace(writer.read("msg"), work, "<work>")
        writer.select("parts", row_of("plot.md"))
        writer.write("prose", "## 1. Arrival" + chr(10) + "- Ada shows the director, Halvorsen, the changed pulse." + chr(10))
        save_current()
        writer.select("parts", row_of_label("1 Arrival · not written"))
        draft_chapter()
        wait until g.draft.path = "" for 60 seconds
        critique_chapter()
        wait until not g.talk.busy for 60 seconds
        print "says:       " + writer.read("msg")
        for each c in vcs.recent(folder, 10)
            print "  " + c.message
        end for
        print "status:     " + trim(process.run({ command: "git", args: ["status", "--short"], cwd: folder }).stdout) + "(clean if empty)"
        return work
    end if
    if mode = "--compile" then
        ' The demo with the fixture draft as chapter 2, compiled with the
        ' fonts installed here, and checked by epubcheck if it is.
        target = join_path(demo, "chapters/02-nobody-believes-her.md")
        done = write({file}target, story.with_body(read(target), read(join_path(here, "../tests/fixtures/mock/draft.md")), { status: "drafted" }))
        reread()
        compile_book()
        wait until is_unknown(g.checking.child) for 120 seconds
        print "took:       " + string(round(monotonic() - started, 1)) + " s"
        print "says:       " + writer.read("msg")
        for each f in sort(file_names(join_path(demo, "build")))
            print "  " + f + " (" + string(file_size(join_path(join_path(demo, "build"), f))) + " bytes)"
        end for
        return work
    end if
    if mode = "--revise" then
        ' Chapter 2 as the fixture draft (habits and all), critiqued, its
        ' first three points ticked, and revised.
        target = join_path(demo, "chapters/02-nobody-believes-her.md")
        done = write({file}target, story.with_body(read(target), read(join_path(here, "../tests/fixtures/mock/draft.md")), { status: "drafted" }))
        reread()
        writer.select("parts", row_of("chapters/02-nobody-believes-her.md"))
        writer.set("side", "index", 3)
        critique_chapter()
        wait until not g.talk.busy for 900 seconds
        print "critiqued:  " + string(round(monotonic() - started, 1)) + " s; " + writer.read("msg")
        for each it in g.items
            print "  - " + it.name + ": " + it.text
        end for
        for i = 0 to min([2, count(g.items) - 1])
            writer.cell("items", i, "ticked", true)
        end for
        started = monotonic()
        revise_chapter()
        wait until not g.talk.busy for 900 seconds
        print "revised:    " + string(round(monotonic() - started, 1)) + " s; " + writer.read("msg")
        print "---"
        print critique.differences(story.body(g.disk), story.body(writer.read("prose"))).markdown
        return work
    end if
    if mode = "--draft" then
        writer.set("side", "index", 3)
        draft_chapter()
        print "drafting:   " + model.label(g.cfg) + ", " + packet.size_line(g.talk.packet)
        wait until g.draft.path = "" for 900 seconds
        print "took:       " + string(round(monotonic() - started, 1)) + " s"
        print "status:     " + writer.read("model") + "; " + writer.read("msg")
        print "summary:    " + default(story.read_story(demo).chapters[1].fields["summary"], "")
        print "critique:   " + writer.read("crit_head")
        for each f in g.matches
            print "  " + string(f.line) + "  " + f.what + ": " + f.found
        end for
        for each r in measure_rows
            print "  " + r.measure + ": " + r.value
        end for
        print "---"
        print trim(story.body(writer.read("prose")))
        return work
    end if
    writer.set("side", "index", 1)
    writer.write("ask", "In two sentences: what does chapter 2 need to accomplish, given the plot?")
    send_chat()
    print "asked:      " + model.label(g.cfg) + ", " + packet.size_line(chat_packet(""))
    wait until not g.talk.busy for 600 seconds
    print "took:       " + string(round(monotonic() - started, 1)) + " s"
    print "status:     " + writer.read("model") + "; " + writer.read("msg")
    print_chat()
    return work
end function

' A message with the moment in a .history name masked, for the golden.
function masked(text)
    return replace(text, regex("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}"), "<when>")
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
                  text: "", handle: unknown, child: unknown, id: -1, kind: "chat" },
          draft: { path: "", number: "", old: "", words: 0, kept: "", done: "" }, matches: [],
          crit: { path: "", number: "", file: "" }, items: [], loading_items: false, revision: { path: "", number: "" },
          comparing: false, spin: 0, bar: 0, faces: unknown, checking: { child: unknown, out: "", said: "" },
          lib: "", examples: join_path(here, "../examples/style"), authors: [],
          studying: { name: "", slug: "" },
          tmp: string(temp_dir()) }
    rows = []
    problems = []
    packet_rows = []
    match_rows = []
    measure_rows = []
    author_rows = []
    item_rows = []
    g.lib = default(env("SCIFI_STYLE"), join_path(g.stories, ".style"))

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
    writer.set("working", "visible", false)
    writer.set("packet_text", "wrap", true)
    sized = writer.resize_panes("parts", [250, 520, 430])
    beat = timer.every(0.05)

    if count(args) > 0 and args[0] = "--self-test" then
        ' The self-test's model is the mock, whatever the settings say.
        g.cfg.provider = "mock"
        g.cfg.git = "no"
        g.testing = true
        g.lib = join_path(g.tmp, ".style")
        busy_marks()
        refresh_authors()
        self_test(here)
        cancelled = timer.stop(beat)
        gone = delete_tree({dir}g.tmp)
        return
    end if
    if count(args) > 1 and args[0] = "--live" then
        work = live_test(here, args[1], args[2] if count(args) > 2 else "", args[3] if count(args) > 3 and args[3] != "--stay" else "")
        ' `--stay` leaves the window up to be looked at, until it is closed.
        if contains(args, "--stay") then
            rc = ui.run()
        end if
        gone = delete_tree({dir}work)
        cancelled = timer.stop(beat)
        gone = delete_tree({dir}g.tmp)
        return
    end if

    g.cfg = model.settings(g.settings)
    busy_marks()
    made = make_dir(g.stories, { parents: true })
    refresh_authors()
    if count(args) > 0 then
        open_story(args[0])
    end if
    if g.cfg.problem != "" then
        tell("Settings: " + g.cfg.problem + ".")
    end if
    rc = ui.run()
    stop_talk("")
    cancelled = timer.stop(beat)
    gone = delete_tree({dir}g.tmp)
end program
