' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' Spike C: can the author's Claude subscription answer through the Claude Code
' CLI, launched with `process.start` and read by a timer, streaming into the
' window while `ui.run()` holds the thread?
'
' The child is started with ANTHROPIC_API_KEY unset, because a key in the
' environment takes precedence over the subscription login.
'
' Run:  QT_QPA_PLATFORM=offscreen gbasic spikes/claude_stream.bas
' Env:  SCIFI_CLAUDE_MODEL (default: Claude Code's own default)

window stream_view( title: "Claude Code stream spike", width: 700, height: 500 )
    column( margin: 8, spacing: 6 )
        text status( label: "starting" )
        memo prose( label: "" )
    end column
end window

' Split complete lines off a buffer of Claude Code's stream-json. Returns
' { rest, pieces, result, is_error }: the unfinished tail, the text deltas the
' complete lines carried, and the final result line's text when it came.
function take_lines(buf)
    pieces = []
    result = unknown
    is_error = false
    nl = find(buf, chr(10))
    while nl != nothing
        line = trim(mid(buf, 0, nl))
        buf = mid(buf, nl + 1, len(buf) - nl - 1)
        if starts_with(line, "{") then
            msg = json_decode(line)
            if msg["type"] = "stream_event" then
                ev = msg.event
                if ev["type"] = "content_block_delta" and ev.delta["type"] = "text_delta" then
                    pieces = append(pieces, ev.delta.text)
                end if
            else if msg["type"] = "result" then
                result = default(msg["result"], "")
                is_error = msg["is_error"] = true
            end if
        end if
        nl = find(buf, chr(10))
    end while
    return { rest: buf, pieces: pieces, result: result, is_error: is_error }
end function

program main(args)
    system = "You are drafting prose for a novelist. Write only the scene. Close third person, past tense."
    prompt = "In about 120 words: late at night, a young research assistant notices that a glassy droplet she brought in from an alien forest has crept toward her across the lab bench."

    argv = [ "-p", prompt, "--system-prompt", system, "--tools", "",
             "--strict-mcp-config", "--setting-sources", "",
             "--no-session-persistence", "--output-format", "stream-json",
             "--verbose", "--include-partial-messages" ]
    model = env("SCIFI_CLAUDE_MODEL")
    if not is_unknown(model) then
        argv = append(argv, "--model")
        argv = append(argv, model)
    end if

    g = { buf: "", text: "", chunks: 0, ticks: 0, max_gap: 0, last_tick: 0,
          started: 0, first_chunk: 0, finished: 0, result: "", is_error: false,
          exit_code: -1, stderr: "", running: true }

    if not ui.can_display() then
        print "no display"
        return
    end if
    ui.open(stream_view)

    g.started = monotonic()
    child = process.start({ command: "claude", args: argv,
                            env: { ANTHROPIC_API_KEY: nothing } })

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

            if g.running then
                st = child.poll()
                out = child.read()
                g.stderr = g.stderr + out.stderr
                tail = chr(10) if not st.running else ""
                got = take_lines(g.buf + out.stdout + tail)
                g.buf = got.rest
                for each piece in got.pieces
                    if g.chunks = 0 then
                        g.first_chunk = monotonic() - g.started
                    end if
                    g.chunks = g.chunks + 1
                    g.text = g.text + piece
                end for
                if not is_unknown(got.result) then
                    g.result = got.result
                    g.is_error = got.is_error
                end if
                if got.pieces != [] then
                    stream_view.write("prose", g.text)
                    stream_view.write("status", string(g.chunks) + " chunks")
                end if
                if not st.running then
                    g.running = false
                    g.exit_code = st.exit_code
                    g.finished = monotonic() - g.started
                    stream_view.write("status", "done")
                    ui.stop()
                end if
            end if
        end while
    end watch

    rc = ui.run()
    cancelled = timer.cancel(beat)

    print "exit code:             " + string(g.exit_code)
    print "reported an error:     " + string(g.is_error) + (" (" + g.result + ")" if g.is_error else "")
    print "chunks streamed:       " + string(g.chunks)
    print "first chunk after:     " + string(round(g.first_chunk, 2)) + " s"
    print "finished after:        " + string(round(g.finished, 2)) + " s"
    print "timer ticks meanwhile: " + string(g.ticks)
    print "longest gap in ticks:  " + string(round(g.max_gap, 3)) + " s (timer every 0.05 s)"
    print "streamed = final text: " + string(trim(g.text) = trim(g.result))
    print "words in the window:   " + string(count(split(trim(stream_view.read("prose")), " ")))
    if trim(g.stderr) != "" then
        print "stderr:                " + trim(g.stderr)
    end if
    print "---"
    print stream_view.read("prose")
end program
