---
title: Notes on scaling up agentic coding
date: 2026-12-23
---

**TL;DR:** if you run a bunch of Claude Codes at once, your computer runs out of
memory, and there is more code than you can check by hand. These are my notes
on:

- Making each session use less memory and CPU
- Sending the tests to other computers
- Stopping agents from breaking main, or each other's work

For most of these you can ask Claude to set it up for you, so I give the prompt
instead of a script. They include some things that I had to find out the hard
way

My laptop has 32GB of RAM and 8 cores (16 threads). As I write this its load
average is 35, about twice what it can run at once

## Fixing Ubuntu's RAM backed tmpfs with heavy Claude Code usage

If your terminal keeps throwing weird errors ending in 'No space left on
device', even though your disk has plenty of room, it's probably /tmp:

```
$ df -h /tmp
Filesystem      Size  Used Avail Use% Mounted on
tmpfs            16G   16G     0 100% /tmp
```

On recent Ubuntu (since 24.10, and Debian made the same change), /tmp is a RAM
disk, capped at half your RAM ([source][1]). Claude Code keeps a scratchpad
directory there for each session, and the tests and builds it runs often write
there too. One of my sessions had a 3.8GB scratchpad, so it doesn't take many
like that to fill it, and those files use memory that your sessions need. There
are two ways to fix this

**Option (a): configure Claude Code to not use /tmp.** Make a directory on your
disk, e.g. `mkdir -p ~/.cache/claude-tmp`, and add an alias to your `~/.bashrc`
or `~/.zshrc`:

```bash
alias clawd="TMPDIR=~/.cache/claude-tmp claude"
```

Then run `clawd` instead of `claude`. This also covers the tests and builds that
Claude runs, unless a program has /tmp hardcoded. There is a
`CLAUDE_CODE_TMPDIR` setting ([docs][2]) too, but when I tried it, commands that
Claude ran still used /tmp

**Option (b): make Ubuntu keep /tmp on your disk.** This is what I did. It takes
effect the next time you reboot, and you can undo it with `unmask`:

```bash
sudo systemctl mask tmp.mount
```

Ubuntu deletes files in /tmp that haven't been used in 10 days, but it won't do
that for the folder in option (a), so clean that one up yourself. With either
option, a busy few days of agents can still fill your disk, so check on it with
`du -sh /tmp/claude-*` (or `~/.cache/claude-tmp` for option (a))

## Turn off the TypeScript plugin to save memory in every session

The [typescript-lsp plugin][3] for Claude Code starts a separate TypeScript
server (tsserver) for every session. I had 7 of them using 24GB between them,
and my laptop only has 32GB of RAM. The Claude sessions, dev servers, tests and
browser need memory too, so all together it was well over 32GB

When that happens, Linux moves some of the memory to swap, which is a file on
your disk. That keeps programs from crashing, but the disk is a lot slower than
RAM, so everything gets slow. I had 34GB in swap at one point

I don't think the plugin was helping either. In about 500 session logs, Claude
had never once called the tool that it adds. It just used grep

It isn't on by default, but Claude Code can offer to install it, so you might
have said yes and forgotten. Run `/plugin` to see if you have it, and this to
turn it off:

```
/plugin disable typescript-lsp@claude-plugins-official
```

`ps` and `top` can hide this problem, because their RES/RSS column leaves out
swap. One of my servers looked like 0.2GB but had another 2.8GB swapped out

## Give each agent a git worktree so they don't edit over each other

