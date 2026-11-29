' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Critique and revise without a model: the critique and revision packets,
' a critique file written, read and ticked, pattern matches as items, and
' how a revision differs from the text it would replace.

load story from "../src/story.bas"
load packet from "../src/packet.bas"
load patterns from "../src/patterns.bas"
load style from "../src/style.bas"
load critique from "../src/critique.bas"

function show(p)
    print "  size: " + packet.size_line(p) + ", reply " + string(p.reply)
    for each part in p.parts
        print "  " + part.part + " · " + part.how
    end for
    for each line in split(p.messages[0].content, chr(10))
        print "  > " + line
    end for
    return nothing
end function

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    demo = story.read_story(join_path(here, "../examples/stories/the-signal"))
    draft = read(join_path(here, "fixtures/mock/draft.md"))
    revised = read(join_path(here, "fixtures/mock/revise.md"))
    chapter = story.with_body(read(join_path(demo.folder, "chapters/02-nobody-believes-her.md")), draft, { status: "drafted" })
    unsaved = [{ path: "chapters/02-nobody-believes-her.md", text: chapter }]

    print "== the critique packet"
    p = packet.critique(demo, "2", unsaved, 7000, 1200)
    show(p)
    print "  the chapter is in it: " + string(find(p.system, "Halvorsen's office smelled") != nothing)

    print "== the items read from a model's answer"
    items = style.suggestions(read(join_path(here, "fixtures/mock/critique.md")))
    for each it in items
        print "  [" + it.name + "] " + it.text
    end for

    print "== the critique file"
    pats = patterns.read_patterns(read(join_path(here, "../templates/patterns.md")))
    matches = patterns.check(pats.patterns, chapter)
    text = critique.items_file("2", "Nobody Believes Her", "Mock", "2026-11-28", items, matches)
    for each line in split(text, nl)
        print "  | " + line
    end for
    print "  file: " + critique.file_for("chapters/02-nobody-believes-her.md")

    print "== ticking"
    got = critique.read_items(text)
    print "  " + string(count(got)) + " items, ticked " + string(count(ticked(got)))
    text = critique.toggle(text, got[0].line)
    text = critique.toggle(text, got[2].line)
    text = critique.toggle(text, got[5].line)
    text = critique.toggle(text, got[5].line)
    text = critique.toggle(text, 1)
    got = critique.read_items(text)
    for each it in ticked(got)
        print "  ticked: line " + string(it.line) + " " + it.name
    end for
    print "  front matter untouched: " + string(starts_with(text, "---" + nl + "chapter: 2"))

    print "== the revision packet"
    p = packet.revise(demo, "2", ticked(got), story.words(chapter), unsaved, 7000, 2000)
    show(p)

    print "== what the revision changed"
    d = critique.differences(story.body(chapter), revised)
    print "  kept " + string(d.kept) + ", changed " + string(d.changed) + ", added " + string(d.added) + ", removed " + string(d.removed)
    for each para in split(d.markdown, nl + nl)
        if find(para, "~~") != nothing or find(para, "**") != nothing then
            print "  | " + para
        end if
    end for
    d = critique.differences("One." + nl + nl + "Two." + nl + nl + "Three.", "One." + nl + nl + "Three." + nl + nl + "Four, new.")
    print "  " + replace(d.markdown, nl + nl, " / ") + " (kept " + string(d.kept) + ", changed " + string(d.changed) + ", added " + string(d.added) + ", removed " + string(d.removed) + ")"
    d = critique.differences("Same.", "Same.")
    print "  same: " + d.markdown + " (kept " + string(d.kept) + ")"
    d = critique.differences("", "All new.")
    print "  from nothing: " + d.markdown
end program

function ticked(items)
    out = []
    for each it in items
        if it.on then
            out = append(out, it)
        end if
    end for
    return out
end function
