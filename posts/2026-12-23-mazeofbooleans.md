---
title: Escape the maze of booleans
date: 2026-12-23
---

Configuration often grows "organically". You add one boolean at a time until
`hideXylophone` sits next to `showZebra`, and you have to remember which flags
show things and which ones hide them. Some flags can also contradict each other
(`colorByStatus` and `colorByPriority` both on), and it isn't clear which one
wins.

Most messy booleans are actually one of five things:

- **One choice:** `darkMode` + `useSystemTheme` →
  `theme: "light" | "dark" | "system"`.
  - Name it after what you're choosing, not one answer (`theme`, not
    `darkMode`).
  - Keep on/off separate if people will hide something and bring it back, so
    their choice isn't lost (`labels.show` + `labels.placement`, not
    `labels: "none" | "top" | "bottom"`).
  - Leave flags separate if both can be on at once (e.g., bold and italic).
- **A number:** `enableRetry` + `retryCount` → `retry.count`, where 0 means off.
  That is fine when nobody needs the old number back.
- **Several settings:** `compactMode: true` → expose the parts (`sidebar.show`,
  `text.size`, `rows.spacing`) and keep the shortcut as an optional preset that
  the parts override.
- **A filter:** `hideArchived`, `showDrafts` → a single `filter` list with
  entries like `{ field: "archived", equal: false }`. Every entry says what to
  keep, so there is no show or hide to remember.
- **A data field:** `colorByStatus`, `colorByPriority` →
  `color: { field: "status" }`.

The last two come up in apps that show data.

For plain on/off settings, name the thing, then say whether it is on:

- Things you see: `header.show` instead of `hideHeader`, `drawHeader` or
  `displayHeader`.
- Things it does: `cache.enabled` instead of `noCache`, `useCache` or
  `enableCache`.
- No negatives, so `noCache: false` becomes `cache.enabled: true`. The default
  flips with the name, and old configs need their value inverted.
- No verb in the thing's name, so the ending is always `.show` or `.enabled`
  instead of a mix of `hide`, `draw`, `display`, `use` and `enable`.
- New options then have a place to go (`header.search.show` instead of
  `hideHeaderSearch`).

**Other tips:**

- Borrow an existing vocabulary if one fits (e.g., grammar of graphics like
  [Vega-Lite](https://vega.github.io/vega-lite/) or
  [ggplot2](https://ggplot2.tidyverse.org), or query languages for filters).
- Skip the rewrite if your config is small. Fixing the names might be enough.
- A filter list is a small query language, and it is harder to build a checkbox
  for. It pays off when you have many of these flags, not one.
- You don't have to nest anything. Nested settings need rules for how they merge
  with the defaults, and flat dotted keys avoid some of that (VS Code uses keys
  like `editor.minimap.enabled`).
- It can be a lot of work. We did this for [JBrowse](https://jbrowse.org), a
  genome browser I work on, and it took more than a month. A few old settings
  had no equivalent, and we can't rewrite other people's plugins.
- Coding agents might change the equation. Short flags like `hideHeader` are
  easier to type by hand, but if an agent is writing the config, maybe being
  consistent matters more.

**Prompt to audit your own config:**

<blockquote class="prompt">
List every boolean in our configuration. For each one, tell me if it is really
one choice out of a few, a number, several settings at once, a filter, a field
in the data, or just on or off. Suggest a new name for each, and point out where
the names are inconsistent. Don't change any code yet.
</blockquote>

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes_
