---
title: Escape the maze of booleans
date: 2026-12-23
---

Configuration often grows "organically". You add one boolean at a time until
`hideXylophone` sits next to `showZebra`, and you have to remember which flags
show things and which ones hide them. Some flags can also contradict each other
(`colorByStatus` and `colorByPriority` both on), and it isn't clear which one
wins.

We ran into this with [JBrowse](https://jbrowse.org), a genome browser I work
on. When we redid the settings, some of the booleans seemed to be standing in
for something else. Some questions to ask about your own (the examples are made
up):

- **Is it one choice out of a few?** `darkMode` + `useSystemTheme` could be
  `theme: "light" | "dark" | "system"`.
- **Is it part of a number?** `enableRetry` + `retryCount` could be
  `retry.count`, with 0 for off.
- **Is it several settings at once?** `compactMode` might be changing the
  sidebar, the text size and the row spacing, and someone may want just one of
  those.
- **Is it a filter?** `hideArchived` and `showDrafts` both say which items you
  see, so they could be entries in one list, like
  `{ field: "archived", equal: false }`.
- **Is it pointing at your data?** `colorByStatus` and `colorByPriority` could
  be `color: { field: "status" }`.

These overlap, and there are probably others. Sometimes a boolean is just a
boolean.

For plain on/off settings, we settled on naming the thing, then saying whether
it is on:

- Things you see: `header.show` instead of `hideHeader`, `drawHeader` or
  `displayHeader`.
- Things it does: `cache.enabled` instead of `noCache`, `useCache` or
  `enableCache`.
- We try to avoid negatives, so `noCache: false` becomes `cache.enabled: true`.
  The default flips with the name, and old configs need their value inverted.
- We also leave verbs out of the thing's name, so the ending is `.show` or
  `.enabled` instead of a mix of `hide`, `draw`, `display`, `use` and `enable`.
- New options then have a place to go (`header.search.show` instead of
  `hideHeaderSearch`).

**Other tips:**

- Borrow an existing vocabulary if one fits (e.g., grammar of graphics like
  [Vega-Lite](https://vega.github.io/vega-lite/) or
  [ggplot2](https://ggplot2.tidyverse.org), or query languages for filters).
- If people will hide something and bring it back, it can help to keep on/off
  separate, so their choice isn't lost (`labels.show` + `labels.placement`, not
  `labels: "none" | "top" | "bottom"`).
- If your config is small, you might not need a rewrite. Fixing the names might
  be enough.
- A filter list is a small query language, and it is harder to build a checkbox
  for. It pays off when you have many of these flags, not one.
- You don't have to nest anything. Nested settings need rules for how they merge
  with the defaults, and flat dotted keys avoid some of that (VS Code uses keys
  like `editor.minimap.enabled`).
- It can be a lot of work. It took us more than a month, a few old settings had
  no equivalent, and we can't rewrite other people's plugins.
- Coding agents might change the equation. Short flags like `hideHeader` are
  easier to type by hand, but if an agent is writing the config, maybe being
  consistent matters more.

**Prompt to audit your own config:**

<blockquote class="prompt">
List every boolean in our configuration. For each one, tell me what it controls
and whether something other than a boolean might describe it better, e.g. a
choice out of a few, a number or a filter. It's fine if the answer is no. Point
out where the names are inconsistent. Don't change any code yet.
</blockquote>

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes_
