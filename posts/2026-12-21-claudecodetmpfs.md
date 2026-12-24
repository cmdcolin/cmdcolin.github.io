---
title: How to stop Claude Code from filling up /tmp on Ubuntu
date: 2026-12-21
---

**TL;DR:** recent Ubuntu keeps /tmp in a small RAM disk (a tmpfs), and Claude
Code keeps filling it up. Either (a) configure Claude Code to not use /tmp, or
(b) make Ubuntu keep /tmp on your disk again

Does your terminal keep throwing weird errors, ending in 'No space left on
device', even though your disk has plenty of room? It's probably all the Claude
Codes you have running, each making scratchpads in /tmp:

```
$ df -h /tmp
Filesystem      Size  Used Avail Use% Mounted on
tmpfs            16G   16G     0 100% /tmp
```

(If it isn't at 100%, try `df -i /tmp`. It can also run out of files, and
`node_modules` folders make a lot of those)

## Ubuntu limits /tmp to half your RAM

On recent Ubuntu (since 24.10, and Debian made the same change), /tmp is a
tmpfs, capped at half your RAM: 16GB on my 32GB machine, no matter how much free
disk you have ([source][1]). If this prints `tmpfs`, yours is one too:

```
findmnt -no FSTYPE -T /tmp
```

## Claude Code scratchpads and builds fill /tmp

Claude Code keeps a scratchpad directory for each session in
`/tmp/claude-<uid>/`, and the tests, builds and type checks it runs often write
to /tmp too. Mine had grown to 12GB of 16GB, and one session alone had a 3.8GB
scratchpad. To see yours:

```
du -sh /tmp/claude-*/*/*
```

To free up space right away, delete old session directories in
`/tmp/claude-<uid>/`, but not ones you are still using

Claude Code deletes scratchpads after 30 days by default ([docs][2]), but Ubuntu
clears untouched files in /tmp after 10 days and a tmpfs is wiped on reboot, so
don't keep anything you care about in one

## Option (a): configure Claude Code to not use /tmp

Create a directory on your disk, e.g. `mkdir -p ~/.cache/claude-tmp`, then set
`TMPDIR` to it when you start Claude Code. I'd make this an alias in your
`~/.bashrc` or `~/.zshrc`:

```bash
alias clawd="TMPDIR=~/.cache/claude-tmp claude"
```

Then run `clawd` instead of `claude`. This moves Claude Code's scratchpads, and
also the temp files from the tests and builds it runs, unless a program has /tmp
hardcoded. To check that it worked, ask Claude to run `mktemp`. The path it
prints should be in your new directory

If you don't want an alias, you can put it in `~/.claude/settings.json` instead:

```json
{ "env": { "TMPDIR": "/home/you/.cache/claude-tmp" } }
```

There is also a `CLAUDE_CODE_TMPDIR` setting ([docs][3]), but it only moves
Claude Code's own files. When I tried it, commands that Claude ran still used
/tmp

## Option (b): make Ubuntu keep /tmp on disk

This is what I did. It covers everything that writes to /tmp, and /tmp then
shares your disk's free space instead of having its own 16GB:

```
sudo systemctl mask tmp.mount
```

This takes effect at the next boot, and you can undo it with
`sudo systemctl unmask tmp.mount`. Check `df -h /` first, since a full disk is
worse than a full /tmp

A tmpfs lives in RAM, but a full /tmp wasn't a memory problem for me [^ram]

[^ram]:
    I suspected a full /tmp was also eating my RAM, but logging memory, swap and
    /tmp every 10 seconds for two weeks (moving /tmp to disk halfway) showed no
    improvement. My guess is swap: tmpfs pages are pageable, so cold scratchpads
    get pushed out to swap while running agents and type checkers use the real
    RAM. If you have no swap, a full /tmp could hurt more. `free -h` (the
    `shared` column is mostly tmpfs) will tell you what's going on in yours

See also:
[Disable tsserver in Claude Code to get some memory back](/posts/2026-12-22-claudecodetsserver)

_First drafted on November 20, 2026. This is LLM aided writing, made with Claude
Code_

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]:
  https://code.claude.com/docs/en/claude-directory.md#session-scratchpad-directory
[3]: https://code.claude.com/docs/en/env-vars
