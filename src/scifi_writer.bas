' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' scifi-writer -- build out a story from a plot the author designs.
'
' Stage 1, the skeleton (design §10): the three-pane window, a new or an
' opened story folder, its parts in a tree, a file edited in the memo and
' previewed, and saved. No model yet.
'
' Run:   gbasic src/scifi_writer.bas [story-folder]
' Test:  QT_QPA_PLATFORM=offscreen gbasic src/scifi_writer.bas --self-test
'
' The window lives here rather than in a library, because a window declared
' in a library cannot be reached (docs/findings.md); so the program carries
' its own drive-through as `--self-test`, which `make test` compares with
' tests/app.out.
'
' Env:   SCIFI_STORIES  where new stories go (default ~/stories)

load story from "story.bas"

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
                    text chat_later( label: "Talking about the story arrives in stage 3." )
                end tab
                tab "Packet"
                    text packet_later( label: "What each request sends arrives in stage 3." )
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
        ui.stop()
    end on
end window

' ---------------------------------------------------------------- stories

function ask_new_story()
    path = writer.choose_save({ title: "Name the new story's folder",
                                folder: g.stories, name: "untitled-story" })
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
    path = writer.choose_folder({ title: "Open a story folder", folder: g.stories })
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

' ---------------------------------------------------------------- self-test

' Drive the window the way a person would, on a copy of the demo story, and
' print what it shows. Nothing here touches the network or a model.
function self_test(here)
    work = string(temp_dir())
    demo = join_path(work, "the-signal")
    copy_tree(join_path(here, "../examples/stories/the-signal"), demo)

    ' A dialog has nobody to answer it, so a timer answers for one (the ui
    ' cookbook's pattern). It is asked from here rather than through a menu
    ' item, because a dialog raised inside a handler stops the timer too.
    beat = timer.every(0.05)
    watch(timer.ticks)
        while count(timer.ticks) > 0
            ev = take_first(timer.ticks)
            ok = ui.answer(g.answer)
        end while
    end watch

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

    cancelled = timer.cancel(beat)
    gone = remove_tree({dir}work)
    return nothing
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
          stories: default(env("SCIFI_STORIES"), join_path(env("HOME"), "stories")) }
    rows = []
    problems = []

    if not ui.can_display() then
        print "scifi-writer needs a display (or QT_QPA_PLATFORM=offscreen)."
        return
    end if
    ui.open(writer)
    writer.set("preview", "visible", false)
    sized = writer.resize_panes("parts", [250, 520, 430])

    if count(args) > 0 and args[0] = "--self-test" then
        self_test(here)
        return
    end if

    made = make_dir(g.stories, { parents: true })
    if count(args) > 0 then
        open_story(args[0])
    end if
    rc = ui.run()
end program
