---
title:
  Running 8 Claude Codes at once fills up /tmp (even if it isn't eating your
  RAM)
date: 2026-11-20
---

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

## Why /tmp is a small, RAM-backed tmpfs now

On recent Ubuntu (since 24.10, and Debian made the same change), /tmp is a
tmpfs, which is a filesystem backed by RAM instead of your disk. It is capped at
half your RAM: 16GB on my 32GB machine, no matter how much free disk you have
([source][1]). To check yours:

```
findmnt -no FSTYPE -T /tmp
df -h /tmp
```

## Claude Code scratchpads and build files pile up in /tmp

Claude Code keeps a scratchpad directory for each session in
`/tmp/claude-<uid>/`, and the tests, builds and type checks it runs often write
to /tmp too. After a few days of many sessions it adds up. Mine had grown to
12GB of 16GB, and one session alone had a 3.8GB scratchpad. To see yours:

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
worse than a full /tmp. The 10 day cleanup still runs when /tmp is on disk, so
it won't grow forever

Other options:

- Delete old session directories in `/tmp/claude-<uid>/`. Look at what is in
  them first, and don't delete a session you are still using
- Point just Claude Code at disk with the `CLAUDE_CODE_TMPDIR` setting
  ([docs][3]). Create the directory first, then put this in
  `~/.claude/settings.json`:

```json
{ "env": { "CLAUDE_CODE_TMPDIR": "/home/you/.cache/claude-tmp" } }
```

This moves Claude Code's own files, including scratchpads. The tests and builds
that Claude runs still use your shell's `$TMPDIR`, which is /tmp unless you set
it

## Footnote: is it also eating my RAM?

My machine had also been struggling with memory lately, and since tmpfs lives in
RAM I suspected the two were related. They weren't, at least for me. I logged
memory, swap and /tmp every 10 seconds for two weeks, moving /tmp to disk
halfway through, and the machine was no better afterward. Running too much at
once on 32GB was the real problem

Why wasn't it? My best guess is swap. Files in a tmpfs are ordinary pageable
memory, so when RAM gets tight the kernel can push cold /tmp pages out to swap
like any other idle memory. A scratchpad that nobody has touched in days is the
easiest thing to evict. I have a 64GB swap file, so I'd guess a lot of my 12GB
of old /tmp files was parked there, while the running agents, node processes
and type checkers were what the RAM was actually needed for. If so, moving /tmp
to disk just moved cold data from one place on disk to another

It is still a bit odd to me, because I would expect cold data in RAM to cost
something. Some things I'd check if you want to confirm this on your own
machine:

- `free -h` has a `shared` column, which is mostly tmpfs usage. Compare it to
  your /tmp usage in `df`
- `grep -E 'Shmem|SwapTotal|SwapFree' /proc/meminfo` shows the same numbers
  along with how much swap is in use
- A big `used` number in `free` that isn't `shared` means your processes, not
  /tmp, are the pressure

If you have no swap at all, tmpfs is more likely to hurt, since a full /tmp
would then really be holding RAM hostage. I didn't test that

Sources

- [ubuntu-devel: /tmp and /var/tmp in Ubuntu][1] (switchover to tmpfs in the
  24.10 cycle, released late 2024)
- [Claude Code scratchpad directory][2]
- [Claude Code environment variables][3]

[1]: https://www.mail-archive.com/ubuntu-devel@lists.ubuntu.com/msg11663.html
[2]:
  https://code.claude.com/docs/en/claude-directory.md#session-scratchpad-directory
[3]: https://code.claude.com/docs/en/env-vars
