' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Spike A: can the three-pane window be declared, opened offscreen and driven
' the way a person would drive it, so that later stages can be tested without
' a display?
'
' Run:  QT_QPA_PLATFORM=offscreen gbasic spikes/window.bas

window writer( title: "scifi-writer spike", width: 1000, height: 640 )
    row( margin: 6, spacing: 6 )
        column( spacing: 4 )
            text parts_label( label: "Story" )
            memo parts( label: "" )
        end column
        column( spacing: 4 )
            text file_label( label: "chapters/01-the-signal.md" )
            memo prose( label: "" )
            markdown preview()
            row
                button show_preview( text: "Preview" )
                stretch()
                text words( label: "0 words" )
            end row
        end column
        column( spacing: 4 )
            memo chat( label: "" )
            field ask( label: "" )
            button send( text: "Send" )
        end column
    end row

    on show_preview.pressed
        writer.set("preview", "text", writer.read("prose"))
        writer.write("words", string(count_words(writer.read("prose"))) + " words")
    end on

    on send.pressed
        g.sent = g.sent + 1
        writer.write("chat", writer.read("chat") + "You: " + writer.read("ask") + chr(10))
        writer.write("ask", "")
    end on
end window

function count_words(text)
    n = 0
    for each w in split(replace(text, chr(10), " "), " ")
        if trim(w) != "" then
            n = n + 1
        end if
    end for
    return n
end function

program main(args)
    g = { sent: 0 }

    if not ui.can_display() then
        print "no display"
        return
    end if

    print "declaration passes its rules: " + string(ui.check(writer))
    ui.open(writer)

    writer.write("parts", "Story" + chr(10) + "Plot" + chr(10) + "Chapters" + chr(10) + "  1 drafted")
    writer.write("prose", "The pulse came at *3:12*, the way it always did." + chr(10) + chr(10) + "* * *" + chr(10) + chr(10) + "She logged it as noise.")
    writer.invoke("show_preview", "press")
    print "word count shown:             " + writer.read("words")
    ' The preview's `text` reads back as written (until gBASIC's fix of
    ' 2026-12-02 it was Qt's own re-serialization, `* * *` becoming `- - -`).
    ' The memo stays the source of a chapter's text either way.
    print "preview reads back as written: " + string(writer.read("preview", "text") = writer.read("prose"))
    print "preview renders emphasis:     " + string(find(writer.read("preview", "shown_text"), "*3:12*") = nothing)

    writer.write("ask", "Does chapter 2 move too fast?")
    writer.invoke("send", "press")
    print "chat after one send:          " + replace(writer.read("chat"), chr(10), " | ")
    print "field cleared:                " + string(writer.read("ask") = "")
    print "handler state reached main:   " + string(g.sent)
    ui.stop()
end program
