' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' critique -- a chapter's critique items, and how a revision differs from
' the text it would replace (design §2.5-6).
'
' A chapter's critique is a checklist beside the story's other files,
' critiques/<chapter file>, one item per line:
'
'   - [ ] **Beat 2 happens offstage**: Halvorsen's refusal is reported...
'
' The author ticks the items to act on (in the window or any editor) and
' Revise sends the ticked ones. Pattern matches join the list as items of
' their own, so a habit can be revised away like any other point.

library critique

    load frontmatter from "frontmatter.bas"

    ' Where a chapter's critique is kept: "critiques/02-the-lamp.md".
    function file_for(chapter_path)
        return "critiques/" + file_name(chapter_path)
    end function

    ' A critique file's items: [ { on, name, text, line } ].
    function read_items(text)
        out = []
        lines = split(replace(text, chr(13), ""), chr(10))
        for i = 0 to count(lines) - 1
            m = match(lines[i], "^- \\[([ xX])\\]\\s+\\*\\*(.+?)\\*\\*\\s*:?\\s*(.*)$")
            if not is_unknown(m) then
                out = append(out, { on: m.groups[0] != " ", name: trim(m.groups[1]),
                                    text: trim(m.groups[2]), line: i + 1 })
            end if
        end for
        return out
    end function

    ' The critique file for a chapter: who made it and when, then the items
    ' (the model's, then one per pattern match), all unticked.
    function items_file(number, title, by, when, items, matches)
        nl = chr(10)
        out = "---" + nl + "chapter: " + number + nl + "by: " + by + nl + "when: " + when + nl + "---" + nl + nl
        out = out + "# Critique of chapter " + number + (": " + title if title != "" else "") + nl + nl
        out = out + "<!-- Tick the items to act on; Revise sends the ticked ones. Edit, add or delete items freely. -->" + nl + nl
        for each it in items
            out = out + "- [ ] **" + it.name + "**: " + it.text + nl
        end for
        for each it in pattern_items(matches)
            out = out + "- [ ] **" + it.name + "**: " + it.text + nl
        end for
        return out
    end function

    ' A pattern match as an item: what was found, where, and that it is to
    ' be said another way.
    function pattern_items(matches)
        out = []
        for each f in matches
            out = append(out, { name: "Pattern: " + f.what,
                                text: "“" + f.found + "” (line " + string(f.line) + "): say this another way, or cut it." })
        end for
        return out
    end function

    ' The text with the item on `line` ticked if it was not, and unticked if
    ' it was.
    function toggle(text, line)
        lines = split(text, chr(10))
        if line < 1 or line > count(lines) then
            return text
        end if
        raw = lines[line - 1]
        if starts_with(raw, "- [ ]") then
            lines[line - 1] = "- [x]" + mid(raw, 5, len(raw))
        else if starts_with(raw, "- [x]") or starts_with(raw, "- [X]") then
            lines[line - 1] = "- [ ]" + mid(raw, 5, len(raw))
        end if
        return join(lines, chr(10))
    end function

    ' ------------------------------------------------------------ comparing

    ' How `after` differs from `before`, both chapter bodies, as Markdown for
    ' the preview: paragraphs that stayed are shown plain, removed ones
    ' struck through, added ones in bold, and a changed paragraph word by
    ' word. Returns { markdown, kept, changed, added, removed }.
    function differences(before, after)
        a = _paras(before)
        b = _paras(after)
        pairs = _lcs(a, b)
        out = []
        counts = { kept: 0, changed: 0, added: 0, removed: 0 }
        i = 0
        j = 0
        for each p in concat(pairs, [{ i: count(a), j: count(b) }])
            ' The paragraphs between two that stayed: pair them off as
            ' changed, and the rest are removed or added.
            gap_a = p.i - i
            gap_b = p.j - j
            both = min([gap_a, gap_b])
            for k = 0 to both - 1
                out = append(out, _words_diff(a[i + k], b[j + k]))
                counts.changed = counts.changed + 1
            end for
            for k = both to gap_a - 1
                out = append(out, "~~" + a[i + k] + "~~")
                counts.removed = counts.removed + 1
            end for
            for k = both to gap_b - 1
                out = append(out, "**" + b[j + k] + "**")
                counts.added = counts.added + 1
            end for
            if p.i < count(a) then
                out = append(out, a[p.i])
                counts.kept = counts.kept + 1
            end if
            i = p.i + 1
            j = p.j + 1
        end for
        return merge(counts, { markdown: join(out, chr(10) + chr(10)) })
    end function

    ' A changed paragraph, word by word.
    function _words_diff(x, y)
        a = split(x, " ")
        b = split(y, " ")
        pairs = _lcs(a, b)
        out = []
        i = 0
        j = 0
        for each p in concat(pairs, [{ i: count(a), j: count(b) }])
            gone = []
            for k = i to p.i - 1
                gone = append(gone, a[k])
            end for
            came = []
            for k = j to p.j - 1
                came = append(came, b[k])
            end for
            if count(gone) > 0 then
                out = append(out, "~~" + join(gone, " ") + "~~")
            end if
            if count(came) > 0 then
                out = append(out, "**" + join(came, " ") + "**")
            end if
            if p.i < count(a) then
                out = append(out, a[p.i])
            end if
            i = p.i + 1
            j = p.j + 1
        end for
        return join(out, " ")
    end function

    ' The longest common subsequence of two lists, as the index pairs
    ' [ { i, j } ] that match, in order.
    function _lcs(a, b)
        n = count(a)
        m = count(b)
        ' table[i][j]: the length of the LCS of a[i:] and b[j:]
        t = []
        for i = 0 to n
            row = []
            for j = 0 to m
                row = append(row, 0)
            end for
            t = append(t, row)
        end for
        for i = n - 1 to 0 step -1
            for j = m - 1 to 0 step -1
                if a[i] = b[j] then
                    t[i][j] = t[i + 1][j + 1] + 1
                else
                    t[i][j] = max([t[i + 1][j], t[i][j + 1]])
                end if
            end for
        end for
        pairs = []
        i = 0
        j = 0
        while i < n and j < m
            if a[i] = b[j] then
                pairs = append(pairs, { i: i, j: j })
                i = i + 1
                j = j + 1
            else if t[i + 1][j] >= t[i][j + 1] then
                i = i + 1
            else
                j = j + 1
            end if
        end while
        return pairs
    end function

    function _paras(text)
        out = []
        for each p in split(replace(trim(text), chr(13), ""), chr(10) + chr(10))
            t = trim(replace(p, chr(10), " "))
            if t != "" then
                out = append(out, t)
            end if
        end for
        return out
    end function

end library
