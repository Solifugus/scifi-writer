' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' measure -- the measured traits of a piece of prose (design §5a): counts,
' made by gBASIC with no model, so they are tested and they compare across
' authors and drafts.
'
' Several are approximations and say so: there is no part-of-speech tagger
' here, so an adverb is a word ending in -ly that is not on a list of
' -ly words that are not adverbs, and a sentence "opens with its subject"
' when its first word is a pronoun, a determiner or a character's name.

library measure

    load story from "story.bas"

    ' Every measure of `text` (a file's text; its front matter is skipped).
    ' `names` are the story's character names, for subject-first openings.
    ' Returns
    '   { words, sentences, sentence_mean, sentence_spread, paragraphs,
    '     paragraph_mean, dialogue_share, dialogue_lines, words_per_line,
    '     subject_first, adverbs_per_1000, adverbs, tags, repeated }
    ' tags and repeated are [ { word, count } ], most first.
    function measures(text, names)
        paras = story.paragraphs(text)
        lengths = []
        firsts = []
        for each p in paras
            for each sen in sentences(p)
                ws = _words(sen)
                if count(ws) > 0 then
                    lengths = append(lengths, count(ws))
                    firsts = append(firsts, lower(ws[0]))
                end if
            end for
        end for
        prose = join(paras, chr(10) + chr(10))
        all = _words(prose)
        n = count(all)

        quoted = match_all(prose, "“[^”]*”|" + chr(34) + "[^" + chr(34) + "]*" + chr(34))
        spoken = 0
        for each q in quoted
            spoken = spoken + count(_words(q.text))
        end for

        opener_words = ["i", "he", "she", "it", "we", "they", "you", "the", "a", "an",
                        "his", "her", "their", "its", "my", "our", "your", "this",
                        "that", "these", "those", "someone", "nobody", "everyone"]
        for each nm in names
            for each w in split(nm, " ")
                if w != "" then
                    opener_words = append(opener_words, lower(w))
                end if
            end for
        end for
        subject = 0
        for each f in firsts
            if contains(opener_words, f) then
                subject = subject + 1
            end if
        end for

        adverbs = []
        for each w in all
            lw = lower(w)
            if len(lw) > 4 and ends_with(lw, "ly") and not contains(_not_adverbs(), lw) then
                adverbs = append(adverbs, lw)
            end if
        end for

        para_words = []
        for each p in paras
            para_words = append(para_words, count(_words(p)))
        end for

        return { words: n,
                 sentences: count(lengths),
                 sentence_mean: _mean(lengths),
                 sentence_spread: _spread(lengths),
                 paragraphs: count(paras),
                 paragraph_mean: _mean(para_words),
                 dialogue_share: (0 if n = 0 else round(100 * spoken / n, 1)),
                 dialogue_lines: count(quoted),
                 words_per_line: (0 if count(quoted) = 0 else round(spoken / count(quoted), 1)),
                 subject_first: (0 if count(firsts) = 0 else round(100 * subject / count(firsts), 1)),
                 adverbs_per_1000: (0 if n = 0 else round(1000 * count(adverbs) / n, 1)),
                 adverbs: _tally(adverbs, 1),
                 tags: _tags(prose),
                 repeated: _repeated(all, opener_words),
                 phrases: _phrases(paras) }
    end function

    ' The measures as rows for a table: [ { measure, value } ].
    function rows(m)
        out = []
        out = append(out, _r("Words", string(m.words)))
        out = append(out, _r("Sentence length", string(m.sentence_mean) + " words, spread " + string(m.sentence_spread)))
        out = append(out, _r("Paragraph length", string(m.paragraph_mean) + " words, " + string(m.paragraphs) + " paragraphs"))
        out = append(out, _r("Dialogue", string(m.dialogue_share) + "% of words, " + string(m.dialogue_lines) + " lines of " + string(m.words_per_line) + " words"))
        out = append(out, _r("Opens with its subject", string(m.subject_first) + "% of sentences (approx.)"))
        out = append(out, _r("Adverbs", string(m.adverbs_per_1000) + " per 1,000 words" + (": " + _list(m.adverbs) if count(m.adverbs) > 0 else "")))
        out = append(out, _r("Tags other than said", ("none" if count(m.tags) = 0 else _list(m.tags))))
        out = append(out, _r("Repeated words", ("none" if count(m.repeated) = 0 else _list(m.repeated))))
        out = append(out, _r("Repeated phrases", ("none" if count(m.phrases) = 0 else _list(m.phrases))))
        return out
    end function

    ' A paragraph's sentences: each runs to . ! ? (or … ) and any closing
    ' quotes, or to the end of the paragraph. A piece that starts in lower
    ' case continues the one before (“Why?” he asked.).
    function sentences(para)
        flat = trim(replace(para, chr(10), " "))
        out = []
        for each m in match_all(flat, "[^.!?…]+(?:[.!?…]+[”’" + chr(34) + "')]*|$)")
            s = trim(m.text)
            if s != "" then
                if count(out) > 0 and not is_unknown(match(s, "^[a-z]")) then
                    out[count(out) - 1] = out[count(out) - 1] + " " + s
                else
                    out = append(out, s)
                end if
            end if
        end for
        return out
    end function

    ' ------------------------------------------------------------ internals

    ' Words: runs of letters, digits and apostrophes, with Markdown marks
    ' and punctuation left out.
    function _words(text)
        out = []
        for each m in match_all(text, "[A-Za-z0-9\\x{80}-\\x{10FFFF}][A-Za-z0-9'’\\x{80}-\\x{10FFFF}]*")
            w = m.text
            while ends_with(w, "'") or ends_with(w, "’")
                w = mid(w, 0, len(w) - 1)
            end while
            out = append(out, w)
        end for
        return out
    end function

    ' Dialogue tags other than "said": a tag verb within a few words after
    ' a closing quote.
    function _tags(prose)
        verbs = ["asked", "replied", "answered", "whispered", "shouted", "muttered",
                 "murmured", "snapped", "called", "cried", "added", "exclaimed",
                 "hissed", "growled", "laughed", "sighed", "breathed", "demanded",
                 "insisted", "admitted", "began", "continued", "yelled", "screamed",
                 "barked", "retorted", "grunted", "chuckled", "gasped", "stammered",
                 "pleaded", "warned", "agreed", "offered", "suggested", "mused"]
        found = []
        for each m in match_all(prose, "[”" + chr(34) + "][,.]?\\s+(\\S+(?:\\s+\\S+){0,2})")
            for each w in _words(m.groups[0])
                lw = lower(w)
                if contains(verbs, lw) then
                    found = append(found, lw)
                    break
                end if
            end for
        end for
        return _tally(found, 1)
    end function

    ' Content words used at least four times, and at least three times per
    ' thousand words: the ones a reader notices. Names, contractions and
    ' the small words in `skip` are left out.
    function _repeated(all, skip)
        stop_words = ["about", "after", "again", "against", "being", "before", "could",
                      "every", "first", "from", "have", "into", "just", "more", "never",
                      "other", "over", "should", "something", "still", "that", "their",
                      "there", "these", "they", "thing", "things", "this", "those",
                      "through", "under", "until", "were", "what", "when", "where",
                      "which", "while", "with", "would", "your", "back", "down", "only",
                      "then", "than", "them", "said", "like", "been", "some", "even"]
        ws = []
        for each w in all
            lw = lower(w)
            if len(lw) >= 5 and not contains(stop_words, lw) and not contains(skip, lw) and find(lw, "'") = nothing and find(lw, "’") = nothing then
                ws = append(ws, lw)
            end if
        end for
        floor_count = max([4, round(3 * count(all) / 1000)])
        return _tally(ws, floor_count)
    end function

    ' Three-word phrases used three times or more ("her heart pounding"),
    ' within sentences, leaving out those made only of small words ("she
    ' did not"): a model's tics show here before they show as words.
    function _phrases(paras)
        small = ["a", "an", "the", "and", "or", "but", "of", "to", "in", "on", "at",
                 "for", "with", "as", "by", "it", "is", "was", "be", "he", "she",
                 "they", "i", "we", "you", "her", "his", "him", "them", "their",
                 "had", "have", "did", "do", "not", "that", "this", "there",
                 "from", "if", "so", "then", "no", "up", "out", "what", "would",
                 "could", "were", "are", "me", "my", "its", "one", "all", "into"]
        grams = []
        for each p in paras
            for each sen in sentences(p)
                ws = _words(lower(sen))
                for i = 0 to count(ws) - 3
                    if not (contains(small, ws[i]) and contains(small, ws[i + 1]) and contains(small, ws[i + 2])) then
                        grams = append(grams, ws[i] + " " + ws[i + 1] + " " + ws[i + 2])
                    end if
                end for
            end for
        end for
        return _tally(grams, 3)
    end function

    ' [ { word, count } ] for each word seen at least `least` times, most
    ' first, then alphabetically; at most eight.
    function _tally(words, least)
        uniq = unique(sort(words))   ' sort first: unique changes the array it is given
        out = []
        for each w in uniq
            c = 0
            for each x in words
                if x = w then
                    c = c + 1
                end if
            end for
            if c >= least then
                at = count(out)
                for i = count(out) - 1 to 0 step -1
                    if out[i].count < c then
                        at = i
                    end if
                end for
                out = insert(out, at, { word: w, count: c })
            end if
        end for
        kept = []
        for i = 0 to min([count(out), 8]) - 1
            kept = append(kept, out[i])
        end for
        return kept
    end function

    function _list(tally)
        if count(tally) = 0 then
            return ""
        end if
        parts = []
        for each t in tally
            parts = append(parts, t.word + (" ×" + string(t.count) if t.count > 1 else ""))
        end for
        return join(parts, ", ")
    end function

    function _not_adverbs()
        return ["only", "early", "family", "reply", "lonely", "friendly", "belly",
                "holy", "ugly", "likely", "july", "italy", "supply", "apply", "rely",
                "ally", "lovely", "silly", "emily", "sally", "molly", "kelly",
                "jelly", "bully", "costly", "deadly", "elderly", "hilly", "homely",
                "lively", "orderly", "unlikely", "curly", "chilly", "smelly",
                "wobbly", "assembly", "anomaly", "monopoly", "rally", "folly",
                "lily", "holly", "fly", "sly", "dolly", "gully", "comply",
                "multiply", "imply", "butterfly", "daily", "weekly", "monthly",
                "nightly", "yearly", "hourly", "earthly", "worldly", "ghostly",
                "kindly", "manly", "womanly", "beastly", "cowardly", "stately",
                "scholarly", "heavenly", "leisurely", "sickly", "surly", "burly",
                "grisly", "measly", "prickly", "steely", "woolly"]
    end function

    function _mean(xs)
        if count(xs) = 0 then
            return 0
        end if
        t = 0
        for each x in xs
            t = t + x
        end for
        return round(t / count(xs), 1)
    end function

    ' The standard deviation: how much sentence lengths vary.
    function _spread(xs)
        if count(xs) < 2 then
            return 0
        end if
        t = 0
        for each x in xs
            t = t + x
        end for
        m = t / count(xs)
        v = 0
        for each x in xs
            v = v + (x - m) * (x - m)
        end for
        return round(sqrt(v / count(xs)), 1)
    end function

    function _r(measure, value)
        return { measure: measure, value: value }
    end function

end library
