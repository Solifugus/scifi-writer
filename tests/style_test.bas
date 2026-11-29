' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' The style library without a model: the starter excerpts installed and
' measured, a model's suggested traits read and written to a traits file,
' traits mixed into a story's style.md with targets, what a draft is sent
' for it (no author named), and a draft's measures against the targets.

load story from "../src/story.bas"
load packet from "../src/packet.bas"
load measure from "../src/measure.bas"
load style from "../src/style.bas"

function show_authors(lib)
    for each a in style.authors(lib)
        print "  " + a.slug + " · " + a.name + " · " + string(count(a.excerpts)) + " excerpts · " + ("studied" if a.traits != "" else "not studied")
    end for
    return nothing
end function

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    lib = join_path(string(temp_dir()), ".style")

    print "== the starter excerpts"
    print "  installed: " + string(style.install(join_path(here, "../examples/style"), lib))
    print "  again: " + string(style.install(join_path(here, "../examples/style"), lib))
    show_authors(lib)
    for each f in files(join_path(here, "../examples/style"), "**/*.md")
        doc = read(f.path)
        print "  " + f.relative + ": " + string(story.words(doc)) + " words, public domain " + string(find(doc, "rights: public domain") != nothing)
    end for

    print "== measured, per author"
    for each a in style.authors(lib)
        m = style.measured(a.excerpts)
        print "  " + a.name + ": sentences " + string(m.sentence_mean) + " (spread " + string(m.sentence_spread) + "), paragraphs " + string(m.paragraph_mean) + ", dialogue " + string(m.dialogue_share) + "%, adverbs " + string(m.adverbs_per_1000) + "/1000"
    end for

    print "== the study packet"
    wells = style.authors(lib)[2]
    passages = []
    for each p in wells.excerpts
        passages = append(passages, { part: file_name(p), text: read(p) })
    end for
    p = packet.study(wells.name, passages, 6000, 1200)
    print "  " + packet.size_line(p) + ", reply " + string(p.reply)
    for each part in p.parts
        print "  " + part.part + " · " + part.how
    end for
    print "  names no one: " + string(find(p.system, "Wells") = nothing)
    p = packet.study(wells.name, passages, 1200, 1200)
    print "  squeezed: " + packet.size_line(p) + "; " + join(p.cut, "; ")

    print "== a model's suggestions read"
    found = style.suggestions(read(join_path(here, "fixtures/mock/study.md")))
    for each t in found
        print "  [" + t.name + "] " + t.text
    end for

    print "== a traits file"
    m = style.measured(wells.excerpts)
    text = style.traits_file(wells.name, wells.excerpts, m, found, "2026-11-28")
    for each line in split(text, nl)
        print "  | " + line
    end for
    made = make_dir(join_path(lib, "traits"), { parents: true })
    done = write({file}join_path(join_path(lib, "traits"), "h-g-wells.md"), text)
    back = style.read_traits(text)
    print "  read back: " + back.author + ", " + string(count(back.traits)) + " traits, sentence_mean " + string(back.measures.sentence_mean) + ", same " + string(back.measures.sentence_mean = m.sentence_mean)
    show_authors(lib)

    print "== mixed into a story's style.md"
    st_text = read(join_path(here, "../templates/style.md"))
    st = style.read_style(st_text)
    print "  template: pov " + st.pov + ", tense " + st.tense + ", " + string(count(st.picks)) + " picks, " + string(count(st.targets)) + " targets, notes [" + st.notes + "], problems " + string(count(st.problems))
    added = style.add_author(st_text, wells.name, back.traits)
    print "  added " + string(added.added)
    again = style.add_author(added.text, wells.name, back.traits)
    print "  again " + string(again.added)
    st_text = replace(added.text, "- [ ] H. G. Wells: Places named exactly", "- [x] H. G. Wells: Places named exactly")
    st_text = replace(st_text, "- [ ] H. G. Wells: Delay before the reveal", "- [x] H. G. Wells: Delay before the reveal")
    st_text = st_text + "- [x] H. G. Wells: No such trait" + nl + "- [x] Jack London: Anything" + nl + "- [x] Nobody Known: A trait" + nl + "- [x] no colon here" + nl
    st_text = replace(st_text, "# Style" + nl, "# Style" + nl + nl + "Keep the humour dry." + nl)
    ranges = style.targets_from(back.measures)
    print "  targets from Wells: " + string(ranges)
    st_text = style.set_targets(st_text, ranges)
    st_text = replace(st_text, "paragraph_mean", "paragraph_mean")
    st_text = replace(st_text, "tense: past ", "words_per_line: lots" + nl + "tense: past ")
    for each line in split(st_text, nl)
        print "  | " + line
    end for
    st = style.read_style(st_text)
    print "  picks:"
    for each pk in st.picks
        print "    " + string(pk.line) + " " + ("[x] " if pk.on else "[ ] ") + pk.author + " / " + pk.trait
    end for
    print "  targets:"
    for each t in st.targets
        print "    " + t.key + ": " + t.text
    end for
    print "  notes: [" + st.notes + "]"
    r = style.resolve(st, lib)
    print "  resolved: " + string(count(r.traits)) + " traits"
    for each pr in r.problems
        print "    line " + string(pr.line) + ": " + pr.what
    end for

    print "== what a draft is sent for it"
    sent = style.sent(st, r.traits)
    for each line in split(sent, nl)
        print "  > " + line
    end for
    print "  names no author: " + string(find(sent, "Wells") = nothing and find(sent, "London") = nothing)
    demo = story.read_story(join_path(here, "../examples/stories/the-signal"))
    demo.style = { text: sent, how: "2 traits and 4 targets, from the style library" }
    p = packet.draft(demo, "2", 2000, [], 8000, 4000)
    for each part in p.parts
        if part.part = "style.md" then
            print "  in the packet: " + part.part + " · " + part.how
        end if
    end for
    demo.style = { text: "", how: "" }
    p = packet.draft(demo, "2", 2000, [], 8000, 4000)
    print "  empty style sent: " + string(find(p.system, "----- style.md") != nothing)

    print "== a draft against the targets"
    dm = measure.measures(read(join_path(here, "fixtures/mock/draft.md")), [])
    for each c in style.against(dm, st.targets)
        print "  " + c.key + ": " + string(c.value) + " against " + c.target + ": " + c.verdict
    end for
    gone = remove_tree({dir}directory_name(lib))
end program
