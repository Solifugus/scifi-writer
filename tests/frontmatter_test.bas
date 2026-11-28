' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' The frontmatter subset: every fixture reads and renders back byte for
' byte, values come out as text, `set` keeps a line's key, spacing and
' comment, and what the subset does not take is refused by line number.

load frontmatter from "../src/frontmatter.bas"

function fixture(name)
    return read(join_path(join_path(directory_name(program_file()), "fixtures/frontmatter"), name))
end function

program main(args)
    print "-- round trip"
    for each name in ["whatif-book.md", "whatif-character.md", "whatif-earth-reply.md",
                      "whatif-event.md", "whatif-location.md", "whatif-species.md",
                      "whatif-style.md", "whatif-thread.md", "whatif-transmission.md",
                      "whatif-world.md", "story.md", "plain.md", "nested-list.md"]
        text = fixture(name)
        doc = frontmatter.parse(text)
        print name + ": ok " + string(doc.ok) + ", front " + string(doc.has_front) + ", same " + string(frontmatter.render(doc) = text)
    end for

    print "-- values are text"
    doc = frontmatter.parse(fixture("story.md"))
    f = frontmatter.fields(doc)
    print "title:        " + f.title
    print "length:       " + f.length
    print "target_words: " + f.target_words + " (" + type(f.target_words) + ")"
    print "tags:         " + string(f.tags)
    print "model:        " + string(f.model)
    print "missing:      " + frontmatter.get(doc, "series", "(none)")

    doc = frontmatter.parse(fixture("whatif-transmission.md"))
    f = frontmatter.fields(doc)
    print "source:       " + f.source
    print "events:       " + string(f.events)
    print "question:     " + string(f.question)
    print "empty sender: [" + f.sender + "]"

    doc = frontmatter.parse(fixture("nested-list.md"))
    f = frontmatter.fields(doc)
    print "apostrophe:   " + f.home
    print "list in block:" + " " + string(f.question)

    print "-- set keeps the line"
    doc = frontmatter.parse(fixture("story.md"))
    doc = frontmatter.set(doc, "length", "novel")
    doc = frontmatter.set(doc, "status", "drafting")
    doc = frontmatter.set(doc, "tags", ["first contact", "night: shift"])
    doc = frontmatter.set(doc, "series", "none yet")
    for each row in doc.lines
        if contains(["length", "status", "tags", "series"], row.key) then
            print row.raw
        end if
    end for
    again = frontmatter.parse(frontmatter.render(doc))
    print "reads back:   " + string(frontmatter.fields(again).tags)
    print "body kept:    " + string(again.body = frontmatter.parse(fixture("story.md")).body)

    doc = frontmatter.parse(fixture("whatif-transmission.md"))
    doc = frontmatter.set(doc, "sender", "ninth")
    doc = frontmatter.set(doc, "status", "published")
    for each row in doc.lines
        if contains(["sender", "status"], row.key) then
            print row.raw
        end if
    end for
    blocked = frontmatter.set(doc, "question", "x")
    print "block refused: " + string(not blocked.ok) + ": " + blocked.error

    print "-- refusals"
    for each name in ["bad-multiline.md", "bad-orphan-indent.md", "bad-deep.md",
                      "bad-unclosed.md", "bad-nospace.md", "bad-mixed.md"]
        doc = frontmatter.parse(fixture(name))
        print name + ": line " + string(doc.line) + ": " + doc.error
    end for
end program
