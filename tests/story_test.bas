' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' The story reader: a whole folder read into records, its tree, and every
' check, on the demo story (one real gap) and on a fixture with something
' wrong in every file. Then new_chapter and slug.

load story from "../src/story.bas"

function show(s)
    print "title: " + s.title
    print "plot:"
    for each c in s.plot
        print "  [" + c.number + "] " + c.title + " (line " + string(c.line) + ", " + string(count(c.beats)) + " beats)"
        for each b in c.beats
            print "      " + string(b.line) + ": " + b.text
        end for
    end for
    print "characters: " + string(names(s.characters))
    print "settings:   " + string(names(s.settings))
    print "chapters:"
    for each f in s.chapters
        print "  " + f.path + ": [" + f.number + "] " + f.title + " · " + f.status + " · " + string(f.words) + " words"
    end for
    print "notes: " + string(s.notes)
    print "tree:"
    for each r in story.parts(s)
        print "  " + repeat("  ", r.depth) + r.label + "  <" + r.kind + (" " + r.path if r.path != "" else "") + ">"
    end for
    print "problems:"
    for each p in s.problems
        print "  " + p.path + ":" + string(p.line) + ": " + p.what
    end for
    return nothing
end function

function names(items)
    out = []
    for each p in items
        out = append(out, p.name)
    end for
    return out
end function

program main(args)
    here = directory_name(program_file())

    print "== the demo story"
    s = story.read_story(join_path(here, "../examples/stories/the-signal"))
    show(s)
    on_count = 0
    for each r in s.rules
        if r.on then
            on_count = on_count + 1
        end if
    end for
    print "rules on: " + string(on_count) + " of " + string(count(s.rules))
    print "first rule: " + s.rules[0].text + " (line " + string(s.rules[0].line) + ")"

    print "== a messy story"
    show(story.read_story(join_path(here, "fixtures/stories/messy")))

    print "== comments in plot.md are never beats"
    got = story.read_plot("## 1. One" + chr(10) + "- A beat." + chr(10) + "  <!-- a note under it," + chr(10) + "  over two lines -->" + chr(10) + "- Another <!-- inline --> beat." + chr(10) + "<!-- ## 2. Not a heading -->" + chr(10) + "## 3. Three" + chr(10) + "- Last.")
    for each c in got.chapters
        print "  [" + c.number + "] " + c.title + " (line " + string(c.line) + ")"
        for each b in c.beats
            print "      " + string(b.line) + ": " + b.text
        end for
    end for
    print "  uncomment: [" + replace(story.uncomment("a<!-- x" + chr(10) + "y -->b <!--z-->c"), chr(10), "/") + "]"

    print "== new_chapter"
    work = string(temp_dir())
    made = story.new_chapter(work, "3", "The Answer!", join_path(here, "../templates"))
    print made.path + " ok " + string(made.ok)
    print read(join_path(work, made.path))
    again = story.new_chapter(work, "3", "The Answer!", join_path(here, "../templates"))
    print "again: " + again.error
    print "slugs: " + story.slug("Nobody Believes Her") + " | " + story.slug("  —  ") + " | " + story.slug("12 Monkeys, 3 Ways")
    gone = delete_tree({dir}work)
end program
