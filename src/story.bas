' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' story -- a story folder on disk (design §3): making a new one from the
' templates, and listing its parts for the window's tree.
'
' Paths a caller is given back are RELATIVE to the story folder
' ("chapters/01-the-signal.md"), so they read the same on every machine and
' in every golden.

library story

    load frontmatter from "frontmatter.bas"

    ' Whether a folder holds a story: it has a story.md.
    function is_story(folder)
        return exists(join_path(folder, "story.md"))
    end function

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
        for each name in ["plot.md", "rules.md"]
            done = write({file}join_path(folder, name), read(join_path(templates, name)))
        end for
        return { ok: true, error: "" }
    end function

    ' A title from a folder name: "the-long-dark" -> "The Long Dark".
    function title_from_name(name)
        words = []
        for each w in split(replace(replace(name, "_", " "), "-", " "), " ")
            if w != "" then
                words = append(words, upper(mid(w, 0, 1)) + mid(w, 1, len(w)))
            end if
        end for
        return join(words, " ")
    end function

    ' The story's title, from story.md, or the folder's name when it has none.
    function title(folder)
        doc = frontmatter.parse(read(join_path(folder, "story.md")))
        t = trim(frontmatter.get(doc, "title", ""))
        if t = "" then
            return title_from_name(file_name(folder))
        end if
        return t
    end function

    ' The rows of the window's tree, in the order design §4 shows them:
    '   { label, path, depth, kind }
    ' `path` is relative to the folder, and "" for a heading row with no file
    ' of its own. `kind` is the file's role: story, plot, style, rules,
    ' patterns, character, setting, chapter, note, or heading.
    function parts(folder)
        rows = []
        rows = append(rows, _row("Story", "story.md", 0, "story"))
        rows = append(rows, _row("Plot", "plot.md", 0, "plot"))
        for each name in ["style", "rules", "patterns"]
            if exists(join_path(folder, name + ".md")) then
                rows = append(rows, _row(title_from_name(name), name + ".md", 0, name))
            end if
        end for
        rows = _section(rows, folder, "Characters", "characters", "character")
        rows = _section(rows, folder, "Settings", "settings", "setting")
        rows = _section(rows, folder, "Chapters", "chapters", "chapter")
        rows = _section(rows, folder, "Notes", "notes", "note")
        return rows
    end function

    ' The words of a file's prose: its body, without the front matter.
    function words(text)
        doc = frontmatter.parse(text)
        body = doc.body if doc.ok else text
        n = 0
        for each w in split(replace(replace(body, chr(10), " "), chr(9), " "), " ")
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

    function _row(label, path, depth, kind)
        return { label: label, path: path, depth: depth, kind: kind }
    end function

    ' A heading row, then one row per .md file in the subfolder, sorted by
    ' file name (which is what orders chapters by their number).
    function _section(rows, folder, label, sub, kind)
        rows = append(rows, _row(label, "", 0, "heading"))
        dir = join_path(folder, sub)
        if not exists(dir) then
            return rows
        end if
        names = []
        for each f in files(dir, "*.md")
            names = append(names, f.name)
        end for
        for each name in sort(names)
            path = sub + "/" + name
            rows = append(rows, _row(_label(folder, path, kind), path, 1, kind))
        end for
        return rows
    end function

    ' What a file is called in the tree: a chapter by its number, title and
    ' status; a character or setting by its name; anything else by its stem.
    function _label(folder, path, kind)
        doc = frontmatter.parse(read(join_path(folder, path)))
        if not doc.ok then
            return stem(path) + " (front matter: line " + string(doc.line) + ")"
        end if
        if kind = "chapter" then
            n = trim(frontmatter.get(doc, "chapter", ""))
            t = trim(frontmatter.get(doc, "title", ""))
            s = trim(frontmatter.get(doc, "status", ""))
            label = n + " " + (t if t != "" else stem(path))
            return label + (" · " + s if s != "" else "")
        end if
        name = trim(frontmatter.get(doc, "name", ""))
        return name if name != "" else stem(path)
    end function

end library
