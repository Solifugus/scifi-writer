' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' vcs -- a story folder kept as a git repository (design §3): made one when
' the story is started, if git is installed and the settings allow it, and
' committed to at the natural points (a save, a draft, a critique, a kept
' revision), so the story's whole history is there for free.
'
' Only a folder with its own .git counts: a story inside another repository
' (the demo, inside this one) is never committed to by mistake. Git is run,
' never linked, with no shell; what it says when it fails is handed back.

library vcs

    function available()
        return not is_unknown(process.which("git"))
    end function

    function is_repo(folder)
        return exists(join_path(folder, ".git"))
    end function

    ' Make the folder a repository on branch master, ignoring what is
    ' rebuilt or private to this machine (build/, .history/), and commit
    ' what is there. Returns { ok, error }.
    function init(folder, message)
        if is_repo(folder) then
            return { ok: true, error: "" }
        end if
        r = _git(folder, ["init", "-q", "-b", "master"])
        if not r.ok then
            return r
        end if
        ignore = join_path(folder, ".gitignore")
        if not exists(ignore) then
            done = write({file}ignore, "# Rebuilt by Story > Compile, and kept by scifi-writer outside history." + chr(10) + "build/" + chr(10) + ".history/" + chr(10))
        end if
        got = commit(folder, message)
        return { ok: got.ok, error: got.error }
    end function

    ' Commit everything that changed, if anything did.
    ' Returns { ok, error, made } (made false when there was nothing to commit).
    function commit(folder, message)
        r = _git(folder, ["add", "-A"])
        if not r.ok then
            return merge(r, { made: false })
        end if
        quiet = process.run({ command: "git", args: ["diff", "--cached", "--quiet"], cwd: folder })
        if quiet.exit_code = 0 then
            return { ok: true, error: "", made: false }
        end if
        r = _git(folder, ["commit", "-q", "-m", message])
        return merge(r, { made: r.ok })
    end function

    ' The newest commits: [ { hash, when, message } ], at most `n`.
    function recent(folder, n)
        out = []
        if not is_repo(folder) then
            return out
        end if
        r = process.run({ command: "git", args: ["log", "-n", string(n), "--format=%h%x09%cs%x09%s"], cwd: folder })
        if r.exit_code != 0 then
            return out
        end if
        for each line in split(trim(r.stdout), chr(10))
            parts = split(line, chr(9))
            if count(parts) >= 3 then
                out = append(out, { hash: parts[0], when: parts[1], message: parts[2] })
            end if
        end for
        return out
    end function

    function _git(folder, args)
        r = process.run({ command: "git", args: args, cwd: folder })
        if r.exit_code = 0 then
            return { ok: true, error: "" }
        end if
        said = trim(r.stderr) if trim(r.stderr) != "" else trim(r.stdout)
        return { ok: false, error: "git " + args[0] + ": " + (said if said != "" else "exit " + string(r.exit_code)) }
    end function

end library
