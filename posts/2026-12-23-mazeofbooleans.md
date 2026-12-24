---
title: Escape the maze of booleans
date: 2026-12-23
---

Configuration often grows "organically". You add one boolean at a time until
`hideXylophone` sits next to `showZebra`, and you have to remember which flags
show things and which ones hide them.

Most messy booleans are actually one of four things:

- **One choice:** `darkMode` + `highContrast` →
  `theme: "light" | "dark" | "highContrast"`.
  - Name it after what you're choosing, not one answer.
  - Keep on/off separate if users toggle it and expect their choice to be
    remembered (`labels.show` + `labels.placement`).
  - Leave flags separate if both can be on at once (e.g., bold and italic).
- **A filter:** `hideArchived`, `showDrafts`, `minPriority` → a single `filter`
  list of `{ field, op, value }` objects.
- **A data field:** `colorByStatus`, `colorByPriority` →
  `color: { field: "status" }`.
- **Several settings:** `compactMode: true` → expose the parts (`sidebar.show`,
  `text.size`, `rows.spacing`) and treat the shortcut as optional.

For plain on/off settings, name the thing and use one convention:

- Visuals: `header.show`, `legend.show` and `tooltips.show` instead of
  `hideHeader`, `drawLegend` and `displayTooltips`.
- Behavior: `cache.enabled` and `retry.enabled` instead of `noCache` and
  `enableRetry`.
- Bonus: new options nest cleanly (`header.search.show` instead of
  `hideHeaderSearch`).

**Other tips:**

- Borrow an existing vocabulary if one fits (e.g., grammar of graphics like
  [Vega-Lite](https://vega.github.io/vega-lite/) or
  [ggplot2](https://ggplot2.tidyverse.org), or query languages for filters).
- Skip the rewrite if your config is small. Fixing the names might be enough.
- You don't have to nest anything. Nested settings need rules for how they merge
  with the defaults, and flat dotted keys avoid some of that (VS Code uses keys
  like `editor.minimap.enabled`).
- Coding agents shift the math: flat keys are easier to type by hand, but
  consistency matters more when an agent writes the config.

**Prompt to audit your own config:**

<blockquote class="prompt">
List every boolean in our configuration. For each one, tell me if it is really
one choice out of a few, a filter, a field in the data, several settings at
once, or just on or off. Suggest a new name for each, and point out where the
names are inconsistent. Don't change any code yet.
</blockquote>

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes_
