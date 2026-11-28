' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Build-out without a model: the draft and summary packets, how long a draft
' should be, the measured traits of a piece of prose, the pattern check,
' and keeping the previous text before a chapter is replaced.

load story from "../src/story.bas"
load packet from "../src/packet.bas"
load measure from "../src/measure.bas"
load patterns from "../src/patterns.bas"

function show(p)
    print "  size: " + packet.size_line(p) + ", reply " + string(p.reply)
    for each part in p.parts
        print "  " + part.part + " · " + part.how + " · " + string(part.chars)
    end for
    for each c in p.cut
        print "  cut: " + c
    end for
    return nothing
end function

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    demo = story.read_story(join_path(here, "../examples/stories/the-signal"))
    long = story.read_story(join_path(here, "fixtures/stories/long"))
    prose = read(join_path(here, "fixtures/mock/draft.md"))

    print "== how long a draft should be"
    print "  demo, 6000 words over 3 chapters: " + string(packet.draft_words(demo, "2"))
    print "  long, no target: " + string(packet.draft_words(long, "5"))

    print "== the draft packet for chapter 2"
    p = packet.draft(demo, "2", 2000, [], 4000, 4000)
    show(p)
    for each line in split(p.messages[0].content, nl)
        print "  > " + line
    end for
    print "  invents nothing: " + string(find(p.system, "invent no new events") != nothing)

    print "== a chapter with prose already is sent, to be replaced"
    p = packet.draft(demo, "1", 2000, [], 4000, 4000)
    show(p)

    print "== the long story's chapter 5, squeezed"
    p = packet.draft(long, "5", 1500, [], 600, 3000)
    show(p)

    print "== the summary packet"
    text = story.with_body(read(join_path(demo.folder, "chapters/02-nobody-believes-her.md")), prose, {})
    p = packet.summary(demo, "chapters/02-nobody-believes-her.md", "2", text, 4000, 300)
    show(p)
    print "  > " + p.messages[0].content
    print "  front matter left out: " + string(find(p.system, "status: planned") = nothing)

    print "== measures of the fixture draft"
    m = measure.measures(prose, ["Ada Okafor"])
    for each r in measure.rows(m)
        print "  " + r.measure + ": " + r.value
    end for
    print "  sentences of one paragraph: " + string(measure.sentences("She stopped. “Why?” he asked… Then nothing! Done"))
    tics = "She ran, her heart pounding in her chest. He waited, her heart pounding still." + nl + nl + "Her heart pounding, she knew she had to go. She knew she had to stay. She knew she had to choose." + nl + nl + "And she did not. And she did not. And she did not."
    tm = measure.measures(tics, [])
    print "  tics: " + measure.rows(tm)[8].value
    empty = measure.measures("---" + nl + "title: x" + nl + "---" + nl, [])
    print "  empty: " + string(empty.words) + " words, mean " + string(empty.sentence_mean) + ", dialogue " + string(empty.dialogue_share)

    print "== the default patterns"
    got = patterns.read_patterns(read(join_path(here, "../templates/patterns.md")))
    print "  " + string(count(got.patterns)) + " patterns, " + string(count(got.problems)) + " problems"
    for each p in got.patterns
        print "  " + string(p.line) + " " + ("[x] " if p.on else "[ ] ") + p.what + " · " + (p.pattern if p.pattern != "" else "built in: " + p.builtin)
    end for

    print "== matches in the draft, as the editor shows it"
    text = story.with_body(read(join_path(demo.folder, "chapters/02-nobody-believes-her.md")), prose, { status: "drafted" })
    lines = split(text, nl)
    for each f in patterns.check(got.patterns, text)
        print "  " + string(f.line) + ":" + string(f.column) + "-" + string(f.column2) + " " + f.what + ": " + f.found
        print "      same text: " + string(mid(lines[f.line - 1], f.column - 1, f.column2 - f.column) = f.found)
    end for

    print "== patterns that do not read"
    bad = patterns.read_patterns("- [x] Broken: `(unclosed`" + nl + "- [x] A vague worry" + nl + "- [ ] Off: `x` (model: mistral-nemo)" + nl + "Not an item: `y`" + nl + "- [x] Ends on a one-line paragraph")
    for each p in bad.patterns
        print "  " + string(p.line) + " on " + string(p.on) + " · " + p.what + " · [" + p.pattern + "] · " + p.builtin + " · model [" + p.model + "]"
    end for
    for each pr in bad.problems
        print "  problem line " + string(pr.line) + ": " + pr.what
    end for
    one = "---" + nl + "a: b" + nl + "---" + nl + nl + "First paragraph." + nl + nl + "Second, one line."
    two = "First paragraph." + nl + nl + "“Alright,” he said. “Show me.”"
    print "  two sentences at the end: " + string(count(patterns.check(bad.patterns, two)))
    print "  one-line ending: " + string(count(patterns.check(bad.patterns, one))) + ", alone: " + string(count(patterns.check(bad.patterns, "Only one paragraph."))) + ", after a break: " + string(count(patterns.check(bad.patterns, "A." + nl + nl + "* * *" + nl)))

    print "== keeping the previous text"
    work = string(temp_dir())
    first = story.keep(work, "chapters/02-x.md", "one")
    second = story.keep(work, "chapters/02-x.md", "two")
    stashed = story.stash(work, "chapters/02-x.md", "three")
    v = story.versions(work, "chapters/02-x.md")
    print "  " + string(count(v)) + " versions, newest holds [" + read(join_path(work, v[0])) + "]"
    shapes = []
    for each x in v
        shapes = append(shapes, replace(x, regex("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{6}"), "<when>"))
    end for
    print "  names: " + string(shapes)
    print "  none: " + string(story.versions(work, "chapters/09-none.md"))
    gone = remove_tree({dir}work)

    print "== a chapter given a new body"
    old = read(join_path(demo.folder, "chapters/01-the-signal.md"))
    rewritten = story.with_body(old, nl + "New prose." + nl + nl, { status: "drafted", words: "2", summary: "Ada: it changed, \"again\"." })
    for each line in split(rewritten, nl)
        print "  | " + line
    end for
    print "  bare: [" + replace(story.with_body("Just prose.", "Other.", {}), nl, "/") + "]"
end program
