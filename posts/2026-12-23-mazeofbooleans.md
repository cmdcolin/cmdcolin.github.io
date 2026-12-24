---
title: Escape the maze of booleans
date: 2026-12-23
---

**TL;DR:** it's easy to add one more boolean every time someone wants a new
option, and after a few years your configuration is a maze. Before you add
another one, check if it is really something else:

- One choice out of a few
- A filter
- A field in your data
- Several settings at once

If it really is just on or off, name the thing and give it a `show` or an
`enabled`, instead of having a mix of `hideXylophone` and `showZebra`

My example is [JBrowse](https://jbrowse.org), a genome browser I work on. It
draws DNA data on tracks, and each track has settings. You don't need to know
any genomics for this. v4 is the old version with the maze, and we redesigned
the settings for v5, which is still a release candidate

## Some booleans are really one choice

JBrowse v4 had `useGenomicPositions: true`. The name doesn't tell you what you
get when it's false, which was to draw everything in columns of equal width. In
v5 it is `variantLayout`, and you pick `"genomic"` or `"columns"`

It also had `fitToHeight: true`, which is now `heightMode: "fit"` or `"fixed"`.
Other tracks can also use `"grow"`. With booleans, you'd need a `growToHeight`
too, and then you'd have to work out what happens if both are on

Some things that help when naming the choices:

- **Name the setting after what you are choosing, and not after one of the
  answers.** There is no room in `fitToHeight` for `"grow"`, but `heightMode`
  has room
- **Don't make 'off' one of the options.** v4 had a `subfeatureLabels` that was
  `"none"`, `"below"` or `"overlay"`. In v5 it is a `show` and a `placement`, so
  turning the labels off doesn't lose where you had them
- **Check that nobody wants two of the options at once.** If they do, it is two
  settings

## Some booleans are really filters

These three settings from v4 were on three different ways of drawing the same
DNA data, each with its own name and its own code:

```
drawInter: false        // hide links to other chromosomes
drawSingletons: false   // hide pieces of DNA with no partner
minArcScore: 5          // hide arcs with a score under 5
```

The last one is a number, but all three say which records you want to see. In
v5, they are entries in one list:

```json
{
  "filter": [
    { "field": "connection.interchrom", "equal": false },
    { "field": "alone", "equal": false },
    { "field": "junction.reads", "gte": 5 }
  ]
}
```

## Some booleans are really a field in your data

It's tempting to add a `colorByStrand`, and then a `colorByScore`, and so on.
But they are all saying that the color comes from a field in the data, so you
can just name the field:

```json
{
  "encoding": {
    "color": { "field": "strand" }
  }
}
```

You can also write the short version, `"color": "strand"`, and turn it into the
full version when you want to add a scale or a legend

## Some booleans are really several settings

v4 had `drawCloud: true`, which switched to a different kind of plot. In v5, you
get about the same plot from three settings (a `rule` is just a line):

```json
{
  "pileup": { "show": false },
  "readConnections": { "show": true, "mark": "rule" }
}
```

It's fine to have a shortcut for this, and our menu still has one. The problem
is when the shortcut is all you have, and you can't change one of the parts

## For the rest, name the thing and give it a `show`

Some things really are just on or off, and a boolean is fine for those. Then the
problem is just the names. In v4, one view had a `hideHeader`, and another view
had a `showHeader`. You have to remember which is which, and `hideHeader: false`
is a double negative

In v5, the things we draw have names, and you turn them on and off with `show`:

| v4                                  | v5                            |
| ----------------------------------- | ----------------------------- |
| `hideHeader: true`                  | `header.show: false`          |
| `showSoftClipping: true`            | `pileup.softclips.show: true` |
| `drawCigar: false`                  | `indels.show: false`          |
| `displayDirectionalChevrons: false` | `chevrons.show: false`        |

This also gives you a place to put the next option. The header can have an
`overview` inside of it with its own `show`, where v4 had a second boolean named
`hideHeaderOverview`

Outside of drawing, `enabled` works the same way. If a program has a `noCache`
and an `enableRetry`, those could be `cache.enabled` and `retry.enabled`

## Look for a language that already exists

Someone may have already worked out the words for your kind of problem. For
plots, that is the grammar of graphics, where you say which field in your data
sets the position, the color and so on. We mostly use the words from
[Vega-Lite](https://vega.github.io/vega-lite/), and also took inspiration from
[GenomeSpy](https://genomespy.app), [Gosling](https://gosling-lang.org) and
[ggplot2](https://ggplot2.tidyverse.org)

You can borrow the words without building the whole engine. Each kind of track
in JBrowse still has its own drawing code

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
  they combine with the defaults. When we first did the filter list, writing
  your own filter threw away all of the default ones without telling you. Now it
  only replaces the defaults for the fields you wrote
- **It's a lot of work, and other people have to change too.** It took us more
  than a month. JBrowse v5 rewrites the old names when it opens a v4 config, but
  a few old settings had no equivalent, and we can't rewrite other people's
  plugins

I still think it's better. You can express a lot more with it, and the
configuration is one cohesive design, where before it was whatever had grown
there over the years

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
Code from my notes and the JBrowse code_
