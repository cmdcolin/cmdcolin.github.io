---
title: Strategies for scaling up agentic coding
date: 2026-12-23
---

**TL;DR:** if you run a bunch of Claude Codes at once, your computer becomes the
bottleneck. Move their temp files off /tmp, turn off plugins that use a lot of
memory, make your lint and typecheck fast, let only a couple of heavy jobs run
at a time, send the tests to a second or third computer over ssh, and add checks
that stop an agent from pushing broken code. It also helps to give your settings
one consistent design, so agents aren't adding to a maze of booleans

I often have several Claude Code sessions going on my laptop, which has 32GB of
RAM and 8 cores. Claude mostly waits on the network, but each session also runs
its own lint, typecheck, tests and dev servers. As I write this, the load
average is 35 on a computer that can run 16 threads

These are the things that have helped, using
[jbrowse-components](https://github.com/GMOD/jbrowse-components) (about 8,600
TypeScript files) as the main example

## Move temp files off /tmp

If your terminal keeps throwing weird errors ending in 'No space left on
device', even though your disk has plenty of room, it's probably /tmp:

```
$ df -h /tmp
Filesystem      Size  Used Avail Use% Mounted on
tmpfs            16G   16G     0 100% /tmp
```

On recent Ubuntu (since 24.10, and Debian made the same change), /tmp is a small
RAM disk, capped at half your RAM ([source][1]). Claude Code keeps a scratchpad
directory there for each session, and the tests and builds it runs often write
there too. One of my sessions had a 3.8GB scratchpad. There are two ways to fix
this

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

## Turn off the TypeScript plugin

The [typescript-lsp plugin][3] for Claude Code starts a separate TypeScript
server (tsserver) for every session. I had 7 of them using 24GB between them,
and my computer was swapping badly. In about 500 session logs, Claude had never
once called the tool that the plugin adds. It just used grep

It isn't on by default, but Claude Code can offer to install it, so you might
have said yes and forgotten. Run `/plugin` to see if you have it, and this to
turn it off:

```
/plugin disable typescript-lsp@claude-plugins-official
```

`ps` and `top` can hide this problem, because their RES/RSS column leaves out
swap. One of my servers looked like 0.2GB but had another 2.8GB swapped out

## Kill leftover dev servers

Agents start dev servers and forget about them. I had 9 Astro servers running
from git worktrees that had already been deleted. On Linux, this lists processes
whose folder is gone:

```bash
ls -l /proc/[0-9]*/cwd 2>/dev/null | grep '(deleted)'
```

Stopping those and the TypeScript servers took my swap from 34GB to 12GB

## Make lint, typecheck and tests fast

A person might run the typecheck a few times a day. Agents run it after almost
every change, and several of them do it at the same time, so a slow one hurts a
lot more than it used to

- **Typecheck:** we switched from tsgo (the Go version of TypeScript) to
  [tsrs](https://github.com/oxc-project/tsrs) (a Rust port). On our repo,
  measured on a 24-core server, it went from 8.7 seconds and 5.7GB of memory to
  1.8 seconds and 1.6GB. The memory matters as much as the time when a few of
  them run at once
- **Lint:** we use [oxlint](https://oxc.rs/docs/guide/usage/linter), which is
  also written in Rust
- **Tests:** we only run the test files that are affected by a change. Jest has
  `--findRelatedTests` for this, and vitest has `vitest related`. We also moved
  our slowest test files to run only on CI

You can also ask Claude to find your slowest tests and speed them up. It got
five of ours from 6.7 seconds down to 1.9, and it broke the code on purpose to
check that the faster tests still failed

## Only let a couple of heavy jobs run at once

Even with a faster typecheck, a dozen agents running one at the same time can
make your computer swap. It is faster overall if they wait in line. This script
runs any command, but only lets two of them run at a time:

```bash
#!/bin/bash
# Run a command, but only let 2 of them run at a time on this computer
mkdir -p /tmp/heavy-slots
while true; do
  for i in 1 2; do
    exec 9>/tmp/heavy-slots/$i
    if flock -n 9; then
      "$@" 9>&-
      exit $?
    fi
  done
  sleep 1
done
```

Save it as `heavy` somewhere on your PATH, and put it in your package.json
scripts, e.g. `"typecheck": "heavy tsc --noEmit"`. It uses `flock`, which comes
with Linux but not macOS

Claude will sometimes ignore your script and run `npx tsc` directly. You can ask
it not to in CLAUDE.md, but a [hook](https://code.claude.com/docs/en/hooks)
actually stops it. This one blocks the command and tells Claude what to run
instead:

```bash
#!/bin/bash
cmd=$(jq -r '.tool_input.command')
if [[ $cmd =~ ^(npx |pnpm )?tsc ]]; then
  echo "Don't run tsc directly. Run: pnpm typecheck" >&2
  exit 2
fi
```

And in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [{ "type": "command", "command": "~/.claude/refuse-tsc.sh" }]
      }
    ]
  }
}
```

## Run the tests on a second or third computer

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

3. Give it a short name in `~/.ssh/config`:

```
Host testbox
  HostName othercomputer.local
  User you
  ControlMaster auto
  ControlPath ~/.ssh/cm-%r@%h:%p
  ControlPersist 10m
```

4. Check that `ssh testbox hostname` works, and install node, git, and whatever
   else your tests need

The `.local` name usually works on a home network, but you can use the IP
address if it doesn't. The `Control` lines make ssh reuse one connection, which
helps because agents connect a lot

Then you can copy your code over and run the tests with one command:

```bash
rsync -a --delete --exclude .git --exclude node_modules \
  --filter=':- .gitignore' ./ testbox:myrepo/ &&
  ssh testbox 'cd myrepo && pnpm install && pnpm test'
