---
title: Escape the maze of booleans
date: 2026-12-23
---

**TL;DR:** configuration tends to grow organically. Someone wants a new option,
so a boolean gets added, and each one makes sense on its own. After a few years
there are a lot of them, added by different people in different styles, and the
system is awkward and inconsistent:

- `hideXylophone` sits next to `showZebra`
- Some booleans only matter when another one is on, and some contradict each
  other
- Little groups of settings have formed, each with its own conventions, like
  `enableRetry` in one place and `noCache` in another

A lot of these booleans turn out to be something else: one choice out of a few,
a filter, a field in the data, or several settings at once. The ones that really
are just on or off are easier to follow when they all have the same style of
name

## Some booleans are really one choice

An app starts with a `darkMode` boolean. Then someone needs a high contrast
theme, so there is a `highContrast` boolean too, and now you have to work out
what happens if both are on

As one choice, it is `theme`, and you pick `"light"`, `"dark"` or
`"highContrast"`

Some things that help when naming the choices:

- **Name the setting after what you are choosing, and not after one of the
  answers.** There is no room in `darkMode` for a third theme, but `theme` has
  room
- **If people will turn it off and on again, keep the on/off separate.** Say
  `labels` can be `"none"`, `"below"` or `"overlay"`. Changing `"overlay"` to
  `"none"` hides the labels, but now nothing remembers that you had picked
  `"overlay"`. With `labels.show` and `labels.placement`, you can hide them and
  bring them back the same way. If nobody needs that, `"none"` is fine
- **Keep it as two settings if people want two of the options at once.** Bold
  and italic are not one choice

## Some booleans are really filters

Filters tend to get added one at a time, each with its own name and its own
code:

```
hideArchived: true     // hide old items
showDrafts: false      // hide unfinished items
minPriority: 3         // hide items with a priority under 3
```

The last one is a number, but all three say which items you want to see. They
can be entries in one list:

```json
{
  "filter": [
    { "field": "archived", "equal": false },
    { "field": "draft", "equal": false },
    { "field": "priority", "gte": 3 }
  ]
}
```

## Some booleans are really a field in your data

A chart gets a `colorByStatus`, and then a `colorByPriority`, and so on. But
they are all saying that the color comes from a field in the data, so you can
just name the field:

```json
{
  "color": { "field": "status" }
}
```

You can also allow a short version, `"color": "status"`, and turn it into the
full version when you want to add a scale or a legend

## Some booleans are really several settings

A `compactMode: true` might hide the sidebar, shrink the text and tighten the
rows, all at once. Written out, it is three settings:

```json
{
  "sidebar": { "show": false },
  "text": { "size": "small" },
  "rows": { "spacing": "tight" }
}
```

It's fine to have a shortcut for this. The problem is when the shortcut is all
you have, and you can't change one of the parts

## For plain on/off settings, name the thing and give it a `show`

Some things really are just on or off, and a boolean is fine for those. Then the
problem is just the names. When one screen has a `hideHeader` and another has a
`showHeader`, you have to remember which is which, and `hideHeader: false` is a
double negative

If the things on the screen have names, you can turn them all on and off the
same way:

| Before                   | After                  |
| ------------------------ | ---------------------- |
| `hideHeader: true`       | `header.show: false`   |
| `showGridLines: true`    | `gridLines.show: true` |
| `drawLegend: false`      | `legend.show: false`   |
| `displayTooltips: false` | `tooltips.show: false` |

Naming the things also gives you a place to put the next option. The header can
have a `search` inside of it with its own `show`, instead of a second boolean
named `hideHeaderSearch`

For things that aren't on the screen, `enabled` works the same way. If a program
has a `noCache` and an `enableRetry`, those could be `cache.enabled` and
`retry.enabled`

## Look for a language that already exists

Someone may have already worked out the words for your kind of problem. For
plots, that is the grammar of graphics, where you say which field in your data
sets the position, the color and so on.
[Vega-Lite](https://vega.github.io/vega-lite/) and
[ggplot2](https://ggplot2.tidyverse.org) both work this way

You can borrow the words without building the whole engine

If your options are mostly about which records you get, look at how query
languages do filters. If they are mostly timeouts and file paths, there might
not be a language for that, and then it's just the naming that will help you

## Arguments against doing this

- **You might not need it.** If you only have a few options, fixing the names
  might be enough, or you can leave them alone
- **Flat settings are easier for simple things.** `hideHeader: true` is easy to
  guess, type and search for. VS Code has something in between, with keys like
  `editor.minimap.enabled`, which are flat but still say what they belong to
- **Lists and nested objects are harder to override.** You need rules for how
  they combine with the defaults. For example, if someone writes their own
  filter, it could replace all of the default ones, or only the ones for the
  same field
- **It's a lot of work, and other people have to change too.** We did this for
  [JBrowse](https://jbrowse.org), a genome browser I work on, and it took more
  than a month. The new version rewrites the old names when it opens an old
  config, but a few old settings had no equivalent, and we can't rewrite other
  people's plugins

I still think it's better. You can express a lot more with it, and the
configuration is one cohesive design instead of whatever has grown there over
the years

Coding agents might change the equation too. The best thing about flat settings
is that they're easy to write by hand, but if an agent is writing them, maybe
being consistent matters more

## Try it on your own settings

<blockquote class="prompt">
List every boolean in our configuration. For each one, tell me if it is really
one choice out of a few, a filter, a field in the data, several settings at
once, or just on or off. Suggest a new name for each, and point out where the
names are inconsistent. Don't change any code yet
</blockquote>

I'm open to critique on all of this

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes_
