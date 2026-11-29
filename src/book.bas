' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' book -- a story compiled (design §7): the manuscript, a PDF and an EPUB,
' all from the chapters in plot order. Compiling never edits prose.
'
' The PDF is laid out here on top of gpdf: a 6 x 9 inch page, a serif font
' embedded when one is installed (else the core Times faces), chapter
' openings, first-line indents, italics and bold within a line, justified
' lines, mirrored margins, running heads, scene breaks and page numbers.
' gpdf draws a paragraph in one font, ragged right, and numbers every page,
' so lines are measured and set here, word by word. Hyphenation is not
' done (docs/findings.md), so a justified line can be loose.

library book

    load gpdf
    load frontmatter from "frontmatter.bas"
    load story from "story.bas"

    ' ------------------------------------------------------------ the book

    ' The book as records: { title, author, language, chapters, missing,
    ' left_out, words }. chapters are [ { number, title, body, path } ] in
    ' plot order; `missing` names the plot's chapters with no file, and
    ' `left_out` the files no plot heading names, neither of which is in it.
    function gather(s)
        chapters = []
        missing = []
        placed = []
        words = 0
        for each c in s.plot
            found = false
            for each f in s.chapters
                if f.number = c.number and c.number != "" and not contains(placed, f.path) and not found then
                    text = read(join_path(s.folder, f.path))
                    chapters = append(chapters, { number: c.number,
                                                  title: (f.title if f.title != "" else c.title),
                                                  body: trim(story.body(text)), path: f.path })
                    placed = append(placed, f.path)
                    words = words + story.words(text)
                    found = true
                end if
            end for
            if not found then
                missing = append(missing, ("chapter " + c.number if c.number != "" else "an unnumbered chapter") + ", " + c.title)
            end if
        end for
        left_out = []
        for each f in s.chapters
            if not contains(placed, f.path) then
                left_out = append(left_out, f.path)
            end if
        end for
        return { title: s.title,
                 author: trim(string(default(s.fields["author"], ""))),
                 language: trim(string(default(s.fields["language"], "en"))),
                 chapters: chapters, missing: missing, left_out: left_out, words: words }
    end function

    ' The manuscript: the title, the author, then each chapter under its
    ' heading, its prose exactly as written.
    function manuscript(b)
        nl = chr(10)
        out = "# " + b.title + nl + nl
        if b.author != "" then
            out = out + "by " + b.author + nl + nl
        end if
        for each c in b.chapters
            out = out + "## Chapter " + c.number + (": " + c.title if c.title != "" else "") + nl + nl
            out = out + c.body + nl + nl
        end for
        return trim(out) + nl
    end function

    ' A chapter's prose as blocks: { kind: "para" | "break" | "heading",
    ' runs: [ { text, italic, bold } ] }.
    function blocks(body)
        out = []
        for each raw in split(replace(body, chr(13), ""), chr(10) + chr(10))
            p = trim(replace(raw, chr(10), " "))
            if p = "" then
                ' a run of blank lines
            else if not is_unknown(match(p, "^(\\*\\s*){3,}$|^(-\\s*){3,}$")) then
                out = append(out, { kind: "break", runs: [] })
            else if starts_with(p, "#") then
                out = append(out, { kind: "heading", runs: runs(trim(replace(p, regex("^#+"), ""))) })
            else
                out = append(out, { kind: "para", runs: runs(p) })
            end if
        end for
        return out
    end function

    ' The styled runs of one paragraph: `*italic*`, `_italic_`, `**bold**`.
    ' A mark with no partner is kept as text.
    function runs(p)
        out = []
        for each m in match_all(p, "\\*\\*(.+?)\\*\\*|\\*(.+?)\\*|(?<![A-Za-z0-9])_(.+?)_(?![A-Za-z0-9])|[^*_]+|[*_]")
            if not is_unknown(m.groups[0]) then
                out = append(out, { text: m.groups[0], italic: false, bold: true })
            else if not is_unknown(m.groups[1]) then
                out = append(out, { text: m.groups[1], italic: true, bold: false })
            else if not is_unknown(m.groups[2]) then
                out = append(out, { text: m.groups[2], italic: true, bold: false })
            else
                out = append(out, { text: m.text, italic: false, bold: false })
            end if
        end for
        ' A mark with no partner leaves plain text in pieces: join them.
        merged = []
        for each r in out
            if count(merged) > 0 and merged[count(merged) - 1].italic = r.italic and merged[count(merged) - 1].bold = r.bold then
                merged[count(merged) - 1].text = merged[count(merged) - 1].text + r.text
            else
                merged = append(merged, r)
            end if
        end for
        return merged
    end function

    ' ------------------------------------------------------------ the PDF

    ' The faces to set the book in: the first serif family installed of
    ' those listed, with its italic and bold, or the core Times faces.
    ' Returns { regular, italic, bold, name, embedded }.
    function faces(dirs)
        families = [["NotoSerif-Regular.ttf", "NotoSerif-Italic.ttf", "NotoSerif-Bold.ttf", "Noto Serif"],
                    ["LiberationSerif-Regular.ttf", "LiberationSerif-Italic.ttf", "LiberationSerif-Bold.ttf", "Liberation Serif"],
                    ["DejaVuSerif.ttf", "DejaVuSerif-Italic.ttf", "DejaVuSerif-Bold.ttf", "DejaVu Serif"]]
        for each fam in families
            for each d in dirs
                if exists(join_path(d, fam[0])) and exists(join_path(d, fam[1])) and exists(join_path(d, fam[2])) then
                    return { regular: gpdf.font_file(join_path(d, fam[0])),
                             italic: gpdf.font_file(join_path(d, fam[1])),
                             bold: gpdf.font_file(join_path(d, fam[2])),
                             name: fam[3], embedded: true }
                end if
            end for
        end for
        return core_faces()
    end function

    function core_faces()
        return { regular: "Times-Roman", italic: "Times-Italic", bold: "Times-Bold",
                 name: "Times (a core PDF font, not embedded)", embedded: false }
    end function

    ' Where fonts are usually installed.
    function font_dirs()
        return ["/usr/share/fonts/truetype/noto", "/usr/share/fonts/truetype/liberation",
                "/usr/share/fonts/truetype/liberation2", "/usr/share/fonts/truetype/dejavu",
                "/usr/share/fonts/noto", "/usr/share/fonts/liberation", "/usr/share/fonts/dejavu",
                "/Library/Fonts", "C:/Windows/Fonts"]
    end function

    ' The first character the faces cannot write, as a sentence, or "".
    ' gpdf refuses such a character rather than substituting one, so the
    ' whole book is asked before a page is set.
    function unwritable(b, f)
        for each c in b.chapters
            for each bl in blocks(c.body)
                for each r in bl.runs
                    face = _face(f, r)
                    if not gpdf.representable(r.text, face) then
                        for i = 0 to len(r.text) - 1
                            ch = mid(r.text, i, 1)
                            if not gpdf.representable(ch, face) then
                                return "chapter " + c.number + " has “" + ch + "” (U+" + _hex(code(ch)) + "), which " + f.name + " cannot write"
                            end if
                        end for
                    end if
                end for
            end for
        end for
        return ""
    end function

    ' The book as a PDF document (a gpdf value: save it with gpdf.save).
    ' `created` is a datetime or unknown (a document given none carries no
    ' creation date, which keeps a test's bytes the same).
    '
    ' A book's conventions, which gpdf leaves to its caller: no number on the
    ' title page or a chapter's first page; a running head on the others
    ' (the book's title on a left-hand page, the chapter's on a right-hand
    ' one); margins mirrored, wider on the spine's side; and every line of
    ' a paragraph but its last set justified.
    function pdf(b, f, created)
        L = _layout()
        d = gpdf.document({ size: { width: L.width, height: L.height }, margin: L.bottom,
                            title: b.title, author: b.author, creator: "scifi-writer",
                            created: created })
        st = { numbered: false, book: b.title, chapter: "" }
        ' The title page.
        d = gpdf.add_page(d)
        d = _centred(d, f.bold, 22, L.height * 0.62, b.title, L)
        if b.author != "" then
            d = _centred(d, f.regular, 13, L.height * 0.62 - 34, b.author, L)
        end if
        for each c in b.chapters
            ' A chapter opens on a fresh page, unnumbered and without a head.
            d = _turn(d, f, L, st)
            st.numbered = false
            st.chapter = (c.title if c.title != "" else "Chapter " + c.number)
            d = _centred(d, f.regular, 11, L.height - 150, "Chapter " + c.number, L)
            if c.title != "" then
                d = _centred(d, f.bold, 17, L.height - 176, c.title, L)
            end if
            y = L.height - 236
            first = true
            for each bl in blocks(c.body)
                if bl.kind = "break" then
                    if y - L.leading * 2.5 < L.bottom then
                        got = _next_page(d, f, L, st)
                        d = got.doc
                        st = got.st
                        y = L.height - L.top
                    end if
                    d = _centred(d, f.regular, L.size, y - L.leading * 1.4, "*   *   *", L)
                    y = y - L.leading * 2.3
                    first = true
                else
                    style = { size: L.size, indent: (0 if first else L.indent), bold: bl.kind = "heading" }
                    got = _set(d, f, bl.runs, y, style, L, st)
                    d = got.doc
                    y = got.y
                    st = got.st
                    first = bl.kind = "heading"
                end if
            end for
        end for
        return _finish(d, f, L, st)
    end function

    ' The page: 6 x 9 inches in points, its margins (inner on the spine's
    ' side), the body type.
    function _layout()
        return { width: 432, height: 648, top: 60, bottom: 60, inner: 60, outer: 48,
                 size: 11, leading: 15, indent: 16 }
    end function

    ' Where text starts on the current page: a right-hand (odd) page has the
    ' spine on its left.
    function _left(d, L)
        return L.inner if mod(gpdf.page_count(d), 2) = 1 else L.outer
    end function

    ' Number the current page if it is to be numbered.
    function _finish(d, f, L, st)
        if st.numbered then
            label = string(gpdf.page_count(d))
            d = _centred(d, f.regular, 9, L.bottom / 2, label, L)
        end if
        return d
    end function

    ' Close the current page and open another.
    function _turn(d, f, L, st)
        d = _finish(d, f, L, st)
        return gpdf.add_page(d)
    end function

    ' A continuing page: numbered, with its running head. Returns { doc, st }.
    function _next_page(d, f, L, st)
        d = _turn(d, f, L, st)
        st.numbered = true
        head = st.book if mod(gpdf.page_count(d), 2) = 0 else st.chapter
        d = _centred(d, f.italic, 9, L.height - 34, head, L)
        return { doc: d, st: st }
    end function

    ' Set one paragraph's runs from `y` down, wrapping by measurement and
    ' adding pages as it runs out of room. Returns { doc, y, st }.
    function _set(d, f, rs, y, style, L, st)
        measure_w = L.width - L.inner - L.outer
        ' Words, each made of pieces of one face: "*inter*ference" is one
        ' word in two faces, drawn with no space between them.
        words = []
        joined = false
        for each r in rs
            face = _face(f, r) if not style.bold else f.bold
            pieces = split(r.text, " ")
            for k = 0 to count(pieces) - 1
                t = pieces[k]
                if t != "" then
                    piece = { text: t, face: face, width: gpdf.text_width(face, style.size, t) }
                    if k = 0 and joined and count(words) > 0 then
                        last = words[count(words) - 1]
                        last.pieces = append(last.pieces, piece)
                        last.width = last.width + piece.width
                        words[count(words) - 1] = last
                    else
                        words = append(words, { pieces: [piece], width: piece.width,
                                                space: gpdf.text_width(face, style.size, " ") })
                    end if
                end if
            end for
            joined = not ends_with(r.text, " ")
        end for
        ' Greedy lines.
        lines = []
        line = []
        used = 0
        room = measure_w - style.indent
        for each w in words
            add = w.width + (w.space if count(line) > 0 else 0)
            if count(line) > 0 and used + add > room then
                lines = append(lines, line)
                line = []
                used = 0
                room = measure_w
                add = w.width
            end if
            line = append(line, w)
            used = used + add
        end for
        if count(line) > 0 then
            lines = append(lines, line)
        end if
        ' Draw each line: the last of the paragraph as runs of one face,
        ' the others justified, each word placed where the spare room puts it.
        for i = 0 to count(lines) - 1
            if y - L.leading < L.bottom then
                got = _next_page(d, f, L, st)
                d = got.doc
                st = got.st
                y = L.height - L.top
            end if
            y = y - L.leading
            indent = (style.indent if i = 0 else 0)
            x = _left(d, L) + indent
            gap = 0
            if i < count(lines) - 1 and count(lines[i]) > 1 then
                natural = 0
                for wi = 0 to count(lines[i]) - 1
                    natural = natural + lines[i][wi].width + (lines[i][wi].space if wi < count(lines[i]) - 1 else 0)
                end for
                gap = (measure_w - indent - natural) / (count(lines[i]) - 1)
            end if
            run_face = unknown
            run_text = ""
            run_x = x
            for wi = 0 to count(lines[i]) - 1
                w = lines[i][wi]
                if gap != 0 and wi > 0 then
                    ' A justified line: every word starts a run of its own.
                    if trim(run_text) != "" then
                        d = gpdf.set_font(d, run_face, style.size)
                        d = gpdf.text_at(d, run_x, y, run_text)
                    end if
                    run_face = unknown
                    run_text = ""
                end if
                for pi = 0 to count(w.pieces) - 1
                    pc = w.pieces[pi]
                    if is_unknown(run_face) or not _same(run_face, pc.face) then
                        if trim(run_text) != "" then
                            d = gpdf.set_font(d, run_face, style.size)
                            d = gpdf.text_at(d, run_x, y, run_text)
                        end if
                        run_face = pc.face
                        run_text = ""
                        run_x = x
                    end if
                    run_text = run_text + pc.text
                    x = x + pc.width
                end for
                if wi < count(lines[i]) - 1 then
                    if gap = 0 then
                        run_text = run_text + " "
                    end if
                    x = x + w.space + gap
                end if
            end for
            if trim(run_text) != "" then
                d = gpdf.set_font(d, run_face, style.size)
                d = gpdf.text_at(d, run_x, y, run_text)
            end if
        end for
        return { doc: d, y: y, st: st }
    end function

    function _centred(d, face, size, y, text, L)
        w = gpdf.text_width(face, size, text)
        d = gpdf.set_font(d, face, size)
        return gpdf.text_at(d, (L.width - w) / 2, y, text)
    end function

    function _face(f, r)
        if r.bold then
            return f.bold
        else if r.italic then
            return f.italic
        end if
        return f.regular
    end function

    function _same(a, b)
        return string(a) = string(b) if type(a) = "string" or type(b) = "string" else a.name = b.name
    end function

    ' ------------------------------------------------------------ the EPUB

    ' The book as EPUB 3 members, for zip.write: `mimetype` first (stored,
    ' since it does not shrink), the container, the package, the navigation,
    ' a title page and a page per chapter. `modified` is the
    ' "YYYY-MM-DDThh:mm:ssZ" the package records.
    function epub(b, modified)
        nl = chr(10)
        members = [{ name: "mimetype", data: "application/epub+zip" },
                   { name: "META-INF/container.xml",
                     data: "<?xml version=" + chr(34) + "1.0" + chr(34) + " encoding=" + chr(34) + "UTF-8" + chr(34) + "?>" + nl +
                           "<container version=" + _q("1.0") + " xmlns=" + _q("urn:oasis:names:tc:opendocument:xmlns:container") + ">" + nl +
                           "  <rootfiles>" + nl +
                           "    <rootfile full-path=" + _q("OEBPS/content.opf") + " media-type=" + _q("application/oebps-package+xml") + "/>" + nl +
                           "  </rootfiles>" + nl + "</container>" + nl }]
        manifest = "    <item id=" + _q("nav") + " href=" + _q("nav.xhtml") + " media-type=" + _q("application/xhtml+xml") + " properties=" + _q("nav") + "/>" + nl
        manifest = manifest + "    <item id=" + _q("css") + " href=" + _q("style.css") + " media-type=" + _q("text/css") + "/>" + nl
        manifest = manifest + "    <item id=" + _q("title") + " href=" + _q("title.xhtml") + " media-type=" + _q("application/xhtml+xml") + "/>" + nl
        spine = "    <itemref idref=" + _q("title") + "/>" + nl
        toc = ""
        pages = []
        for i = 0 to count(b.chapters) - 1
            c = b.chapters[i]
            id = "chapter-" + _two(i + 1)
            manifest = manifest + "    <item id=" + _q(id) + " href=" + _q(id + ".xhtml") + " media-type=" + _q("application/xhtml+xml") + "/>" + nl
            spine = spine + "    <itemref idref=" + _q(id) + "/>" + nl
            heading = "Chapter " + c.number + (": " + c.title if c.title != "" else "")
            toc = toc + "      <li><a href=" + _q(id + ".xhtml") + ">" + _x(heading) + "</a></li>" + nl
            pages = append(pages, { name: "OEBPS/" + id + ".xhtml", data: _chapter_page(b, c, id) })
        end for
        opf = "<?xml version=" + _q("1.0") + " encoding=" + _q("UTF-8") + "?>" + nl
        opf = opf + "<package xmlns=" + _q("http://www.idpf.org/2007/opf") + " version=" + _q("3.0") + " unique-identifier=" + _q("bookid") + " xml:lang=" + _q(b.language) + ">" + nl
        opf = opf + "  <metadata xmlns:dc=" + _q("http://purl.org/dc/elements/1.1/") + ">" + nl
        opf = opf + "    <dc:identifier id=" + _q("bookid") + ">" + identifier(b) + "</dc:identifier>" + nl
        opf = opf + "    <dc:title>" + _x(b.title) + "</dc:title>" + nl
        if b.author != "" then
            opf = opf + "    <dc:creator>" + _x(b.author) + "</dc:creator>" + nl
        end if
        opf = opf + "    <dc:language>" + _x(b.language) + "</dc:language>" + nl
        opf = opf + "    <meta property=" + _q("dcterms:modified") + ">" + modified + "</meta>" + nl
        opf = opf + "  </metadata>" + nl + "  <manifest>" + nl + manifest + "  </manifest>" + nl
        opf = opf + "  <spine>" + nl + spine + "  </spine>" + nl + "</package>" + nl
        members = append(members, { name: "OEBPS/content.opf", data: opf })
        members = append(members, { name: "OEBPS/nav.xhtml",
                                    data: _page(b, "Contents", "    <nav epub:type=" + _q("toc") + " id=" + _q("toc") + ">" + nl + "      <h1>Contents</h1>" + nl + "      <ol>" + nl + toc + "      </ol>" + nl + "    </nav>" + nl) })
        members = append(members, { name: "OEBPS/style.css", data: _css() })
        title_body = "    <section epub:type=" + _q("titlepage") + " class=" + _q("title") + ">" + nl + "      <h1>" + _x(b.title) + "</h1>" + nl
        if b.author != "" then
            title_body = title_body + "      <p class=" + _q("author") + ">" + _x(b.author) + "</p>" + nl
        end if
        members = append(members, { name: "OEBPS/title.xhtml", data: _page(b, b.title, title_body + "    </section>" + nl) })
        return concat(members, pages)
    end function

    ' A stable identifier for the book, from its title and author, so that
    ' every compile of the same book names it the same way.
    function identifier(b)
        h = lower(hex_encode(sha256(b.title + chr(10) + b.author)))
        return "urn:uuid:" + mid(h, 0, 8) + "-" + mid(h, 8, 4) + "-5" + mid(h, 13, 3) + "-a" + mid(h, 17, 3) + "-" + mid(h, 20, 12)
    end function

    function _chapter_page(b, c, id)
        nl = chr(10)
        heading = "Chapter " + c.number + (": " + c.title if c.title != "" else "")
        body = "    <section epub:type=" + _q("chapter") + " id=" + _q(id) + ">" + nl
        body = body + "      <h1><span class=" + _q("number") + ">Chapter " + _x(c.number) + "</span>" + ("<br/>" + _x(c.title) if c.title != "" else "") + "</h1>" + nl
        first = true
        for each bl in blocks(c.body)
            if bl.kind = "break" then
                body = body + "      <p class=" + _q("break") + ">* * *</p>" + nl
                first = true
            else if bl.kind = "heading" then
                body = body + "      <h2>" + _html_runs(bl.runs) + "</h2>" + nl
                first = true
            else
                body = body + "      <p" + (" class=" + _q("first") if first else "") + ">" + _html_runs(bl.runs) + "</p>" + nl
                first = false
            end if
        end for
        return _page(b, heading, body + "    </section>" + nl)
    end function

    function _page(b, title, body)
        nl = chr(10)
        return ("<?xml version=" + _q("1.0") + " encoding=" + _q("UTF-8") + "?>" + nl +
               "<!DOCTYPE html>" + nl +
               "<html xmlns=" + _q("http://www.w3.org/1999/xhtml") + " xmlns:epub=" + _q("http://www.idpf.org/2007/ops") + " xml:lang=" + _q(b.language) + " lang=" + _q(b.language) + ">" + nl +
               "  <head>" + nl + "    <title>" + _x(title) + "</title>" + nl +
               "    <link rel=" + _q("stylesheet") + " type=" + _q("text/css") + " href=" + _q("style.css") + "/>" + nl +
               "  </head>" + nl + "  <body>" + nl + body + "  </body>" + nl + "</html>" + nl)
    end function

    function _html_runs(rs)
        out = ""
        for each r in rs
            if r.bold then
                out = out + "<strong>" + _x(r.text) + "</strong>"
            else if r.italic then
                out = out + "<em>" + _x(r.text) + "</em>"
            else
                out = out + _x(r.text)
            end if
        end for
        return out
    end function

    function _css()
        nl = chr(10)
        return ("body { font-family: serif; line-height: 1.4; margin: 0 5%; }" + nl +
               "h1 { text-align: center; font-weight: normal; margin: 3em 0 2em; }" + nl +
               "h1 .number { font-size: 0.7em; letter-spacing: 0.1em; }" + nl +
               "p { margin: 0; text-indent: 1.2em; text-align: justify; }" + nl +
               "p.first { text-indent: 0; }" + nl +
               "p.break { text-align: center; text-indent: 0; margin: 1em 0; }" + nl +
               "section.title { text-align: center; margin-top: 30%; }" + nl +
               "section.title p.author { text-indent: 0; text-align: center; margin-top: 1em; }" + nl)
    end function

    ' Text for XML: & < > and quotes escaped.
    function _x(s)
        return replace(replace(replace(replace(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"), chr(34), "&quot;")
    end function

    function _q(s)
        return chr(34) + _x(s) + chr(34)
    end function

    ' A codepoint in hexadecimal, four digits at least: 322 -> "0142".
    function _hex(n)
        digits = "0123456789ABCDEF"
        out = ""
        while n > 0
            out = mid(digits, mod(n, 16), 1) + out
            n = floor(n / 16)
        end while
        while len(out) < 4
            out = "0" + out
        end while
        return out
    end function

    function _two(n)
        return ("0" if n < 10 else "") + string(n)
    end function

end library