```

This includes uncommitted changes, and skips anything in your .gitignore. It
also deletes files from `myrepo` on the other computer that you don't have
locally, so only use that folder for this. Put it in a script, and tell Claude
about it in your CLAUDE.md, e.g. "run the full tests with ./test-remote.sh, not
on this computer". Claude can do everything your user can do on that computer,
so make it a separate account if there is anything you care about on there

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

## Add gates so agents can't push broken code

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

Gates can get slow though. Ours went from about 4 minutes to 6 and a half on a
busy computer after we added more checks, so we later moved the slowest ones to
CI

## Replace a maze of booleans with one design

This one is about the code and not the computer. It's easy to add one more
boolean every time you want a new option, and with agents you can add them very
fast. JBrowse had built up a maze of these over the years. What got us out of it
was the grammar of graphics, where you describe a plot by saying which field in
your data sets the position, the color and so on. I wrote about how that came
about in [my post on steering Claude](/posts/2026-12-21-steering)

One problem with the maze is that every boolean gets named on the spot, so you
end up with a `hideXylophone` next to a `showZebra`. Then you have to remember
which things are 'hide' and which are 'show', and `hideXylophone: false` is a
double negative. JBrowse v4 really had this, and for tracks in v5 it is nearly
always `show`, on the thing you are showing:

| v4                                  | v5                                          |
| ----------------------------------- | ------------------------------------------- |
| `hideMismatches: true`              | `pileup.mismatches.show: false`             |
| `showSoftClipping: true`            | `pileup.softclips.show: true`               |
| `drawProperPairs: false`            | `readConnections.ordinaryPairs.show: false` |
| `displayDirectionalChevrons: false` | `chevrons.show: false`                      |

It can be more verbose, but it is systematic. We aren't done with it, either.
While helping me with this post, Claude noticed that our main view still has a
`hideHeader` next to a `showCenterLine`, and another view has a `showHeader`

Other settings turned out to be filters. These are three from v4, on three
different displays of the same sequencing reads, each with its own name and its
own code:

```
drawInter: false        // read arcs: hide links to other chromosomes
drawSingletons: false   // read cloud: hide reads with no mate
minArcScore: 5          // coverage: hide splice arcs with under 5 reads
```

In v5, they are all entries in one list:

```json
{
  "filter": [
    { "field": "connection.interchrom", "equal": false },
    { "field": "alone", "equal": false },
    { "field": "junction.reads", "gte": 5 }
  ]
}
```

A gene track takes the same kind of list, e.g. `{ "field": "score", "gte": 20 }`

You can often translate the old settings into the new ones automatically.
JBrowse v5 opens a v4 config as is, and rewrites the old names while it loads.
It's a bit lossy, since some old settings have no equivalent and get dropped

Simple things can also stay short, and unpack into the full version when you
need more. `"color": "strand"` is short for `"color": { "field": "strand" }`,
and then you can add a scale or a legend to that

The grammar goes beyond drawing, too. The same small set of words covers which
records you see (`filter`), what order they go in (`sort`), how they are split
into groups (`facet`), and what it says when you hover over one (`tooltip`). The
menus, the config file and the share links all read and write the same objects,
and so does the code that hands our data to R

Having one design helps with agents in a few ways:

- **There is less to learn.** If an agent knows how to color reads by a field,
  it knows how to color genes by one
- **A new option often doesn't need new code.** It can be another field in the
  filter, and not another boolean with its own menu item and its own tests
- **Mistakes can be caught by a program.** If an agent guesses at a name like
  `hideMismatches`, `jbrowse validate` tells it what to use instead (trimmed a
  bit here):

```
error: pileup.hideMismatches: unknown slot "hideMismatches"
  did you mean "mismatches"?
  ReadsPileup takes show, collapsed, mark, maxLayoutHeight, mismatches,
  softclips, connectors and bases
```

We also have a script that prints every track setting and where it is used, and
a test that fails if two track types spell the same idea differently and nobody
wrote down why

## Give each agent a git worktree

A [worktree](https://git-scm.com/docs/git-worktree) is a separate folder for a
branch, so agents don't edit the same files at the same time. A few traps:

- Don't symlink `node_modules` from your main checkout to save space. With pnpm,
  an install in the worktree can rewrite the main one, and it breaks when the
  worktree is deleted
- Tell agents not to use `git stash`. The stash is shared between all worktrees,
  so one agent can pop another one's changes
- Delete worktrees when they're done, and the dev servers that go with them

## Keep backups

With this many agents running commands, I want a copy of my files somewhere they
don't normally touch. I had Claude help me set up a Raspberry Pi 4 with a big
external drive as storage on my home network, also just over ssh. It's too slow
to run tests on, but my laptop now backs up to it every night with
[restic](https://restic.net)

## Where to start

The /tmp fix and a pre-push hook are the easiest, so I'd do those first. If your
computer is still slow, look at memory before CPU, because swapping makes
everything slow. Setting up a second computer takes the longest, but it's the
one that lets you keep adding agents

See also:
[Maximizing agentic coding, or, wtf is a PRD](/posts/2026-03-15-maxagent)

_First drafted on December 23, 2026, and the /tmp part on November 20. This is
LLM aided writing, made with Claude Code from my notes, scripts and commit
messages_

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]: https://code.claude.com/docs/en/env-vars
[3]: https://code.claude.com/docs/en/plugins/code-intelligence
