---
title: Too many Claude Codes, not enough /tmp
date: 2026-12-21
---

**TL;DR:** run `sudo systemctl mask tmp.mount` and reboot, so /tmp lives on disk
instead of in a small RAM-backed tmpfs

Does your terminal keep throwing weird errors, ending in 'No space left on
device', even though your disk has plenty of room? It's probably all the Claude
Codes you have running, each making scratchpads in /tmp, which can be a small
tmpfs with its own size limit:

```
$ df -h /tmp
Filesystem      Size  Used Avail Use% Mounted on
tmpfs            16G   16G     0 100% /tmp
```

(If it isn't at 100%, try `df -i /tmp`. It can also run out of files, and
`node_modules` folders make a lot of those)

## Why /tmp is small now

On recent Ubuntu (since 24.10, and Debian made the same change), /tmp is a
tmpfs, capped at half your RAM: 16GB on my 32GB machine, no matter how much free
disk you have ([source][1]). To check yours:

```
findmnt -no FSTYPE -T /tmp
df -h /tmp
```

## What fills it

Claude Code keeps a scratchpad directory for each session in
`/tmp/claude-<uid>/`, and the tests, builds and type checks it runs often write
to /tmp too. Mine had grown to 12GB of 16GB, and one session alone had a 3.8GB
scratchpad. To see yours:

```
du -sh /tmp/claude-*/*/*
```

Scratchpads are deleted after 30 days by default ([docs][2]), but Ubuntu clears
untouched files in /tmp after 10 days and a tmpfs is wiped on reboot, so don't
keep anything you care about in one

## Fixes

The easiest fix is to put /tmp back on disk, so it shares your disk's free space
instead of having its own 16GB:

```
sudo systemctl mask tmp.mount
```

This takes effect at the next boot, and you can undo it with
`sudo systemctl unmask tmp.mount`. Check `df -h /` first, since a full disk is
worse than a full /tmp

Other options:

- Delete old session directories in `/tmp/claude-<uid>/`, but not ones you are
  still using
- Point just Claude Code at disk with `CLAUDE_CODE_TMPDIR` ([docs][3]). Create
  the directory first, then put this in `~/.claude/settings.json`:

```json
{ "env": { "CLAUDE_CODE_TMPDIR": "/home/you/.cache/claude-tmp" } }
```

This moves Claude Code's own files, including scratchpads. The tests and builds
that Claude runs still use your shell's `$TMPDIR`, which is /tmp unless you set
it. Also, tmpfs lives in RAM, but this wasn't a memory problem for me [^ram]

[^ram]:
    I suspected a full /tmp was also eating my RAM, but logging memory, swap and
    /tmp every 10 seconds for two weeks (moving /tmp to disk halfway) showed no
    improvement. My guess is swap: tmpfs pages are pageable, so cold scratchpads
    get pushed out to swap while running agents and type checkers use the real
    RAM. If you have no swap, a full /tmp could hurt more. `free -h` (the
    `shared` column is mostly tmpfs) will tell you what's going on in yours

See also:
[Too many Claude Codes, too many tsservers](/posts/2026-12-22-claudecodetsserver)

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]:
  https://code.claude.com/docs/en/claude-directory.md#session-scratchpad-directory
[3]: https://code.claude.com/docs/en/env-vars