A [worktree](https://git-scm.com/docs/git-worktree) is a separate folder for a
branch, so agents don't edit the same files at the same time. A few traps:

- Don't symlink `node_modules` from your main checkout to save space. With pnpm,
  an install in the worktree can rewrite the main one, and it breaks when the
  worktree is deleted
- Tell agents not to use `git stash`. The stash is shared between all worktrees,
  so one agent can pop another one's changes
- Delete worktrees when they're done. That also lets the hook below stop their
  dev servers

## Stop leftover dev servers with a hook to get memory back

Agents start dev servers and forget about them. I had 9 Astro servers running
from git worktrees that had already been deleted. Stopping those and the
TypeScript servers took my swap from 34GB to 12GB

A [hook](https://code.claude.com/docs/en/hooks) is a command that Claude Code
runs for you at certain moments, so you can have one do this cleanup. Ask
Claude:

> Add a SessionStart hook to my ~/.claude/settings.json that kills any node
> process whose working directory has been deleted. Leave servers in folders
> that still exist alone. Show me what it would kill before you turn it on

## Make lint, typecheck and tests fast because agents run them constantly

A person might run the typecheck a few times a day. Agents run it after almost
every change, and several of them do it at the same time, so a slow one hurts a
lot more than it used to

- **Typecheck:** we switched from tsgo (the Go version of TypeScript) to
  [tsrs](https://github.com/oxc-project/tsrs) (a Rust port). On
  [jbrowse-components](https://github.com/GMOD/jbrowse-components) (about 8,600
  TypeScript files), measured on a 24-core server, it went from 8.7 seconds and
  5.7GB of memory to 1.8 seconds and 1.6GB. The memory matters as much as the
  time when a few of them run at once
- **Lint:** we use [oxlint](https://oxc.rs/docs/guide/usage/linter), which is
  also written in Rust
- **Tests:** we only run the test files that are affected by a change. Jest has
  `--findRelatedTests` for this, and vitest has `vitest related`. We also moved
  our slowest test files to run only on CI

You can also ask Claude to find your slowest tests and speed them up. It got
five of ours from 6.7 seconds down to 1.9, and it broke the code on purpose to
check that the faster tests still failed

## Limit how many heavy jobs run at once so your computer doesn't swap

Even with a faster typecheck, a dozen agents running one at the same time is
about 19GB of memory (12 x 1.6GB), which can make your computer swap. It is
faster overall if they wait their turn, which is called a concurrency limit (or
a semaphore). Ask Claude:

> Make a script at scripts/heavy that runs any command, but only lets 2 of them
> run at a time on this computer, across all my worktrees. The others should
> wait for a free slot, and a slot should free up if its command crashes. Use it
> for the typecheck and test scripts in package.json, and make sure one heavy
> command never calls another, since they could end up waiting on each other

Time spent waiting also counts toward Claude's command timeout

Claude will sometimes ignore your script and run `npx tsc` directly. You can ask
it not to in CLAUDE.md, but a hook catches it:

> Add a PreToolUse hook that blocks running tsc directly, including through npx
> or pnpm, and tells you to run pnpm typecheck instead. Test that it blocks
> those and still allows pnpm typecheck

## Run tests on other computers to take load off your own

If you can ssh to a computer, Claude can use it. You don't need a cloud account
or anything fancy. An old laptop on your home network works, and plain ssh is
enough

I have access to a 24-core server, and I also set up my other laptop, an Intel
MacBook Pro. It ran about 2,900 of our test files in a bit over 5 minutes, and
my main laptop didn't have to do any of it

People now criticize Claude for 'overengineering'. It's unclear to me if this is
a good criticism, but if Claude does write more code and more tests than you
would have, the extra computers help you run them all

### Set up ssh on your home network

1. On the other computer, turn on ssh. On Ubuntu, run
   `sudo apt install openssh-server`. On a Mac, go to System Settings → General
   → Sharing and turn on Remote Login. Also set it to not go to sleep
2. On your main computer, copy your ssh key over so it doesn't ask for a
   password (run `ssh-keygen` first if you don't have a key):

```bash
ssh-copy-id you@othercomputer.local
```

Claude can do the rest:

> I can ssh to you@othercomputer.local. Call it testbox in my ~/.ssh/config and
> make ssh reuse one connection. Install what this repo needs to run its tests
> there. Then make a test-remote.sh that copies my code over with rsync,
> including uncommitted changes but not node_modules or .git, and runs the tests
> there. Give each worktree its own folder on testbox, and never delete anything
> outside of those folders. Add a note to CLAUDE.md to run the full tests with
> this and not on my computer

- The `.local` name usually works on a home network, but you can use the IP
  address if it doesn't
- Claude can do everything your user can do on that computer, so make it a
  separate account if there is anything you care about on there

### Let Claude pick a computer that is free

Our script does a bit more than that. It only runs the tests affected by the
change, and if the MacBook is asleep or busy, it uses the server instead. The
agents just run that one command and don't have to think about which computer it
uses. We have a hook for this too, which blocks big test runs on my laptop

Some things we ran into:

- **Too many ssh connections can get you banned.** Agents like to check on a job
  by connecting over and over, and the server blocked us for it, which stopped
  every other agent's work too. Tell them to put everything in one ssh command,
  and to never retry in a loop
- **Limit how many jobs run there too.** Otherwise you just move the problem to
  the other computer. We allow 2 on the MacBook and 4 on the server
- **A Mac isn't Linux.** Two of our test files fail only on the MacBook, because
  it has a different temp folder and its disk ignores upper/lower case in
  filenames

## Check code around each push so agents don't break main

With this many agents, I can't check everything by hand, so the computer has to
catch the basic stuff:

- **A git pre-push hook** that runs lint, format and typecheck. I have the same
  one in about 40 repos. If something fails, the push is stopped and the agent
  sees why
- **No pushing when main is already broken.** Before we added this, something
  would break main and then the next 10-15 pushes would land on top of it. Now
  the hook checks CI first, and only lets the fix through
- **Watching CI after a push.** A Claude Code hook waits for CI to finish, and
  wakes the agent up if it fails, so it can fix it

Ask Claude:

> Add a git pre-push hook to this repo that runs lint, format and typecheck, and
> stops the push if any of them fail. It should also check CI on main first, and
> if main is broken, only let the fix through. Then add a Claude Code hook that
> waits for CI after a push, and wakes you up if it fails so you can fix it

The pre-push hook can get slow though. Ours went from about 4 minutes to 6 and a
half on a busy computer after we added more checks, so we later moved the
slowest ones to CI

## Replace a maze of booleans with one design so agents stop adding more

This one is about the code and not the computer. It's easy to add one more
boolean every time you want a new option, and agents can add them very fast.
JBrowse had built up a maze of these, where some things were `hideXylophone` and
others were `showZebra`

What got us out of it was the grammar of graphics, where you describe a plot by
saying which field in your data sets the position, the color and so on. Now if
an agent knows how to filter or color one kind of track, it knows how to do it
on the others, and a new option is often another field in a filter instead of
another boolean

## Keep backups in case an agent deletes something

With this many agents running commands, I want a copy of my files somewhere they
don't normally touch. I had Claude help me set up a Raspberry Pi 4 with a big
external drive as storage on my home network, also just over ssh. It's too slow
to run tests on, but my laptop now backs up to it every night with
[restic](https://restic.net). An agent that can run that backup can probably
delete old ones too, unless the backup server only allows adding files

## Where to start

The /tmp fix and a pre-push hook are the easiest, so I'd do those first. If your
computer is still slow, look at memory before CPU, because swapping makes
everything slow. Setting up a second computer takes the longest, but it's the
one that lets you keep adding agents

See also:
[Maximizing agentic coding, or, wtf is a PRD](/posts/2026-03-15-maxagent)

_First drafted on November 20, 2026 (the /tmp part) and December 23. This is LLM
aided writing, made with Claude Code from my notes, scripts and commit messages_

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]: https://code.claude.com/docs/en/env-vars
[3]: https://code.claude.com/docs/en/plugins/code-intelligence
