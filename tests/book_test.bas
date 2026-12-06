' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Compiling, without a viewer: the chapters gathered in plot order, the
' manuscript, the blocks and styled runs of prose, a PDF set in the core
' Times faces (so the bytes do not depend on the fonts installed here), and
' the EPUB's members. epubcheck and the embedded fonts are checked live, by
' the application's --live compile.

load gpdf
load story from "../src/story.bas"
load book from "../src/book.bas"

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    demo = story.read_story(join_path(here, "../examples/stories/the-signal"))
    long = story.read_story(join_path(here, "fixtures/stories/long"))
    messy = story.read_story(join_path(here, "fixtures/stories/messy"))

    print "== gathered in plot order"
    for each s in [demo, long, messy]
        b = book.gather(s)
        names = []
        for each c in b.chapters
            names = append(names, c.number + " " + c.title)
        end for
        print "  " + b.title + " by [" + b.author + "], " + b.language + ", " + string(b.words) + " words: " + string(names)
        print "    missing " + string(b.missing) + ", left out " + string(b.left_out)
    end for

    print "== the manuscript"
    b = book.gather(demo)
    for each line in split(book.manuscript(b), nl)
        print "  | " + line
    end for
    print "  prose unchanged: " + string(find(book.manuscript(b), story.body(read(join_path(demo.folder, "chapters/01-the-signal.md")))) != nothing or find(book.manuscript(b), trim(story.body(read(join_path(demo.folder, "chapters/01-the-signal.md"))))) != nothing)

    print "== blocks and runs"
    sample = "She wrote *interference* in the log, **twice**, and_so_on." + nl + nl + "* * *" + nl + nl + "# A heading" + nl + nl + "An odd * mark and a _word_ here." + nl + nl + nl + nl + "---"
    for each bl in book.blocks(sample)
        parts = []
        for each r in bl.runs
            parts = append(parts, ("/" if r.italic else "") + ("!" if r.bold else "") + r.text)
        end for
        print "  " + bl.kind + ": " + string(parts)
    end for

    print "== the PDF, in the core faces"
    f = book.core_faces()
    print "  faces: " + f.name
    print "  writable: [" + book.unwritable(b, f) + "]"
    odd = b
    odd.chapters[0].body = "Zakład in Łódź."
    print "  not writable: " + book.unwritable(odd, f)
    d = book.pdf(b, f, unknown)
    bytes = gpdf.render(d)
    print "  pages: " + string(gpdf.page_count(d)) + ", starts " + mid(bytes, 0, 8) + ", same bytes twice " + string(gpdf.render(book.pdf(b, f, unknown)) = bytes)
    lb = book.gather(long)
    d = book.pdf(lb, f, unknown)
    print "  the long story: " + string(gpdf.page_count(d)) + " pages for " + string(count(lb.chapters)) + " chapters"
    big = lb
    for i = 0 to count(big.chapters) - 1
        text = big.chapters[i].body
        for k = 1 to 6
            big.chapters[i].body = big.chapters[i].body + nl + nl + text
        end for
    end for
    d = book.pdf(big, f, unknown)
    print "  seven times as long: " + string(gpdf.page_count(d)) + " pages"

    print "== the EPUB"
    members = book.epub(b, "2026-11-28T12:00:00Z")
    for each m in members
        print "  " + m.name + " (" + string(byte_count(m.data)) + " bytes)"
    end for
    print "  mimetype first: " + string(members[0].name = "mimetype" and members[0].data = "application/epub+zip")
    print "  identifier: " + book.identifier(b) + ", stable " + string(book.identifier(b) = book.identifier(book.gather(demo)))
    for each m in members
        if m.name = "OEBPS/chapter-01.xhtml" or m.name = "OEBPS/content.opf" then
            for each line in split(m.data, nl)
                print "  | " + line
            end for
        end if
    end for
    work = string(temp_dir())
    file = join_path(work, "book.epub")
    done = zip.write({file}file, members)
    listed = zip.members({file}file)
    print "  zipped: " + string(count(listed)) + " members, first " + listed[0].name + " " + listed[0].method
    again = join_path(work, "again.epub")
    done = zip.write({file}again, book.epub(b, "2026-11-28T12:00:00Z"))
    print "  same bytes twice: " + string(read(file) = read(again))
    gone = delete_tree({dir}work)
end program
