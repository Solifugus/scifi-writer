' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' packet -- what a request sends the model (design §5), built before
' anything is sent, so the Packet tab can show exactly what will go.
'
' A packet is
'   { kind, system, messages, parts, chars, tokens, budget, fits, cut }
' messages  [ { role, content } ]: the conversation, the new question last
' parts     [ { part, how, chars } ], in the order they are sent
' cut       [ text ]: what was shortened or left out to fit
' Sizes are characters. Tokens are estimated at four characters each, which
' is near enough for English prose to decide what fits; `budget` is the
' tokens the model's context window leaves after room for its answer.

library packet

    load story from "story.bas"

    ' A chat request: the story, the conversation so far and a question.
    ' `focus` is the chapter number the author is looking at, or "".
    ' `unsaved` is [ { path, text } ]: text in the editor that stands in for
    ' the file on disk, since the author is talking about what they see.
    function chat(s, focus, history, question, unsaved, budget)
        nl = chr(10)
        intro = "You are talking with an author about a story they are building. The author designs the plot and the people in it; you help them think it through. Answer plainly and briefly, about this story. Do not write the story's prose unless you are asked to." + nl + nl + "The story's files follow, each under a line naming it."
        if focus != "" then
            heading = story.plot_chapter(s, focus)
            intro = intro + nl + nl + "The author is looking at chapter " + focus + ("" if is_unknown(heading) else ": " + heading.title) + "."
        end if
        sections = _story_sections(s, focus, unsaved)
        turns = history
        cut = []
        p = _assemble("chat", intro, sections, turns, question, budget)

        ' Too big: the earliest chapters go back to their summaries first,
        ' then the oldest exchanges of the conversation.
        while not p.fits
            i = _earliest_cuttable(sections)
            if is_unknown(i) then
                break
            end if
            sections[i] = _as_summary(sections[i])
            cut = append(cut, sections[i].part + " cut back to its summary")
            p = _assemble("chat", intro, sections, turns, question, budget)
        end while
        dropped = 0
        while not p.fits and count(turns) > 0
            turns = _drop_first(_drop_first(turns))
            dropped = dropped + 1
            p = _assemble("chat", intro, sections, turns, question, budget)
        end while
        if dropped > 0 then
            cut = append(cut, ("the conversation's first exchange" if dropped = 1 else "the conversation's first " + string(dropped) + " exchanges") + " left out")
        end if
        p.cut = cut
        return p
    end function

    ' The packet as the Packet tab shows it: everything, in the order sent.
    function render(p)
        nl = chr(10)
        out = "===== system =====" + nl + p.system + nl
        for each m in p.messages
            out = out + nl + "===== " + m.role + " =====" + nl + m.content + nl
        end for
        return out
    end function

    ' One line saying how big it is and whether it fits.
    function size_line(p)
        line = _thousands(p.chars) + " characters, about " + _thousands(p.tokens) + " tokens of " + _thousands(p.budget)
        if not p.fits then
            return line + ": too big to send, even cut back"
        end if
        if count(p.cut) > 0 then
            return line + ", cut back to fit"
        end if
        return line
    end function

    ' ------------------------------------------------------------ sections

    ' The story's files as sections { part, how, text, level, full, summary }.
    ' `level` is "fixed" for what is never cut, else "whole", "ends" or
    ' "summary" for a chapter; `full` and `summary` keep what a chapter
    ' can be cut back to.
    function _story_sections(s, focus, unsaved)
        out = [_fixed("story.md", "whole", _text(s, "story.md", unsaved))]
        if exists(join_path(s.folder, "style.md")) then
            out = append(out, _fixed("style.md", "whole", _text(s, "style.md", unsaved)))
        end if
        ticked = []
        for each r in story.read_rules(_text(s, "rules.md", unsaved) if exists(join_path(s.folder, "rules.md")) else "")
            if r.on then
                ticked = append(ticked, "- " + r.text)
            end if
        end for
        if count(ticked) > 0 then
            out = append(out, _fixed("rules.md", _plural(count(ticked), "ticked rule"), join(ticked, chr(10))))
        end if
        if exists(join_path(s.folder, "plot.md")) then
            out = append(out, _fixed("plot.md", "whole", _text(s, "plot.md", unsaved)))
        end if

        ' The people and places: those the chapter's beats name, or all of
        ' them when no chapter is in view.
        people = concat(s.characters, s.settings)
        how = "whole"
        if focus != "" then
            beats = ""
            heading = story.plot_chapter(s, focus)
            if not is_unknown(heading) then
                for each b in heading.beats
                    beats = beats + b.text + chr(10)
                end for
            end if
            people = story.named_in(s, beats)
            how = "named in chapter " + focus + "'s beats"
        end if
        for each p in people
            out = append(out, _fixed(p.path, how, _text(s, p.path, unsaved)))
        end for

        ' The chapters, in number order. With one in view: it and the one
        ' before it whole, the one before that by its ends, the rest by
        ' their summaries (design §5). With none, every chapter whole.
        chapters = _by_number(s.chapters)
        before = []
        for each c in chapters
            if focus != "" and number(c.number) < number(focus) then
                before = append(before, c.path)
            end if
        end for
        for each c in chapters
            text = _text(s, c.path, unsaved)
            sec = { part: c.path, how: "whole", text: text, level: "whole",
                    full: text, summary: _summary(c, text), ends: _ends(text) }
            if focus != "" then
                at = _index(before, c.path)
                if c.number = focus then
                    sec.how = "whole, the chapter in view"
                    sec.level = "fixed"
                else if is_unknown(at) then
                    sec = _as_summary(sec)
                else if at = count(before) - 1 then
                    sec.how = "whole, the chapter before"
                else if at = count(before) - 2 then
                    sec = _as_ends(sec)
                else
                    sec = _as_summary(sec)
                end if
            end if
            out = append(out, sec)
        end for
        return out
    end function

    function _fixed(part, how, text)
        return { part: part, how: how, text: text, level: "fixed", full: text,
                 summary: { how: how, text: text }, ends: { how: how, text: text } }
    end function

    ' A chapter's summary from its front matter, or its first paragraph.
    function _summary(c, text)
        if c.summary != "" then
            return { how: "summary", text: c.summary }
        end if
        paras = story.paragraphs(text)
        if count(paras) = 0 then
            return { how: "nothing written yet", text: "(nothing written yet)" }
        end if
        return { how: "first paragraph (it has no summary)", text: paras[0] }
    end function

    ' A chapter's first and last two paragraphs, when it has more than four.
    function _ends(text)
        paras = story.paragraphs(text)
        if count(paras) <= 4 then
            return { how: "whole", text: text }
        end if
        nl = chr(10)
        return { how: "first and last paragraphs",
                 text: paras[0] + nl + nl + paras[1] + nl + nl + "[…]" + nl + nl +
                       paras[count(paras) - 2] + nl + nl + paras[count(paras) - 1] }
    end function

    function _as_summary(sec)
        sec.level = "summary"
        sec.how = sec.summary.how
        sec.text = sec.summary.text
        return sec
    end function

    function _as_ends(sec)
        sec.level = "ends"
        sec.how = sec.ends.how
        sec.text = sec.ends.text
        return sec
    end function

    ' The first chapter still sent whole or by its ends, if any.
    function _earliest_cuttable(sections)
        for i = 0 to count(sections) - 1
            if sections[i].level = "whole" or sections[i].level = "ends" then
                return i
            end if
        end for
        return unknown
    end function

    ' ------------------------------------------------------------ assembly

    function _assemble(kind, intro, sections, turns, question, budget)
        nl = chr(10)
        system = intro
        parts = [{ part: "instructions", how: "what the model is asked to be", chars: len(intro) }]
        for each sec in sections
            block = "----- " + sec.part + " (" + sec.how + ") -----" + nl + trim(sec.text) + nl
            system = system + nl + nl + block
            parts = append(parts, { part: sec.part, how: sec.how, chars: len(block) })
        end for
        messages = []
        said = 0
        for each t in turns
            messages = append(messages, { role: t.role, content: t.content })
            said = said + len(t.content)
        end for
        if count(turns) > 0 then
            parts = append(parts, { part: "the conversation", how: _plural(count(turns), "earlier message"), chars: said })
        end if
        messages = append(messages, { role: "user", content: question })
        parts = append(parts, { part: "the question", how: "as typed", chars: len(question) })
        chars = len(system) + said + len(question)
        tokens = floor((chars + 3) / 4)
        return { kind: kind, system: system, messages: messages, parts: parts,
                 chars: chars, tokens: tokens, budget: budget,
                 fits: tokens <= budget, cut: [] }
    end function

    ' ------------------------------------------------------------ helpers

    ' A file's text: the editor's unsaved copy if there is one, else the disk.
    function _text(s, path, unsaved)
        for each u in unsaved
            if u.path = path then
                return u.text
            end if
        end for
        return read(join_path(s.folder, path))
    end function

    ' Chapters with a number, in numeric order (insertion sort: a story has
    ' tens of chapters, not thousands).
    function _by_number(chapters)
        out = []
        for each c in chapters
            if c.number != "" then
                at = count(out)
                for i = count(out) - 1 to 0 step -1
                    if number(out[i].number) > number(c.number) then
                        at = i
                    end if
                end for
                out = insert(out, at, c)
            end if
        end for
        return out
    end function

    function _index(items, x)
        for i = 0 to count(items) - 1
            if items[i] = x then
                return i
            end if
        end for
        return unknown
    end function

    function _drop_first(items)
        out = []
        for i = 1 to count(items) - 1
            out = append(out, items[i])
        end for
        return out
    end function

    function _plural(n, what)
        return string(n) + " " + what + ("" if n = 1 else "s")
    end function

    ' 12345 -> "12,345"
    function _thousands(n)
        t = string(n)
        out = ""
        while len(t) > 3
            out = "," + mid(t, len(t) - 3, 3) + out
            t = mid(t, 0, len(t) - 3)
        end while
        return t + out
    end function

end library
