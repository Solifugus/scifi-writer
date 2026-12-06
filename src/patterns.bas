' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' patterns -- phrasings to flag in a draft (design §5a, `patterns.md`).
' A model's habits are what is being caught, so no model judges: each
' pattern is a regular expression, or one of a few checks built in here and
' named in words.
'
'   - [x] A shiver down the spine: `shiver (ran|went) (down|up)`
'   - [x] A chapter that ends on a one-line paragraph
'   - [x] Delve, a model's word: `\bdelve` (model: mistral-nemo)
'
' Matching ignores case. Positions are those of the file as the editor
' shows it, front matter included, so a match goes straight to the memo:
' lines from 1, columns from 1, counted in characters.

library patterns

    load story from "story.bas"
    load measure from "measure.bas"

    ' Read a patterns.md. Returns
    '   { patterns: [ { on, what, pattern, builtin, model, line } ],
    '     problems: [ { line, what } ] }
    ' `builtin` names a check made here ("" for a regular expression); an
    ' item that is neither is a problem, and so is a pattern that does not
    ' compile.
    function read_patterns(text)
        out = []
        problems = []
        lines = split(replace(text, chr(13), ""), chr(10))
        for i = 0 to count(lines) - 1
            raw = trim(lines[i])
            m = match(raw, "^- \\[([ xX])\\]\\s+(.*)$")
            if not is_unknown(m) then
                item = { on: m.groups[0] != " ", what: trim(m.groups[1]), pattern: "",
                         builtin: "", model: "", line: i + 1 }
                tail = match(item.what, "\\s*\\(model:\\s*([^)]*)\\)\\s*$")
                if not is_unknown(tail) then
                    item.model = trim(tail.groups[0])
                    item.what = trim(mid(item.what, 0, tail.start))
                end if
                code_at = match(item.what, ":?\\s*`([^`]+)`\\s*$")
                if not is_unknown(code_at) then
                    item.pattern = code_at.groups[0]
                    item.what = trim(mid(item.what, 0, code_at.start))
                    compiled = try regex(item.pattern, "i")
                    if error then
                        problems = append(problems, { line: i + 1, what: "the pattern for “" + item.what + "” does not compile: " + error.message })
                        item.on = false
                    end if
                else
                    item.builtin = _builtin_for(item.what)
                    if item.builtin = "" then
                        problems = append(problems, { line: i + 1, what: "“" + item.what + "” has no pattern in `backticks` and is not a check this application knows" })
                        item.on = false
                    end if
                end if
                out = append(out, item)
            end if
        end for
        return { patterns: out, problems: problems }
    end function

    ' The checks built in, by the words that name them.
    function _builtin_for(what)
        w = lower(what)
        if not is_unknown(match(w, "one[- ](line|sentence) paragraph")) then
            return "one_line_ending"
        end if
        return ""
    end function

    ' Every match of the ticked patterns in a file's text, in order of
    ' position: [ { line, column, line2, column2, what, found } ].
    ' `column2` is the position just after the match, as the `selection` property and
    ' `highlight_text` take it.
    function check(pats, text)
        lines = split(replace(text, chr(13), ""), chr(10))
        first = _body_start(text, lines)
        found = []
        for each p in pats
            if p.on and p.pattern != "" then
                re = regex(p.pattern, "i")
                for i = first to count(lines) - 1
                    for each m in match_all(lines[i], re)
                        if m.length > 0 then
                            found = append(found, { line: i + 1, column: m.start + 1,
                                                    line2: i + 1, column2: m.start + m.length + 1,
                                                    what: p.what, found: m.text })
                        end if
                    end for
                end for
            else if p.on and p.builtin = "one_line_ending" then
                hit = _one_line_ending(lines, first)
                if not is_unknown(hit) then
                    found = append(found, merge(hit, { what: p.what }))
                end if
            end if
        end for
        return _by_position(found)
    end function

    ' The last paragraph, when it is a single sentence and the chapter has
    ' more than one paragraph. (A model writes each paragraph on one line,
    ' so "one-line" is read as one sentence.)
    function _one_line_ending(lines, first)
        last = -1
        for i = count(lines) - 1 to first step -1
            if trim(lines[i]) != "" then
                last = i
                break
            end if
        end for
        if last < 0 or trim(lines[last]) = "* * *" then
            return unknown
        end if
        start = last
        while start > first and trim(lines[start - 1]) != ""
            start = start - 1
        end while
        para = []
        for i = start to last
            para = append(para, trim(lines[i]))
        end for
        if count(measure.sentences(join(para, " "))) != 1 then
            return unknown
        end if
        earlier = false
        for i = first to start - 1
            if trim(lines[i]) != "" and trim(lines[i]) != "* * *" then
                earlier = true
            end if
        end for
        if not earlier then
            return unknown
        end if
        return { line: start + 1, column: 1, line2: last + 1, column2: len(lines[last]) + 1,
                 found: join(para, " ") }
    end function

    ' The index of the first line after the front matter (0 when none).
    function _body_start(text, lines)
        b = story.body(text)
        if b = text then
            return 0
        end if
        return count(lines) - count(split(replace(b, chr(13), ""), chr(10)))
    end function

    function _by_position(found)
        out = []
        for each f in found
            at = count(out)
            for i = count(out) - 1 to 0 step -1
                o = out[i]
                if o.line > f.line or (o.line = f.line and o.column > f.column) then
                    at = i
                end if
            end for
            out = insert(out, at, f)
        end for
        return out
    end function

end library
