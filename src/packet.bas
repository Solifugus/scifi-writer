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
        return _fit("chat", intro, _story_sections(s, focus, unsaved), history, question, budget)
    end function

    ' A draft request: write chapter `number` from its beats, in about
    ' `words` words. The chapter's file is sent as it stands only when it
    ' already holds prose, since the draft replaces it. `reply` is the
    ' tokens kept for the answer, which the caller has taken off `budget`.
    function draft(s, number, words, unsaved, budget, reply)
        nl = chr(10)
        heading = story.plot_chapter(s, number)
        title = "" if is_unknown(heading) else heading.title
        intro = "You are drafting prose for a novelist. The author designs the plot; you write chapter " + number + " from its beats." + nl + nl + "Write every beat, in order, and invent no new events: what is not in a beat is texture (sensation, gesture, dialogue, thought), never plot. Follow the story's style and its rules. Keep the point of view and tense that story.md gives. Pick up from where the chapter before ends." + nl + nl + "Write only the chapter's prose, in Markdown: no title, no heading, no notes before or after it. Mark a scene break with a line holding * * *." + nl + nl + "The story's files follow, each under a line naming it."
        sections = []
        for each sec in _story_sections(s, number, unsaved)
            if sec.how = "whole, the chapter in view" then
                if count(story.paragraphs(sec.text)) > 0 then
                    sec.how = "as it stands; the draft replaces it"
                    sections = append(sections, sec)
                end if
            else
                sections = append(sections, sec)
            end if
        end for
        ask = "Write chapter " + number + (", “" + title + "”," if title != "" else "") + " in about " + _thousands(words) + " words. Its beats, in order:" + nl
        if not is_unknown(heading) then
            for each b in heading.beats
                ask = ask + nl + "- " + b.text
            end for
        end if
        p = _fit("draft", intro, sections, [], ask, budget)
        p.reply = reply
        return p
    end function

    ' A summary request: two or three sentences on one chapter's text, for
    ' its front matter, where the packets of later chapters find it.
    function summary(s, path, number, text, budget, reply)
        heading = story.plot_chapter(s, number)
        title = "" if is_unknown(heading) else heading.title
        intro = "You summarise the chapters of a story for its author, so that later chapters can be written without the whole text. Say what happens and what changes, plainly, in the story's own terms."
        sections = [_fixed(path, "whole, the chapter to summarise", story.body(text))]
        ask = "Summarise chapter " + number + (", “" + title + "”," if title != "" else "") + " in two or three sentences. Write only the summary, as plain prose on one line."
        p = _fit("summary", intro, sections, [], ask, budget)
        p.reply = reply
        return p
    end function

    ' A critique request: the chapter in view weighed against its beats,
    ' the story's people, earlier chapters, rules and style, as separate
    ' points in the form the critique file keeps.
    function critique(s, number, unsaved, budget, reply)
        nl = chr(10)
        heading = story.plot_chapter(s, number)
        title = "" if is_unknown(heading) else heading.title
        intro = "You critique a chapter of a story for its author, against the story's plot, people, earlier chapters, rules and style." + nl + nl + "Look at whether each of the chapter's beats happens, on the page rather than in summary, and nothing the plot keeps for later happens early; at consistency with the characters, settings and earlier chapters; at pacing; at voice and point of view; and at the rules and the style." + nl + nl + "Give four to ten points, the most important first. Each is a short name, then what is wrong, where in the chapter, and what would fix it, in one or two sentences. Do not rewrite the chapter. Write them as a Markdown list and nothing else, one per line: - **Name**: what is wrong and how to fix it." + nl + nl + "The story's files follow, each under a line naming it."
        ask = "Critique chapter " + number + (", “" + title + "”," if title != "" else "") + " against its beats:" + nl
        if not is_unknown(heading) then
            for each b in heading.beats
                ask = ask + nl + "- " + b.text
            end for
        end if
        p = _fit("critique", intro, _story_sections(s, number, unsaved), [], ask, budget)
        p.reply = reply
        return p
    end function

    ' A revision request: the chapter in view rewritten with the ticked
    ' critique items, and nothing else changed. `items` is [ { name, text } ].
    function revise(s, number, items, words, unsaved, budget, reply)
        nl = chr(10)
        heading = story.plot_chapter(s, number)
        title = "" if is_unknown(heading) else heading.title
        intro = "You revise a chapter of a story for its author." + nl + nl + "Make the changes asked for, and only those. Keep everything else as it is: the events, the beats, the voice, and every paragraph that needs no change, word for word. Invent no new events." + nl + nl + "Write the whole revised chapter's prose, in Markdown: no title, no heading, no notes before or after it, no list of what you changed. Mark a scene break with a line holding * * *." + nl + nl + "The story's files follow, each under a line naming it."
        sections = []
        for each sec in _story_sections(s, number, unsaved)
            if sec.how = "whole, the chapter in view" then
                sec.how = "whole, the chapter to revise"
            end if
            sections = append(sections, sec)
        end for
        ask = "Revise chapter " + number + (", “" + title + "”" if title != "" else "") + " (about " + _thousands(words) + " words), with these changes:" + nl
        for each it in items
            ask = ask + nl + "- " + it.name + ": " + it.text
        end for
        p = _fit("revise", intro, sections, [], ask, budget)
        p.reply = reply
        return p
    end function

    ' A study request: craft traits named and described from an author's
    ' passages (design §5a). `passages` is [ { part, text } ]; those that do
    ' not fit are left out, last first.
    function study(name, passages, budget, reply)
        nl = chr(10)
        intro = "You study prose for a novelist's style library. Name the craft traits that make these passages work, so that another writer can follow them without imitating this writer." + nl + nl + "Give five to eight traits, the most distinctive first. Each is a short name, then what it does on the page and why it works, in one or two sentences. Describe the technique in general terms that would fit any story: not by these passages' own images, places or events, which a writer following the trait would otherwise copy. Do not quote more than three words together, and do not name the writer, the book or its characters." + nl + nl + "Write them as a Markdown list and nothing else, one per line: - **Name**: what it does and why it works." + nl + nl + "The passages follow, each under a line naming it."
        sections = []
        for i = 0 to count(passages) - 1
            sec = _fixed(passages[i].part, "whole", story.body(passages[i].text))
            if i > 0 then
                sec.level = "optional"
            end if
            sections = append(sections, sec)
        end for
        p = _fit("study", intro, sections, [], "Name and describe the traits of these " + string(count(passages)) + " passage" + ("" if count(passages) = 1 else "s") + ".", budget)
        p.reply = reply
        return p
    end function

    ' How long a chapter's draft should be: its own `target_words`, else the
    ' story's `target_words` shared among the plot's chapters (to the
    ' nearest 50), else 1,500.
    function draft_words(s, number)
        for each c in s.chapters
            if c.number = number then
                w = _count(default(c.fields["target_words"], ""))
                if w > 0 then
                    return w
                end if
            end if
        end for
        total = _count(default(s.fields["target_words"], ""))
        if total > 0 and count(s.plot) > 0 then
            return max([50, round(total / count(s.plot) / 50) * 50])
        end if
        return 1500
    end function

    ' Assemble a packet and cut it back until it fits: the earliest
    ' chapters go back to their summaries first, then the oldest exchanges
    ' of the conversation. What was cut is listed in `cut`.
    function _fit(kind, intro, sections, turns, question, budget)
        cut = []
        p = _assemble(kind, intro, sections, turns, question, budget)
        while not p.fits
            i = _last_optional(sections)
            if is_unknown(i) then
                break
            end if
            cut = append(cut, sections[i].part + (" left out: the beats do not name it" if kind != "study" else " left out"))
            sections = remove(sections, i)
            p = _assemble(kind, intro, sections, turns, question, budget)
        end while
        while not p.fits
            i = _earliest_cuttable(sections)
            if is_unknown(i) then
                break
            end if
            sections[i] = _as_summary(sections[i])
            cut = append(cut, sections[i].part + " cut back to its summary")
            p = _assemble(kind, intro, sections, turns, question, budget)
        end while
        dropped = 0
        while not p.fits and count(turns) > 0
            turns = _drop_first(_drop_first(turns))
            dropped = dropped + 1
            p = _assemble(kind, intro, sections, turns, question, budget)
        end while
        if dropped > 0 then
            cut = append(cut, ("the conversation's first exchange" if dropped = 1 else "the conversation's first " + string(dropped) + " exchanges") + " left out")
        end if
        p.cut = cut
        return p
    end function

    ' A whole number written as text, or 0.
    function _count(v)
        t = trim(string(v))
        if t = "" or is_unknown(match(t, "^[0-9]+$")) then
            return 0
        end if
        return number(t)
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
        ' style.md is sent as the caller resolved it against the style
        ' library (the traits' descriptions, no author named), when it did.
        if has(s, "style") then
            if s.style.text != "" then
                out = append(out, _fixed("style.md", s.style.how, s.style.text))
            end if
        else if exists(join_path(s.folder, "style.md")) then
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

        ' The people and places, all of them. With a chapter in view, those
        ' its beats name are kept; the rest are sent while there is room,
        ' and are the first thing left out when there is not: a model that
        ' is not told the observatory's name invents one.
        named = []
        if focus != "" then
            beats = ""
            heading = story.plot_chapter(s, focus)
            if not is_unknown(heading) then
                for each b in heading.beats
                    beats = beats + b.text + chr(10)
                end for
            end if
            for each p in story.named_in(s, beats)
                named = append(named, p.path)
            end for
        end if
        for each p in concat(s.characters, s.settings)
            if focus = "" then
                out = append(out, _fixed(p.path, "whole", _text(s, p.path, unsaved)))
            else if contains(named, p.path) then
                out = append(out, _fixed(p.path, "named in chapter " + focus + "'s beats", _text(s, p.path, unsaved)))
            else
                sec = _fixed(p.path, "whole; the beats do not name it", _text(s, p.path, unsaved))
                sec.level = "optional"
                out = append(out, sec)
            end if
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
            ' A chapter is sent as its prose: its front matter is bookkeeping
            ' (status, words) that a model only reports back as a fault.
            text = story.body(_text(s, c.path, unsaved))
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

    ' The last person or place the beats do not name, if any.
    function _last_optional(sections)
        for i = count(sections) - 1 to 0 step -1
            if sections[i].level = "optional" then
                return i
            end if
        end for
        return unknown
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
                 fits: tokens <= budget, cut: [], reply: 0 }
    end function

    ' ------------------------------------------------------------ helpers

    ' A file's text: the editor's unsaved copy if there is one, else the
    ' disk; without its HTML comments, which are the author's notes.
    function _text(s, path, unsaved)
        for each u in unsaved
            if u.path = path then
                return story.uncomment(u.text)
            end if
        end for
        return story.uncomment(read(join_path(s.folder, path)))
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
