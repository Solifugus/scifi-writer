' SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
' Copyright 2026 Matthew C. Tedder
'
' A story kept in git: made a repository on branch master with build/ and
' .history/ ignored, committed to only when something changed, and never a
' folder that merely sits inside another repository. Needs git and a git
' identity (user.name, user.email); nothing printed depends on whose.

load story from "../src/story.bas"
load vcs from "../src/vcs.bas"

program main(args)
    here = directory_name(program_file())
    nl = chr(10)
    work = string(temp_dir())

    print "git installed: " + string(vcs.available())
    folder = join_path(work, "a-story")
    made = story.create(folder, "A Story", join_path(here, "../templates"))
    print "a repository before: " + string(vcs.is_repo(folder))
    got = vcs.init(folder, "Start the story")
    print "init: ok " + string(got.ok) + " [" + got.error + "], a repository " + string(vcs.is_repo(folder))
    print ".gitignore:"
    for each line in split(trim(read(join_path(folder, ".gitignore"))), nl)
        print "  | " + line
    end for
    branch = process.run({ command: "git", args: ["branch", "--show-current"], cwd: folder })
    print "branch: " + trim(branch.stdout)

    print "nothing changed: " + string(vcs.commit(folder, "Nothing").made)
    done = write({file}join_path(folder, "plot.md"), "## 1. A beginning" + nl + "- Something happens." + nl)
    made = make_dir(join_path(folder, "build"), { parents: true })
    done = write({file}join_path(folder, "build/book.pdf"), "not tracked")
    s1 = story.stash(folder, "plot.md", "kept aside")
    got = vcs.commit(folder, "Save plot.md")
    print "a save: made " + string(got.made) + " [" + got.error + "]"
    tracked = process.run({ command: "git", args: ["ls-files"], cwd: folder })
    print "tracked: " + replace(trim(tracked.stdout), nl, ", ")
    for each c in vcs.recent(folder, 5)
        print "  " + c.message + " (" + string(len(c.hash) >= 7) + ", " + string(len(c.when) = 10) + ")"
    end for
    print "init again: ok " + string(vcs.init(folder, "again").ok) + ", commits " + string(count(vcs.recent(folder, 9)))

    print "inside another repository: " + string(vcs.is_repo(join_path(here, "../examples/stories/the-signal")))
    print "not a repository: " + string(vcs.recent(join_path(work, "nowhere"), 5))
    gone = remove_tree({dir}work)
end program
