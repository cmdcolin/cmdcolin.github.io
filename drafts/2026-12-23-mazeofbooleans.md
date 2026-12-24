---
title: Escape the maze of booleans
date: 2026-12-23
---

**TL;DR:** it's easy to add one more boolean every time you want a new option,
and after a few years your settings are a maze. To get out of it:

- Name the thing, and give it a `show`, instead of having a mix of `hideThis`
  and `showThat`
- Look for booleans that are really something else, like a filter or a color
  scale, and make them that
- Translate the old settings automatically, so you don't break everyone

My example is [JBrowse](https://jbrowse.org), a genome browser I work on. It
draws a lot of kinds of data, and each kind had its own pile of options. What
got us out was the grammar of graphics, where you describe a plot by saying
which field in your data sets the position, the color and so on. I wrote about
how that came about in [my post on steering Claude](/posts/2026-12-21-steering)

## Name the thing, and give it a `show`

Every boolean gets named on the spot, so you end up with a `hideXylophone` next
to a `showZebra`. Then you have to remember which things are 'hide' and which
are 'show', and `hideXylophone: false` is a double negative

JBrowse v4 really had this. It had hide, show, draw and display. In v5, each
thing you can see on a track has a name, and you turn it on and off with `show`:

| v4                                  | v5                                          |
| ----------------------------------- | ------------------------------------------- |
| `hideMismatches: true`              | `pileup.mismatches.show: false`             |
| `showSoftClipping: true`            | `pileup.softclips.show: true`               |
| `drawProperPairs: false`            | `readConnections.ordinaryPairs.show: false` |
| `displayDirectionalChevrons: false` | `chevrons.show: false`                      |

It can be more verbose, but it is systematic. It also gives you a place to put
the next option. `pileup.mismatches` can have a `show` and an opacity, where
before you would have added another boolean with 'mismatch' somewhere in the
name

## Some booleans are really filters

These are three settings from v4, on three different displays of the same
sequencing reads, each with its own name and its own code:

```
drawInter: false        // read arcs: hide links to other chromosomes
drawSingletons: false   // read cloud: hide reads with no mate
minArcScore: 5          // coverage: hide splice arcs with under 5 reads
```

They all say which records you want to see. In v5, they are entries in one list:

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

## Some booleans are really a field in your data

v4 had `mismatchAlpha: true`, which faded out the low quality mismatches. What
it really says is that the opacity comes from the base quality, so in v5 you say
that:

```json
{
  "pileup": {
    "mismatches": {
      "encoding": { "opacity": { "field": "baseQuality" } }
    }
  }
}
```

This is the part that comes straight from the grammar of graphics. Color works
the same way, e.g. `"color": { "field": "strand" }`, and you don't need a
`colorByStrand` boolean

## Some booleans are really several settings

v4 had `drawCloud: true`, which switched the reads to a 'read cloud' plot. In
v5, that one boolean turns into four settings:

```json
{
  "unit": "read",
  "pileup": { "show": false },
  "readConnections": { "show": true, "mark": "rule" }
}
```

It's longer, but now you can change one of those and keep the others

## The grammar covers more than drawing

The same small set of words covers which records you see (`filter`), what order
they go in (`sort`), how they are split into groups (`facet`), and what it says
when you hover over one (`tooltip`). The menus, the config file and the share
links all read and write the same objects, and so does the code that hands our
data to R

## Translate the old settings, and keep the simple things short

You can often translate the old settings into the new ones automatically.
JBrowse v5 opens a v4 config as is, and rewrites the old names while it loads.
It's a bit lossy, since some old settings have no equivalent and get dropped

Simple things can also stay short, and unpack into the full version when you
need more. `"color": "strand"` is short for `"color": { "field": "strand" }`,
and then you can add a scale or a legend to that

## A systematic design helps agents too

Agents can add booleans very fast, so the maze can grow faster than it used to.
A systematic design helps in a few ways:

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

## We still have some of the maze left

The test only looks at tracks. While helping me with this post, Claude noticed
that our main view still has a `hideHeader` next to a `showCenterLine`, and
another view has a `showHeader`

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes and the JBrowse code_
