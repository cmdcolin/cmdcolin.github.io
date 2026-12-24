---
title: Notes on scaling up agentic coding
date: 2026-12-23
---

**TL;DR:** if you run a bunch of Claude Codes at once, your computer runs out of
memory, and there is more code than you can check by hand. Most of the fixes are
a prompt away, so here are the problems I had and what to ask for

My laptop has 32GB of RAM and 8 cores

## Fix 'No space left on device' errors on Ubuntu

Recent Ubuntu keeps /tmp in RAM, capped at half of it ([source][1]). Claude Code
and the tests it runs put a lot of files there, so it fills up and also takes
memory from your sessions. Either:

- **Make Ubuntu keep /tmp on your disk.** This is what I did. Run
  `sudo systemctl mask tmp.mount` and reboot
- **Or make Claude Code use another folder.** Run
  `mkdir -p ~/.cache/claude-tmp`, then start it with
  `TMPDIR=~/.cache/claude-tmp claude`. Clean that folder up yourself sometimes

## Turn off the TypeScript plugin to save memory

The [typescript-lsp plugin][2] starts a separate TypeScript server for every
session. I had 7 of them using 24GB of my 32GB, so with everything else running,
my computer ran out of RAM and started swapping to disk, which is very slow

In about 500 session logs, Claude never once used it. Run `/plugin` to see if
you have it, and this to turn it off:

```
/plugin disable typescript-lsp@claude-plugins-official
```

## Stop leftover dev servers

Agents start dev servers and forget about them. I had 9 running from folders
that were already deleted

> Add a SessionStart hook that kills any node process whose working directory
> has been deleted. Show me what it would kill before you turn it on

## Give each agent a git worktree

A worktree is a separate folder for a branch, so agents don't edit over each
other. Start Claude Code like this and it makes one for you:

```
claude --worktree
```

It goes in `.claude/worktrees`, so add that to your .gitignore. Claude Code
blocks edits to your main checkout while it's in there, and helps you clean up
when you exit ([docs][3])

## Make lint, typecheck and tests fast

Agents run these after almost every change, so a slow one hurts a lot more than
it used to

- **Typecheck:** we switched from tsgo to
  [tsrs](https://github.com/oxc-project/tsrs). It is almost 5 times faster on
  our code, and uses 1.6GB of memory instead of 5.7GB
- **Lint:** we use [oxlint](https://oxc.rs/docs/guide/usage/linter)
- **Tests:** we only run the ones affected by a change

> Find our slowest tests and speed them up. Break the code on purpose to check
> that the faster tests still fail

## Limit how many heavy jobs run at once

A dozen typechecks at the same time will still make your computer swap. It is
faster overall if they wait their turn

> Make a script that only lets 2 heavy commands run at a time on this computer,
> across all worktrees, and use it for the typecheck and tests. Add a hook that
> blocks running tsc directly

## Run tests on other computers

If you can ssh to a computer, Claude can use it. An old laptop on your home
network works. I use a 24-core server and my other laptop

Turn on ssh on the other computer, run `ssh-copy-id you@othercomputer.local`,
and then:

> I can ssh to you@othercomputer.local. Make a script that copies my code there,
> including uncommitted changes, and runs the tests. Give each worktree its own
> folder, and never delete anything outside of those folders. Limit how many
> jobs run there, and don't connect over and over to check on them

That last part is there because our server banned us for too many connections

## Check code before each push

I can't check everything by hand, so the computer has to catch the basic stuff.
Before we did this, something would break main and then the next 10-15 pushes
would land on top of it

> Add a git pre-push hook that runs lint, format and typecheck. If CI is broken
> on main, only let the fix through. Then add a Claude Code hook that waits for
> CI after a push, and wakes you up if it fails

## Keep backups

An agent can delete things it shouldn't. My laptop backs up every night to a
Raspberry Pi with a big external drive, using [restic](https://restic.net)

See also:
[Maximizing agentic coding, or, wtf is a PRD](/posts/2026-03-15-maxagent)

_First drafted on November 20, 2026 (the /tmp part) and December 23. This is LLM
aided writing, made with Claude Code from my notes, scripts and commit messages_

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]: https://code.claude.com/docs/en/plugins/code-intelligence
[3]: https://code.claude.com/docs/en/worktrees
