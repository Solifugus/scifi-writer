' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Spike B: can a model's answer stream into the window over the asynchronous
' `http` module while `ui.run()` holds the thread, with the window still
' serviced the whole time?
'
' Measures: timer ticks during the request (the loop stayed alive), the
' longest gap between ticks (how responsive it stayed), chunks received, time
' to the first chunk and in total.
'
' Run:  QT_QPA_PLATFORM=offscreen gbasic spikes/ollama_stream.bas
' Env:  SCIFI_OLLAMA_URL (default http://192.168.1.161:11434)
'       SCIFI_OLLAMA_MODEL (default mistral-nemo)

load http

window stream_view( title: "Ollama stream spike", width: 700, height: 500 )
    column( margin: 8, spacing: 6 )
        text status( label: "starting" )
        memo prose( label: "" )
    end column
end window

' Split complete lines off a buffer of newline-delimited JSON. Returns
' { rest, pieces, done }: the unfinished tail, the text each complete line
' carried, and whether a line said the answer is finished. A function cannot
' change its caller's record, so the caller assigns what this returns.
function take_lines(buf)
    pieces = []
    done = false
    nl = find(buf, chr(10))
    while nl != nothing
        line = trim(mid(buf, 0, nl))
        buf = mid(buf, nl + 1, len(buf) - nl - 1)
        if line != "" then
            msg = json_decode(line)
            content = msg["message"]
            if not is_unknown(content) then
                pieces = append(pieces, content.content)
            end if
            if msg["done"] = true then
                done = true
            end if
        end if
        nl = find(buf, chr(10))
    end while
    return { rest: buf, pieces: pieces, done: done }
end function

program main(args)
    base = default(env("SCIFI_OLLAMA_URL"), "http://192.168.1.161:11434")
    model = default(env("SCIFI_OLLAMA_MODEL"), "mistral-nemo")

    g = { buf: "", text: "", chunks: 0, ticks: 0, max_gap: 0, last_tick: 0,
          started: 0, first_chunk: 0, finished: 0, status: 0, ok: false,
          error: "" }

    if not ui.can_display() then
        print "no display"
        return
    end if
    ui.open(stream_view)

    ' Declared before anything starts: the loop holds a handle's reference
    ' only if a watcher is already live.
    watch(http.events)
        while count(http.events) > 0
            e = take_first(http.events)
            if e.kind = "data" then
                got = take_lines(g.buf + http.read(e.handle).body)
                g.buf = got.rest
                for each piece in got.pieces
                    if g.chunks = 0 then
                        g.first_chunk = monotonic() - g.started
                    end if
                    g.chunks = g.chunks + 1
                    g.text = g.text + piece
                end for
                stream_view.write("prose", g.text)
                stream_view.write("status", string(g.chunks) + " chunks")
            end if
            if e.kind = "done" then
                ' The last bytes can arrive with the completion.
                got = take_lines(g.buf + http.read(e.handle).body + chr(10))
                for each piece in got.pieces
                    g.chunks = g.chunks + 1
                    g.text = g.text + piece
                end for
                g.status = e.status
                g.ok = e.status = 200
                g.finished = monotonic() - g.started
                st = e.handle.poll()
                g.error = default(st["error"], "")
                stream_view.write("prose", g.text)
                stream_view.write("status", "done")
                ui.stop()
            end if
        end while
    end watch

    beat = timer.every(0.05)
    watch(timer.ticks)
        while count(timer.ticks) > 0
            ev = take_first(timer.ticks)
            t = monotonic()
            if g.ticks > 0 and t - g.last_tick > g.max_gap then
                g.max_gap = t - g.last_tick
            end if
            g.last_tick = t
            g.ticks = g.ticks + 1
        end while
    end watch

    body = json_encode({
        model: model,
        stream: true,
        messages: [
            { role: "system", content: "You are drafting prose for a novelist. Write only the scene. Close third person, past tense." },
            { role: "user", content: "In about 120 words: late at night, a young research assistant notices that a glassy droplet she brought in from an alien forest has crept toward her across the lab bench." }
        ],
        options: { num_predict: 220, temperature: 0.8 }
    })
    g.started = monotonic()
    h = http.start({ url: base + "/api/chat", method: "POST",
                     headers: { "Content-Type": "application/json" },
                     body: body, timeout: 300 })

    rc = ui.run()
    cancelled = timer.cancel(beat)

    print "model:                 " + model
    print "status:                " + string(g.status) + (" " + g.error if g.error != "" else "")
    print "chunks streamed:       " + string(g.chunks)
    print "first chunk after:     " + string(round(g.first_chunk, 2)) + " s"
    print "finished after:        " + string(round(g.finished, 2)) + " s"
    print "timer ticks meanwhile: " + string(g.ticks)
    print "longest gap in ticks:  " + string(round(g.max_gap, 3)) + " s (timer every 0.05 s)"
    print "words in the window:   " + string(count(split(trim(stream_view.read("prose")), " ")))
    print "---"
    print stream_view.read("prose")
end program
