---
title: Notes on scaling up agentic coding
date: 2026-12-23
---

**TL;DR:** running a few Claude Codes at once is really useful, but it can slow
your computer down, and it gets harder to check all the code. Here are some
things you can set up ahead of time to help with that. For most of them, you can
paste the prompt into Claude and it will do it for you

## Keep /tmp from filling up on Ubuntu

I kept getting 'No space left on device' errors even though my disk had plenty
of room. It turns out that recent Ubuntu keeps /tmp in memory instead of on your
disk ([source][1]), and Claude Code and my tests were filling it up. There are
two ways to avoid this:

- **Have Ubuntu keep /tmp on your disk.** This is what I did. Run
  `sudo systemctl mask tmp.mount` and reboot
- **Or have Claude Code use another folder.** Run
  `mkdir -p ~/.cache/claude-tmp`, then start it with
  `TMPDIR=~/.cache/claude-tmp claude`. You will need to clean that folder up
  yourself sometimes

## Check if you need the TypeScript plugin

I saw an infographic that said LSP saves tokens, so I've been testing the
[typescript-lsp plugin][2] on and off. I don't think it worked for me. When I
looked through my logs, Claude hadn't used it once

It also starts a separate TypeScript server for every session. Those used 24GB
of my 32GB of memory by themselves, and then the tests, lint and command line
typechecks ran on top of that. Oops

You can run `/plugin` to see if you have it. If you don't need it, this turns it
off:

```
/plugin disable typescript-lsp@claude-plugins-official
```

## Clean up old dev servers automatically

I found 9 dev servers still running on my computer, for folders that I had
already deleted. A hook can clean those up for you:

> Add a SessionStart hook that stops any node process whose working directory
> has been deleted. Show me what it would stop before you turn it on

## Give each session a git worktree

I used to keep several clones of the same repo so my sessions didn't edit the
same files. A worktree does the same thing with less hassle: it's a separate
folder for a branch, and Claude Code can make one for you:

```
claude --worktree
```

It goes in `.claude/worktrees`, so add that to your .gitignore. When you exit,
it helps you clean up ([docs][3])

## Make lint, typecheck and tests fast

Claude runs these a lot, so making them faster helps every session

- **Typecheck:** [tsrs](https://github.com/oxc-project/tsrs) was almost 5 times
  faster than tsgo on our code, and used less than a third of the memory
- **Lint:** [oxlint](https://oxc.rs/docs/guide/usage/linter) is a fast option
- **Tests:** you can run only the ones affected by a change

> Find our slowest tests and speed them up. Make sure that the faster tests
> still catch the same bugs

## Limit how many heavy jobs run at once

Test runners often use all of your CPU cores by default, and typechecks can use
a lot of memory. If several sessions run them at the same time, everything slows
down. Letting them take turns avoids that, and is often faster overall

> Make a script that only lets 2 heavy commands run at a time on this computer,
> across all worktrees, and use it for the typecheck and tests. Add a hook that
> reminds you to use it if you run tsc directly

## Run tests on another computer

If you have another computer, even an old laptop, Claude can run your tests
there over ssh. I set this up with my other laptop, and now my main one doesn't
have to do it all. Turn on ssh on that computer, run
`ssh-copy-id you@othercomputer.local` on yours, and then:

> I can ssh to you@othercomputer.local. Make a script that copies my code there,
> including uncommitted changes, and runs the tests. Give each worktree its own
> folder, and never delete anything outside of those folders. Limit how many
> jobs run there, and reuse one ssh connection

I added the part about reusing one connection because we connected to our server
so many times that it blocked us

## Check CI before and after each push

If you use pull requests and only merge when CI is green, you already have most
of this. We often push straight to main, so we use two hooks:

- **Before a push:** run lint, format and typecheck, and check that main isn't
  already red, so new changes don't pile up on top of a broken build
- **After a push:** wait for CI to finish and tell Claude if it fails. Otherwise
  it's easy to never find out, which happened to us

> Add a git pre-push hook that runs lint, format and typecheck. If CI is red on
> main, only let the fix through. Then add a Claude Code hook that waits for CI
> after a push, and tells you if it fails so you can fix it

## Keep backups

I used to not have good backup hygiene, but I had Claude help me set up a
Raspberry Pi with some leftover hard drives attached to it, using
[restic](https://restic.net). Boom. Backups

See also:
[Maximizing agentic coding, or, wtf is a PRD](/posts/2026-03-15-maxagent)

_First drafted on November 20, 2026 (the /tmp part) and December 23. This is LLM
aided writing, made with Claude Code from my notes, scripts and commit messages_

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]: https://code.claude.com/docs/en/plugins/code-intelligence
[3]: https://code.claude.com/docs/en/worktrees
