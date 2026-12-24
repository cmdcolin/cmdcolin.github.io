---
title: Disable tsserver in Claude Code to get some memory back
date: 2026-12-22
---

**TL;DR:** the `typescript-lsp` plugin for Claude Code starts a separate
TypeScript server (tsserver) for every session, and on a big repo mine grew to
2-4GB each. It isn't on by default, but if you installed it and you run several
sessions at once, turn it off

My computer was crawling today. I have 32GB of RAM, and it was using that plus
another 33GB of swap. The biggest user was tsserver: 7 of them, one per Claude
Code session, using 24GB between them.

## Each session starts its own tsserver

The [typescript-lsp plugin][1] gives Claude Code type errors after each edit and
a tool for things like "find references". It does this by running
`typescript-language-server`, which runs tsserver. Sessions don't share one,
even when they are in the same repo, so the memory adds up with each session you
open.

The plugin isn't installed by default. But if you have
`typescript-language-server` on your PATH, Claude Code can [offer to install
it][1] after it edits a TypeScript file, so you might have said yes at some
point and forgotten. To see if you have it, run `/plugin` in Claude Code.

## How to check tsserver memory use

`ps` and `top` can mislead you here, because their RES/RSS column leaves out
swap. One of my tsservers looked like 0.2GB but had another 2.8GB swapped out.
On Linux, this adds up both:

```bash
for p in $(pgrep -f tsserver.js); do
  awk -v p=$p '/^VmRSS|^VmSwap/ {s+=$2} END {printf "%s %.1fGB\n", p, s/1048576}' /proc/$p/status
done
```

## How to turn off the typescript-lsp plugin

Run `/plugin disable typescript-lsp@claude-plugins-official` in Claude Code, or
put this in `~/.claude/settings.json`:

```json
{ "enabledPlugins": { "typescript-lsp@claude-plugins-official": false } }
```

Check `.claude/settings.json` and `.claude/settings.local.json` in your repo
too, since those can turn it back on for that project. The Claude Code docs also
[suggest disabling the plugin][2] if a language server uses too much memory.

Then restart your sessions, or kill the servers that are already running with
`pkill -f tsserver.js`. That also kills your editor's tsserver, so you may need
to restart it there.

## Claude never called the LSP tool

I don't think I lost much by turning it off. I had turned the plugin on for four
days as an experiment, to see if it would save tokens compared to Claude
grepping around. In about 500 session logs (including subagents), Claude called
the LSP tool zero times. It just kept using grep.

The plugin did give it some type errors after edits. A few were real, but most
were things like "Cannot find name 'test'", which looked like tsserver not
picking up the right config. Having Claude run the type check when it finishes a
change covers this, and that process exits when it's done.

If you run one session at a time, or have a smaller repo, the plugin may be fine
for you.

## Faster TypeScript servers use less memory

A faster TypeScript would probably help. TypeScript 7 (the Go rewrite) has a
language server built in, and so does [tsrs][3], a Rust port of TypeScript 7. I
opened the same 13 files from
[jbrowse-components](https://github.com/GMOD/jbrowse-components) (about 8,600
TypeScript files) in each and asked for all references to one function. All
three gave the same 700 references:

| Language server             | Memory | Time to full answer |
| --------------------------- | ------ | ------------------- |
| tsserver (TypeScript 6.0.3) | 2.8GB  | 97s                 |
| TypeScript 7.1.2 (Go)       | 1.5GB  | 6s                  |
| tsrs 7.1.0 (Rust)           | 0.7GB  | 2s                  |

My computer was busy with other work during this, so don't read much into the
exact times. These are also fresh servers, and they may grow in a long session.

The official plugin still runs tsserver, so to try one of these you would write
a small [plugin of your own][4] with a `.lsp.json` like this:

```json
{
  "tsrs": {
    "command": "tsrs",
    "args": ["--lsp", "--stdio"],
    "extensionToLanguage": {
      ".ts": "typescript",
      ".tsx": "typescriptreact"
    }
  }
}
```

I tested the servers directly and haven't run them inside Claude Code yet. You
would still get one server per session, and Claude may still just use grep.

## How to find leftover dev servers

While you're cleaning up, look for dev servers that agents left running too. I
had 9 Astro servers from git worktrees that had already been deleted. On Linux
this lists processes whose folder is gone:

```bash
ls -l /proc/[0-9]*/cwd 2>/dev/null | grep '(deleted)'
```

After stopping the tsservers and those Astro servers, my swap use went from 34GB
to 12GB in a few seconds.

See also:
[How to stop Claude Code from filling up /tmp on Ubuntu](/posts/2026-12-21-claudecodetmpfs)

_First drafted on December 22, 2026. This is LLM aided writing, made with Claude
Code_

[1]: https://code.claude.com/docs/en/plugins/code-intelligence
[2]:
  https://code.claude.com/docs/en/plugins/troubleshooting#language-server-doesnt-start
[3]: https://github.com/oxc-project/tsrs
[4]: https://code.claude.com/docs/en/plugins/components#lsp-servers
