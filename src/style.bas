' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' style -- the style library and a story's style.md (design §5a).
'
' The library is a folder beside the stories, never in this repository:
'
'   <lib>/sources/<author>/<excerpt>.md   passages to study
'   <lib>/traits/<author>.md              what was found in them
'
' A traits file holds the author's measured traits in its front matter and
' the described ones as a list, `- **Name**: what it does and why it works`,
' which the author edits. A story's style.md ticks traits by "Author: Name"
' and sets target ranges for the measured ones; what a draft is sent is the
' traits' descriptions and the targets, never an author's name and never a
' source passage.

library style

    load frontmatter from "frontmatter.bas"
    load story from "story.bas"
    load measure from "measure.bas"

    ' ------------------------------------------------------------ the library

    ' The authors in a library: a folder under sources/, or a traits file
    ' with none. Returns [ { slug, name, excerpts, traits } ], by name:
    ' `excerpts` are paths of the passages, `traits` the traits file's
    ' path, "" when the author has not been studied.
    function authors(lib)
        slugs = []
        src = join_path(lib, "sources")
        if exists(src) then
            for each d in folders(src)
                slugs = append(slugs, d.name)
            end for
        end if
        tr = join_path(lib, "traits")
        if exists(tr) then
            for each f in files(tr, "*.md")
                if not contains(slugs, stem(f.name)) then
                    slugs = append(slugs, stem(f.name))
                end if
            end for
        end if
        out = []
        for each slug in sort(slugs)
            excerpts = []
            dir = join_path(src, slug)
            if exists(dir) then
                names = []
                for each f in files(dir, "*.md")
                    names = append(names, f.name)
                end for
                for each n in sort(names)
                    excerpts = append(excerpts, join_path(dir, n))
                end for
            end if
            tpath = join_path(tr, slug + ".md")
            name = ""
            if exists(tpath) then
                name = trim(string(default(_fields(read(tpath))["author"], "")))
            end if
            if name = "" and count(excerpts) > 0 then
                name = trim(string(default(_fields(read(excerpts[0]))["author"], "")))
            end if
            if name = "" then
                name = story.title_from_name(slug)
            end if
            out = append(out, { slug: slug, name: name, excerpts: excerpts,
                                traits: (tpath if exists(tpath) else "") })
        end for
        return out
    end function

    ' Copy the starter excerpts into a library, leaving any passage already
    ' there alone. Returns how many were copied.
    function install(examples, lib)
        n = 0
        for each f in files(examples, "**/*.md")
            dest = join_path(join_path(lib, "sources"), f.relative)
            if not exists(dest) then
                made = make_dir(directory_name(dest), { parents: true })
                done = copy(f.path, dest)
                n = n + 1
            end if
        end for
        return n
    end function

    ' The measured traits of an author's excerpts, taken together.
    function measured(excerpts)
        bodies = []
        for each p in excerpts
            bodies = append(bodies, trim(story.body(read(p))))
        end for
        return measure.measures(join(bodies, chr(10) + chr(10)), [])
    end function

    ' The traits a model suggested, from its answer: each line of the form
    ' `- **Name**: what it does`. Anything else in the answer is ignored.
    function suggestions(answer)
        out = []
        for each line in split(replace(answer, chr(13), ""), chr(10))
            m = match(trim(line), "^(?:[-*]|[0-9]+[.)])\\s+\\*\\*(.+?)\\*\\*\\s*[:.—–-]?\\s*(.+)$")
            if not is_unknown(m) then
                name = trim(m.groups[0])
                while ends_with(name, ":") or ends_with(name, ".")
                    name = trim(mid(name, 0, len(name) - 1))
                end while
                out = append(out, { name: name, text: trim(m.groups[1]) })
            end if
        end for
        return out
    end function

    ' A traits file: the measures in the front matter, a readable table of
    ' them, and the described traits for the author to edit.
    function traits_file(name, excerpts, m, traits, when)
        nl = chr(10)
        sources = []
        for each p in excerpts
            sources = append(sources, file_name(p))
        end for
        out = "---" + nl + "author: " + _quoted(name) + nl + "studied: " + when + nl
        out = out + "sources: [" + join(sources, ", ") + "]" + nl
        for each k in measured_keys()
            out = out + k + ": " + string(m[k]) + nl
        end for
        out = out + "---" + nl + nl + "# " + name + nl + nl + "## Measured" + nl + nl
        out = out + "Counted by scifi-writer over " + string(count(excerpts)) + " passage" + ("" if count(excerpts) = 1 else "s") + ", " + string(m.words) + " words." + nl + nl
        for each r in measure.rows(m)
            if r.measure != "Words" then
                out = out + "- " + r.measure + ": " + r.value + nl
            end if
        end for
        out = out + nl + "## Traits" + nl + nl
        out = out + "<!-- Described by a model; edit, rename or delete them. A story's style.md picks them by name. -->" + nl + nl
        for each t in traits
            out = out + "- **" + t.name + "**: " + t.text + nl
        end for
        return out
    end function

    ' A traits file read back: { author, measures, traits: [ { name, text } ] }.
    function read_traits(text)
        f = _fields(text)
        ms = {}
        for each k in measured_keys()
            v = default(f[k], "")
            ms[k] = (number(v) if _is_number(v) else unknown)
        end for
        return { author: trim(string(default(f["author"], ""))), measures: ms,
                 traits: suggestions(story.body(text)) }
    end function

    ' The measures a style.md may set targets for, and what they are called.
    function measured_keys()
        return ["sentence_mean", "sentence_spread", "paragraph_mean", "dialogue_share",
                "words_per_line", "subject_first", "adverbs_per_1000"]
    end function

    function measure_name(key)
        names = { sentence_mean: "sentence length, in words",
                  sentence_spread: "spread of sentence lengths",
                  paragraph_mean: "paragraph length, in words",
                  dialogue_share: "share of words in dialogue, %",
                  words_per_line: "words per line of dialogue",
                  subject_first: "sentences that open with their subject, %",
                  adverbs_per_1000: "adverbs per 1,000 words" }
        return names[key]
    end function

    ' ------------------------------------------------------------ style.md

    ' Read a story's style.md. Returns
    '   { pov, tense, picks: [ { on, author, trait, line } ],
    '     targets: [ { key, low, high, text } ], notes, problems }
    ' A pick is a ticked or unticked `- [x] Author: Trait name` under
    ' `## Traits`. A target is a front matter field named for a measure,
    ' holding a range: `12-18`, `8-` (at least) or `-6` (at most).
    ' `notes` is the rest of the body, without HTML comments, sent as written.
    function read_style(text)
        doc = frontmatter.parse(text)
        st = { pov: "", tense: "", picks: [], targets: [], notes: "", problems: [] }
        if not doc.ok then
            st.problems = append(st.problems, { line: doc.line, what: "front matter: " + doc.error })
            return st
        end if
        f = frontmatter.fields(doc)
        st.pov = trim(string(default(f["pov"], ""))) if type(default(f["pov"], "")) = "string" else ""
        st.tense = trim(string(default(f["tense"], ""))) if type(default(f["tense"], "")) = "string" else ""
        for each k in measured_keys()
            v = default(f[k], "")
            if type(v) = "string" and trim(v) != "" then
                r = _range(v)
                if is_unknown(r) then
                    st.problems = append(st.problems, { line: _field_line(text, k), what: k + ": “" + v + "” is not a range (12-18, 8- or -6)" })
                else
                    st.targets = append(st.targets, merge(r, { key: k }))
                end if
            end if
        end for

        lines = split(replace(text, chr(13), ""), chr(10))
        first = count(lines) - count(split(replace(doc.body, chr(13), ""), chr(10)))
        in_traits = false
        notes = []
        for i = first to count(lines) - 1
            raw = lines[i]
            h = match(raw, "^#{1,6}\\s+(.*)$")
            if not is_unknown(h) then
                in_traits = lower(trim(h.groups[0])) = "traits"
                if not in_traits and i > first and not starts_with(raw, "# ") then
                    notes = append(notes, raw)
                end if
            else if in_traits then
                m = match(trim(raw), "^- \\[([ xX])\\]\\s+(.+)$")
                if not is_unknown(m) then
                    item = m.groups[1]
                    colon = find(item, ": ")
                    if colon = nothing then
                        st.problems = append(st.problems, { line: i + 1, what: "a trait is picked as “Author: Trait name”" })
                    else
                        st.picks = append(st.picks, { on: m.groups[0] != " ",
                                                      author: trim(mid(item, 0, colon)),
                                                      trait: trim(mid(item, colon + 2, len(item))),
                                                      line: i + 1 })
                    end if
                end if
            else if not starts_with(raw, "# ") then
                notes = append(notes, raw)
            end if
        end for
        st.notes = trim(replace(join(notes, chr(10)), regex("<!--.*?-->", "s"), ""))
        return st
    end function

    ' Look up the ticked picks in the library. Returns
    '   { traits: [ { name, text } ], problems: [ { line, what } ] }
    function resolve(st, lib)
        found = []
        problems = st.problems
        known = authors(lib)
        for each p in st.picks
            if p.on then
                a = _author(known, p.author)
                if is_unknown(a) then
                    problems = append(problems, { line: p.line, what: "no author “" + p.author + "” in the style library" })
                else if a.traits = "" then
                    problems = append(problems, { line: p.line, what: a.name + " has not been studied yet (Style tab, Study)" })
                else
                    t = _trait(read_traits(read(a.traits)).traits, p.trait)
                    if is_unknown(t) then
                        problems = append(problems, { line: p.line, what: a.name + " has no trait “" + p.trait + "”" })
                    else
                        found = append(found, t)
                    end if
                end if
            end if
        end for
        ordered = []
        for each pr in problems
            at = count(ordered)
            for i = count(ordered) - 1 to 0 step -1
                if ordered[i].line > pr.line then
                    at = i
                end if
            end for
            ordered = insert(ordered, at, pr)
        end for
        return { traits: found, problems: ordered }
    end function

    ' What a draft is sent for style.md: point of view and tense, the traits
    ' by their descriptions, the targets, and the author's own notes. No
    ' author is named.
    function sent(st, traits)
        nl = chr(10)
        out = []
        voice = []
        if st.pov != "" then
            voice = append(voice, "Point of view: " + st.pov + ".")
        end if
        if st.tense != "" then
            voice = append(voice, "Tense: " + st.tense + ".")
        end if
        if count(voice) > 0 then
            out = append(out, join(voice, " "))
        end if
        if count(traits) > 0 then
            lines = ["Follow these traits of style:"]
            for each t in traits
                lines = append(lines, "- " + t.name + ": " + t.text)
            end for
            out = append(out, join(lines, nl))
        end if
        if count(st.targets) > 0 then
            lines = ["Aim for these measures, which are counted on the finished chapter:"]
            for each t in st.targets
                lines = append(lines, "- " + measure_name(t.key) + ": " + t.text)
            end for
            out = append(out, join(lines, nl))
        end if
        if st.notes != "" then
            out = append(out, st.notes)
        end if
        return join(out, nl + nl)
    end function

    ' Add an author's traits to a style.md's text, unticked, under
    ' `## Traits` (made if missing), skipping those already there. Returns
    ' { text, added }.
    function add_author(text, name, traits)
        st = read_style(text)
        have = []
        for each p in st.picks
            have = append(have, lower(p.author + ": " + p.trait))
        end for
        items = []
        for each t in traits
            if not contains(have, lower(name + ": " + t.name)) then
                items = append(items, "- [ ] " + name + ": " + t.name)
            end if
        end for
        if count(items) = 0 then
            return { text: text, added: 0 }
        end if
        lines = split(text, chr(10))
        at = -1
        for i = 0 to count(lines) - 1
            if not is_unknown(match(lines[i], "^#{1,6}\\s+[Tt]raits\\s*$")) then
                at = i
            end if
        end for
        if at < 0 then
            body = trim(text) + chr(10) + chr(10) + "## Traits" + chr(10) + chr(10) + join(items, chr(10)) + chr(10)
            return { text: body, added: count(items) }
        end if
        ' After the section's last line that is not blank.
        last = at
        for i = at + 1 to count(lines) - 1
            if not is_unknown(match(lines[i], "^#{1,6}\\s")) then
                break
            end if
            if trim(lines[i]) != "" then
                last = i
            end if
        end for
        out = []
        for i = 0 to count(lines) - 1
            out = append(out, lines[i])
            if i = last then
                if is_unknown(match(lines[last], "^\\s*- \\[")) then
                    out = append(out, "")
                end if
                for each it in items
                    out = append(out, it)
                end for
            end if
        end for
        return { text: join(out, chr(10)), added: count(items) }
    end function

    ' Target ranges taken from an author's measures: near their averages,
    ' and a sentence spread at least nearly as wide as theirs.
    function targets_from(ms)
        out = {}
        if not is_unknown(ms["sentence_mean"]) then
            out["sentence_mean"] = string(round(ms.sentence_mean * 0.85)) + "-" + string(round(ms.sentence_mean * 1.15))
        end if
        if not is_unknown(ms["sentence_spread"]) then
            out["sentence_spread"] = string(round(ms.sentence_spread * 0.8)) + "-"
        end if
        if not is_unknown(ms["dialogue_share"]) then
            out["dialogue_share"] = string(max([0, round(ms.dialogue_share - 10)])) + "-" + string(min([100, round(ms.dialogue_share + 10)]))
        end if
        if not is_unknown(ms["adverbs_per_1000"]) then
            out["adverbs_per_1000"] = "-" + string(round(max([ms.adverbs_per_1000 * 1.5, ms.adverbs_per_1000 + 2])))
        end if
        return out
    end function

    ' Set target fields in a style.md's text, keeping everything else.
    function set_targets(text, ranges)
        doc = frontmatter.parse(text)
        for each k in keys(ranges)
            doc = frontmatter.set(doc, k, ranges[k])
        end for
        return frontmatter.render(doc)
    end function

    ' A draft's measures against the targets:
    ' [ { key, value, target, verdict } ], verdict "within", "below" or
    ' "above". Shown, never corrected: whether to revise is the author's.
    function against(m, targets)
        out = []
        for each t in targets
            v = m[t.key]
            verdict = "within"
            if not is_unknown(t.low) and v < t.low then
                verdict = "below"
            else if not is_unknown(t.high) and v > t.high then
                verdict = "above"
            end if
            out = append(out, { key: t.key, value: v, target: t.text, verdict: verdict })
        end for
        return out
    end function

    ' ------------------------------------------------------------ internals

    ' "12-18" -> { low: 12, high: 18, text: "12 to 18" }; "8-" at least,
    ' "-6" at most; unknown when it is not a range.
    function _range(v)
        m = match(trim(v), "^([0-9]+(?:\\.[0-9]+)?)?\\s*-\\s*([0-9]+(?:\\.[0-9]+)?)?$")
        if is_unknown(m) or (is_unknown(m.groups[0]) and is_unknown(m.groups[1])) then
            return unknown
        end if
        low = unknown if is_unknown(m.groups[0]) else number(m.groups[0])
        high = unknown if is_unknown(m.groups[1]) else number(m.groups[1])
        text = ""
        if is_unknown(low) then
            text = "at most " + m.groups[1]
        else if is_unknown(high) then
            text = "at least " + m.groups[0]
        else
            text = m.groups[0] + " to " + m.groups[1]
        end if
        return { low: low, high: high, text: text }
    end function

    function _author(known, name)
        for each a in known
            if lower(a.name) = lower(trim(name)) or lower(a.slug) = lower(story.slug(name)) then
                return a
            end if
        end for
        return unknown
    end function

    function _trait(traits, name)
        for each t in traits
            if lower(t.name) = lower(trim(name)) then
                return t
            end if
        end for
        return unknown
    end function

    function _fields(text)
        doc = frontmatter.parse(text)
        if doc.ok then
            return frontmatter.fields(doc)
        end if
        return {}
    end function

    function _field_line(text, key)
        lines = split(text, chr(10))
        for i = 0 to count(lines) - 1
            if starts_with(lines[i], key + ":") then
                return i + 1
            end if
        end for
        return 0
    end function

    function _is_number(v)
        return type(v) = "string" and not is_unknown(match(trim(v), "^-?[0-9]+(\\.[0-9]+)?$"))
    end function

    function _quoted(s)
        if not is_unknown(match(s, "[:#\\[\\]{},\"']")) then
            return chr(34) + replace(s, chr(34), "'") + chr(34)
        end if
        return s
    end function

end library
