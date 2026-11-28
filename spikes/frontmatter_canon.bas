' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Spike D, the real-world half: does every Markdown file of a real canon read
' and render back byte for byte? The unit test (tests/frontmatter_test.bas)
' proves the subset on blank templates; this runs it over a real tree, which
' is not copied here because it holds a series' unpublished plot.
'
' Run:  gbasic spikes/frontmatter_canon.bas [folder]   (default ~/development/whatif/world)

load frontmatter from "../src/frontmatter.bas"

program main(args)
    root = args[0] if count(args) > 0 else join_path(env("HOME"), "development/whatif/world")
    total = 0
    same = 0
    with_front = 0
    for each e in files(root, "**/*.md")
        total = total + 1
        text = read(e.path)
        doc = frontmatter.parse(text)
        if not doc.ok then
            print "REFUSED " + e.relative + ": line " + string(doc.line) + ": " + doc.error
        else if frontmatter.render(doc) != text then
            print "CHANGED " + e.relative
        else
            same = same + 1
            if doc.has_front then
                with_front = with_front + 1
            end if
        end if
    end for
    print string(same) + " of " + string(total) + " files read and render back unchanged (" + string(with_front) + " with front matter)"
end program
