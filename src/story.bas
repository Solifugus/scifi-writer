' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' story -- a story folder on disk (design §3): read into records, checked for
' what is missing, listed for the window's tree, and started from the
' templates.
'
' Paths a caller is given back are RELATIVE to the story folder
' ("chapters/01-the-signal.md"), so they read the same on every machine and
' in every golden. A chapter's number is TEXT without leading zeros ("1"),
' the same whether it came from plot.md, a file name or front matter.

library story

    load frontmatter from "frontmatter.bas"

    ' Whether a folder holds a story: it has a story.md.
    function is_story(folder)
        return exists(join_path(folder, "story.md"))
    end function

    ' ------------------------------------------------------------ reading

    ' Read a whole story. Returns
    '   { folder, title, fields, plot, rules, characters, settings,
    '     chapters, notes, problems }
    ' plot       [ { number, title, line, beats: [ { text, line } ] } ]
    ' rules      [ { on, text, line } ]
    ' characters [ { path, name, fields } ]   settings likewise
    ' chapters   [ { path, number, title, status, summary, words, fields } ]
    ' notes      [ path ]
    ' problems   [ { path, line, what } ], line 0 meaning the whole file
    ' Nothing is refused: a file that does not read is a problem, and the
    ' rest of the story still loads.
    function read_story(folder)
        s = { folder: folder, title: "", fields: {}, plot: [], rules: [],
              characters: [], settings: [], chapters: [], notes: [],
              problems: [] }
        problems = []

        doc = frontmatter.parse(read(join_path(folder, "story.md")))
        if doc.ok then
            s.fields = frontmatter.fields(doc)
        else
            problems = append(problems, _problem("story.md", doc.line, "front matter: " + doc.error))
        end if
        s.title = trim(default(s.fields["title"], ""))
        if s.title = "" then
            s.title = title_from_name(file_name(folder))
        end if

        if exists(join_path(folder, "plot.md")) then
            got = read_plot(read(join_path(folder, "plot.md")))
            s.plot = got.chapters
            problems = concat(problems, got.problems)
        else
            problems = append(problems, _problem("plot.md", 0, "there is no plot.md"))
        end if

        if exists(join_path(folder, "rules.md")) then
            s.rules = read_rules(read(join_path(folder, "rules.md")))
        end if

        got = _named(folder, "characters")
        s.characters = got.items
        problems = concat(problems, got.problems)
        got = _named(folder, "settings")
        s.settings = got.items
        problems = concat(problems, got.problems)
        got = _chapters(folder)
        s.chapters = got.items
        problems = concat(problems, got.problems)
        s.notes = _md_files(folder, "notes")

        s.problems = _in_order(concat(problems, _check(s)))
        return s
    end function

    ' Problems by file (story.md, plot.md, then the rest by path) and line.
    function _in_order(problems)
        out = []
        for each p in problems
            at = count(out)
            while at > 0 and _before(p, out[at - 1])
                at = at - 1
            end while
            out = insert(out, at, p)
        end for
        return out
    end function

    function _before(a, b)
        ka = _file_rank(a.path)
        kb = _file_rank(b.path)
        if ka != kb then
            return ka < kb
        end if
        return a.line < b.line
    end function

    function _file_rank(path)
        if path = "story.md" then
            return "0"
        else if path = "plot.md" then
            return "1"
        end if
        return "2" + path
    end function

    ' plot.md: each `##` heading a chapter, each `-` item under it a beat.
    ' An indented line continues the beat above it. Returns
    ' { chapters, problems }.
    function read_plot(text)
        chapters = []
        problems = []
        lines = split(uncomment(text), chr(10))
        for i = 0 to count(lines) - 1
            raw = lines[i]
            t = trim(raw)
            last = count(chapters) - 1
            if starts_with(raw, "## ") then
                h = _heading(trim(mid(raw, 3, len(raw))))
                if h.number = "" then
                    problems = append(problems, _problem("plot.md", i + 1, "the heading “" + h.title + "” has no chapter number"))
                end if
                chapters = append(chapters, { number: h.number, title: h.title, line: i + 1, beats: [] })
            else if last >= 0 and t != "" and _indent(raw) = 0 and (starts_with(t, "- ") or starts_with(t, "* ")) then
                chapters[last].beats = append(chapters[last].beats, { text: trim(mid(t, 2, len(t))), line: i + 1 })
            else if last >= 0 and t != "" and _indent(raw) > 0 and count(chapters[last].beats) > 0 then
                b = count(chapters[last].beats) - 1
                chapters[last].beats[b].text = chapters[last].beats[b].text + " " + t
            end if
        end for
        return { chapters: chapters, problems: problems }
    end function

    ' rules.md: `- [x] rule` is on, `- [ ] rule` is off.
    function read_rules(text)
        rules = []
        lines = split(text, chr(10))
        for i = 0 to count(lines) - 1
            t = trim(lines[i])
            if starts_with(t, "- [x] ") or starts_with(t, "- [X] ") then
                rules = append(rules, { on: true, text: trim(mid(t, 6, len(t))), line: i + 1 })
            else if starts_with(t, "- [ ] ") then
                rules = append(rules, { on: false, text: trim(mid(t, 6, len(t))), line: i + 1 })
            end if
        end for
        return rules
    end function

    ' ------------------------------------------------------------ checks

    ' What is missing or does not agree (design §10, stage 2).
    function _check(s)
        problems = []
        numbers = []
        for each c in s.plot
            if c.number != "" and contains(numbers, c.number) then
                problems = append(problems, _problem("plot.md", c.line, "chapter " + c.number + " appears twice"))
            end if
            numbers = append(numbers, c.number)
            if count(c.beats) = 0 then
                problems = append(problems, _problem("plot.md", c.line, "chapter " + (c.number + " " if c.number != "" else "") + "“" + c.title + "” has no beats"))
            end if
        end for

        seen = []
        for each f in s.chapters
            if f.number = "" then
                continue
            end if
            if contains(seen, f.number) then
                problems = append(problems, _problem(f.path, 0, "another file is also chapter " + f.number))
            end if
            seen = append(seen, f.number)
            heading = plot_chapter(s, f.number)
            if is_unknown(heading) then
                problems = append(problems, _problem(f.path, 0, "no heading in plot.md is chapter " + f.number))
            else if f.title != "" and f.title != heading.title then
                problems = append(problems, _problem(f.path, 0, "titled “" + f.title + "” here but “" + heading.title + "” in plot.md"))
            end if
            stated = trim(default(f.fields["chapter"], ""))
            if stated != "" and _number(stated) != f.number then
                problems = append(problems, _problem(f.path, 0, "its front matter says chapter " + stated + " but its file name says " + f.number))
            end if
        end for

        for each n in unknown_names(s)
            problems = append(problems, _problem("plot.md", n.line, "a beat names “" + n.name + "”, who has no character or setting file"))
        end for
        return problems
    end function

    ' The plot heading with this number, or unknown.
    function plot_chapter(s, number)
        for each c in s.plot
            if c.number = number then
                return c
            end if
        end for
        return unknown
    end function

    ' The characters and settings a text names, in the story's order: each
    ' whose name, or a word of it, or its file stem appears as a word in the
    ' text. "Ada" names Ada Okafor; so does "ada" in the stem ada.md.
    ' Returns [ { path, name, fields } ].
    function named_in(s, text)
        said = []
        for each tok in split(replace(replace(text, chr(10), " "), "-", " "), " ")
            said = append(said, lower(_bare(tok)))
        end for
        found = []
        for each p in concat(s.characters, s.settings)
            hit = false
            for each w in split(p.name + " " + replace(stem(p.path), "-", " "), " ")
                w = lower(_bare(w))
                if len(w) > 2 and contains(said, w) then
                    hit = true
                end if
            end for
            if hit then
                found = append(found, p)
            end if
        end for
        return found
    end function

    ' Capitalised words in the beats that no character or setting is called,
    ' each once, at its first beat: [ { name, line } ].
    '
    ' A word that opens a sentence is capitalised anyway, so a word counts
    ' only if it is capitalised somewhere else too; a name that only ever
    ' opens sentences is missed. Only A-Z count as capitals (gBASIC's case
    ' folding is ASCII). Words a story uses that are neither characters nor
    ' settings ("Earth") go in story.md's `known:` list.
    function unknown_names(s)
        known = ["i"]
        for each p in concat(s.characters, s.settings)
            for each w in split(p.name + " " + replace(stem(p.path), "-", " "), " ")
                known = append(known, lower(_bare(w)))
            end for
        end for
        listed = default(s.fields["known"], [])
        if type(listed) = "string" then
            listed = split(listed, ",")
        end if
        for each w in listed
            known = append(known, lower(trim(w)))
        end for

        found = []
        mid_names = []
        for each c in s.plot
            for each b in c.beats
                start = true
                for each tok in split(b.text, " ")
                    w = _bare(tok)
                    if _capitalised(w) and not contains(known, lower(w)) then
                        if not _has_name(found, w) then
                            found = append(found, { name: w, line: b.line })
                        end if
                        if not start then
                            mid_names = append(mid_names, w)
                        end if
                    end if
                    if tok != "" then
                        start = _ends_sentence(tok)
                    end if
                end for
            end for
        end for

        names = []
        for each f in found
            if contains(mid_names, f.name) then
                names = append(names, f)
            end if
        end for
        return names
    end function

    function _has_name(found, w)
        for each f in found
            if f.name = w then
                return true
            end if
        end for
        return false
    end function

    function _capitalised(w)
        if len(w) < 2 then
            return false
        end if
        c = code(mid(w, 0, 1))
        return c >= 65 and c <= 90
    end function

    function _ends_sentence(tok)
        t = tok
        while len(t) > 0 and contains([chr(34), "'", "”", "’", ")"], mid(t, len(t) - 1, 1))
            t = mid(t, 0, len(t) - 1)
        end while
        return ends_with(t, ".") or ends_with(t, "!") or ends_with(t, "?") or ends_with(t, ":")
    end function

    ' A token without its punctuation or a possessive: `“Ada's,` -> `Ada`.
    function _bare(tok)
        t = tok
        while len(t) > 0 and not _letter(mid(t, 0, 1))
            t = mid(t, 1, len(t))
        end while
        while len(t) > 0 and not _letter(mid(t, len(t) - 1, 1))
            t = mid(t, 0, len(t) - 1)
        end while
        if ends_with(t, "'s") or ends_with(t, "’s") then
            t = mid(t, 0, len(t) - 2)
        end if
        return t
    end function

    ' A-Z, a-z, a digit, or anything past ASCII (which may be a letter; the
    ' language cannot say).
    function _letter(ch)
        c = code(ch)
        return (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c > 127
    end function

    ' ------------------------------------------------------------ the tree

    ' The rows of the window's tree, in the order design §4 shows them:
    '   { label, path, depth, kind, number }
    ' `path` is relative to the folder, and "" for a row with no file: a
    ' heading, or a chapter the plot names that has no file yet (kind
    ' "planned"). Chapters are the plot's and the files' together, by number.
    function parts(s)
        rows = []
        rows = append(rows, _row("Story", "story.md", 0, "story", ""))
        rows = append(rows, _row("Plot", "plot.md", 0, "plot", ""))
        for each name in ["style", "rules", "patterns"]
            if exists(join_path(s.folder, name + ".md")) then
                rows = append(rows, _row(title_from_name(name), name + ".md", 0, name, ""))
            end if
        end for
        rows = append(rows, _row("Characters", "", 0, "heading", ""))
        for each p in s.characters
            rows = append(rows, _row(p.name, p.path, 1, "character", ""))
        end for
        rows = append(rows, _row("Settings", "", 0, "heading", ""))
        for each p in s.settings
            rows = append(rows, _row(p.name, p.path, 1, "setting", ""))
        end for
        rows = append(rows, _row("Chapters", "", 0, "heading", ""))
        for each r in _chapter_rows(s)
            rows = append(rows, r)
        end for
        rows = append(rows, _row("Notes", "", 0, "heading", ""))
        for each path in s.notes
            rows = append(rows, _row(stem(path), path, 1, "note", ""))
        end for
        return rows
    end function

    function _chapter_rows(s)
        rows = []
        placed = []
        for each c in s.plot
            files = []
            for each f in s.chapters
                if f.number = c.number and c.number != "" and not contains(placed, f.path) then
                    files = append(files, f)
                end if
            end for
            if count(files) = 0 then
                rows = append(rows, _row(_named_chapter(c) + " · not written", "", 1, "planned", c.number))
            end if
            for each f in files
                placed = append(placed, f.path)
                rows = append(rows, _row(_chapter_label(f, c.title), f.path, 1, "chapter", f.number))
            end for
        end for
        for each f in s.chapters
            if not contains(placed, f.path) then
                rows = append(rows, _row(_chapter_label(f, stem(f.path)) + " · not in plot", f.path, 1, "chapter", f.number))
            end if
        end for
        return rows
    end function

    ' "3 The Answer", or just "The Answer" when the heading has no number.
    function _named_chapter(c)
        return (c.number + " " if c.number != "" else "") + c.title
    end function

    function _chapter_label(f, fallback)
        label = (f.number + " " if f.number != "" else "") + (f.title if f.title != "" else fallback)
        return label + (" · " + f.status if f.status != "" else "")
    end function

    function _row(label, path, depth, kind, number)
        return { label: label, path: path, depth: depth, kind: kind, number: number }
    end function

    ' ------------------------------------------------------------ files

    ' characters/ or settings/: { items: [ { path, name, fields } ], problems }
    function _named(folder, sub)
        items = []
        problems = []
        for each path in _md_files(folder, sub)
            doc = frontmatter.parse(read(join_path(folder, path)))
            fields = {}
            if doc.ok then
                fields = frontmatter.fields(doc)
            else
                problems = append(problems, _problem(path, doc.line, "front matter: " + doc.error))
            end if
            name = trim(default(fields["name"], ""))
            items = append(items, { path: path, name: (name if name != "" else stem(path)), fields: fields })
        end for
        return { items: items, problems: problems }
    end function

    ' chapters/: { items: [ { path, number, title, status, summary, words,
    ' fields } ], problems }. The number comes from the file name.
    function _chapters(folder)
        items = []
        problems = []
        for each path in _md_files(folder, "chapters")
            text = read(join_path(folder, path))
            doc = frontmatter.parse(text)
            fields = {}
            if doc.ok then
                fields = frontmatter.fields(doc)
            else
                problems = append(problems, _problem(path, doc.line, "front matter: " + doc.error))
            end if
            number = _number(_leading_digits(file_name(path)))
            if number = "" then
                problems = append(problems, _problem(path, 0, "the file name does not start with its chapter number"))
            end if
            items = append(items, { path: path, number: number,
                                    title: trim(default(fields["title"], "")),
                                    status: trim(default(fields["status"], "")),
                                    summary: trim(default(fields["summary"], "")),
                                    words: words(text), fields: fields })
        end for
        return { items: items, problems: problems }
    end function

    ' The .md files in a subfolder, relative, sorted by name.
    function _md_files(folder, sub)
        dir = join_path(folder, sub)
        if not exists(dir) then
            return []
        end if
        names = []
        for each f in files(dir, "*.md")
            names = append(names, f.name)
        end for
        paths = []
        for each name in sort(names)
            paths = append(paths, sub + "/" + name)
        end for
        return paths
    end function

    function _problem(path, line, what)
        return { path: path, line: line, what: what }
    end function

    ' "12. The Answer" -> { number: "12", title: "The Answer" }
    function _heading(text)
        digits = _leading_digits(text)
        rest = trim(mid(text, len(digits), len(text)))
        while len(rest) > 0 and contains([".", ":", ")", "-", "—"], mid(rest, 0, 1))
            rest = trim(mid(rest, 1, len(rest)))
        end while
        return { number: _number(digits), title: rest }
    end function

    function _leading_digits(text)
        n = 0
        while n < len(text) and code(mid(text, n, 1)) >= 48 and code(mid(text, n, 1)) <= 57
            n = n + 1
        end while
        return mid(text, 0, n)
    end function

    ' "007" -> "7"; "" stays "".
    function _number(digits)
        if digits = "" or _leading_digits(digits) != digits then
            return digits
        end if
        return string(number(digits))
    end function

    function _indent(raw)
        n = 0
        while n < len(raw) and (mid(raw, n, 1) = " " or mid(raw, n, 1) = chr(9))
            n = n + 1
        end while
        return n
    end function

    ' ------------------------------------------------------------ writing

    ' Make a new story folder from the templates. The folder must not exist
    ' yet, or be empty. Returns { ok, error }.
    function create(folder, title, templates)
        if exists(folder) then
            if count(list(folder)) > 0 then
                return { ok: false, error: "the folder " + folder + " is not empty" }
            end if
        end if
        made = make_dir(folder, { parents: true })
        for each sub in ["chapters", "characters", "settings", "notes"]
            made = make_dir(join_path(folder, sub), { parents: true })
        end for
        doc = frontmatter.parse(read(join_path(templates, "story.md")))
        doc = frontmatter.set(doc, "title", title)
        if not doc.ok then
            return { ok: false, error: "templates/story.md: " + doc.error }
        end if
        done = write({file}join_path(folder, "story.md"), frontmatter.render(doc))
        for each name in ["plot.md", "rules.md", "patterns.md"]
            done = write({file}join_path(folder, name), read(join_path(templates, name)))
        end for
        return { ok: true, error: "" }
    end function

    ' Start the file for a chapter the plot names, from the template.
    ' Returns { ok, error, path }; refuses a file that is already there.
    function new_chapter(folder, number, title, templates)
        nn = (("0" + number) if len(number) < 2 else number)
        path = "chapters/" + nn + "-" + slug(title) + ".md"
        if exists(join_path(folder, path)) then
            return { ok: false, error: path + " is already there", path: path }
        end if
        doc = frontmatter.parse(read(join_path(templates, "chapter.md")))
        doc = frontmatter.set(doc, "chapter", number)
        doc = frontmatter.set(doc, "title", title)
        if not doc.ok then
            return { ok: false, error: "templates/chapter.md: " + doc.error, path: path }
        end if
        made = make_dir(join_path(folder, "chapters"), { parents: true })
        done = write({file}join_path(folder, path), frontmatter.render(doc))
        return { ok: true, error: "", path: path }
    end function

    ' "Nobody Believes Her!" -> "nobody-believes-her"
    function slug(title)
        out = ""
        for i = 0 to len(title) - 1
            ch = lower(mid(title, i, 1))
            c = code(ch)
            if (c >= 97 and c <= 122) or (c >= 48 and c <= 57) then
                out = out + ch
            else if out != "" and not ends_with(out, "-") then
                out = out + "-"
            end if
        end for
        while ends_with(out, "-")
            out = mid(out, 0, len(out) - 1)
        end while
        return out if out != "" else "chapter"
    end function

    ' A title from a folder name: "the-long-dark" -> "The Long Dark".
    function title_from_name(name)
        parts = []
        for each w in split(replace(replace(name, "_", " "), "-", " "), " ")
            if w != "" then
                parts = append(parts, upper(mid(w, 0, 1)) + mid(w, 1, len(w)))
            end if
        end for
        return join(parts, " ")
    end function

    ' The words of a file's prose: its body, without the front matter.
    function words(text)
        n = 0
        for each w in split(replace(replace(body(text), chr(10), " "), chr(9), " "), " ")
            if _is_word(trim(w)) then
                n = n + 1
            end if
        end for
        return n
    end function

    ' A Markdown mark on its own (`* * *`, `#`, `-`, `>`) is not a word.
    function _is_word(w)
        for i = 0 to len(w) - 1
            if not contains(["*", "-", "#", ">", "_", "=", "|", "`"], mid(w, i, 1)) then
                return true
            end if
        end for
        return false
    end function

    ' Text with its HTML comments (`<!-- ... -->`) taken out: they are the
    ' author's notes to themselves, never a beat and never sent to a model.
    ' Each comment leaves its line ends behind, so line numbers hold.
    function uncomment(text)
        if find(text, "<!--") = nothing then
            return text
        end if
        out = ""
        at = 0
        for each m in match_all(text, "<!--.*?-->", "s")
            out = out + mid(text, at, m.start - at) + repeat(chr(10), count(split(m.text, chr(10))) - 1)
            at = m.start + m.length
        end for
        return out + mid(text, at, len(text) - at)
    end function

    ' The paragraphs of a file's prose: its body split at blank lines, with
    ' scene breaks (`* * *`) left out.
    function paragraphs(text)
        out = []
        for each para in split(replace(body(text), chr(13), ""), chr(10) + chr(10))
            p = trim(para)
            if p != "" and _is_word(replace(p, " ", "")) then
                out = append(out, p)
            end if
        end for
        return out
    end function

    ' The body to preview: the file without its front matter. A file whose
    ' front matter does not parse is previewed whole, so nothing is hidden.
    function body(text)
        doc = frontmatter.parse(text)
        if doc.ok then
            return doc.body
        end if
        return text
    end function

    ' Keep a copy of text that was never saved, under .history/, so that
    ' closing the window loses nothing (design §3). Returns its relative path.
    function stash(folder, path, text)
        stamp = replace(replace(string(now()), ":", ""), " ", "T")
        dir = join_path(join_path(folder, ".history"), path)
        made = make_dir(dir, { parents: true })
        name = stamp + "-unsaved.md"
        done = write({file}join_path(dir, name), text)
        return join_path(join_path(".history", path), name)
    end function

    ' Keep a file's text before the AI replaces it (design §1.4):
    ' .history/<path>/<stamp>-<n>.md, n counting from 1 within one second,
    ' so the names sort in the order they were kept. Returns its relative
    ' path.
    function keep(folder, path, text)
        stamp = replace(replace(string(now()), ":", ""), " ", "T")
        dir = join_path(join_path(folder, ".history"), path)
        made = make_dir(dir, { parents: true })
        n = 1
        name = stamp + "-1.md"
        while exists(join_path(dir, name))
            n = n + 1
            name = stamp + "-" + string(n) + ".md"
        end while
        done = write({file}join_path(dir, name), text)
        return join_path(join_path(".history", path), name)
    end function

    ' The versions kept for a file, newest first, as relative paths: those
    ' kept before an AI change and those stashed unsaved.
    function versions(folder, path)
        dir = join_path(join_path(folder, ".history"), path)
        if not exists(dir) then
            return []
        end if
        names = []
        for each f in files(dir, "*.md")
            names = append(names, f.name)
        end for
        out = []
        for each name in reverse(sort(names))
            out = append(out, join_path(join_path(".history", path), name))
        end for
        return out
    end function

    ' A chapter's text with a new body and front matter fields set (each a
    ' text value). The front matter keeps its order, spacing and comments.
    function with_body(text, body, changes)
        doc = frontmatter.parse(text)
        if not doc.ok then
            doc = frontmatter.parse("")
        end if
        for each k in keys(changes)
            doc = frontmatter.set(doc, k, changes[k])
        end for
        if doc.has_front then
            doc.body = chr(10) + trim(body) + chr(10)
        else
            doc.body = trim(body) + chr(10)
        end if
        return frontmatter.render(doc)
    end function

end library
