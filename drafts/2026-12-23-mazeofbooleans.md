---
title: Escape the maze of booleans
date: 2026-12-23
---

**TL;DR:** before you add another boolean, check if it is really something else,
and if someone has already worked out a language for that kind of problem. This
goes for any kind of program. A lot of booleans are really:

- One choice, like a `status`
- A filter
- A field in your data
- Several settings at once

If it really is just on or off, name the thing and give it a `show` or an
`enabled`, instead of having a mix of `hideThis` and `showThat`

It's easy to add one more boolean every time you want a new option. Each one
gets named on the spot, so you end up with a `hideXylophone` next to a
`showZebra`, and after a few years your settings are a maze

My big example is [JBrowse](https://jbrowse.org), a genome browser I work on.
You don't need to know any genomics for this. A 'read' is a short piece of DNA
from a sequencing machine, and one of the things JBrowse does is draw big piles
of them. Each kind of data is drawn on its own track

## Some booleans are really one choice

You might have seen this one in a web app:

```js
const [isLoading, setIsLoading] = useState(false)
const [isError, setIsError] = useState(false)
const [isSuccess, setIsSuccess] = useState(false)
```

Nothing stops this from being loading and failed at the same time, and every new
boolean doubles the number of combinations. It's easier as one `status` that is
`'loading'`, `'error'` or `'success'`

## Some booleans are really filters

These are three settings from JBrowse v4. They were on three different ways of
drawing the same reads, each with its own name and its own code:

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

An API can end up in the same place, with
`?includeArchived=true&hideDrafts=true` when what you want is a filter on
`status`

## Some booleans are really a field in your data

v4 had `mismatchAlpha: true`. A mismatch is where a read differs from the
reference genome, and this faded out the low quality ones. What it really says
is that the opacity comes from the base quality, so in v5 you say that:

```json
{
  "pileup": {
    "mismatches": {
      "encoding": { "opacity": { "field": "baseQuality" } }
    }
  }
}
```

Color works the same way, e.g. `"color": { "field": "strand" }`, and you don't
need a `colorByStrand` boolean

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

It's longer, but now you can change one of those and keep the others. A
`--production` flag on a command line tool can have the same problem, if it
turns on a bunch of things that you can't change one at a time

## For the rest, name the thing and give it a `show`

Some things really are just on or off, and a boolean is fine for those. The
problem is the names. With `hideXylophone` and `showZebra` you have to remember
which things are 'hide' and which are 'show', and `hideXylophone: false` is a
double negative

JBrowse v4 had hide, show, draw and display. In v5, each thing you can see on a
track has a name, and you turn it on and off with `show`:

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

Outside of drawing, `enabled` works the same way. `noCache` and `enableRetry`
can be `cache.enabled` and `retry.enabled`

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

## Look for a language that already exists

We didn't come up with the v5 design from nothing. It comes from the grammar of
graphics, where you describe a plot by saying which field in your data sets the
position, the color and so on. ggplot2 and Vega-Lite had already worked that
out, and we mostly use Vega-Lite's words. I wrote about how that came about in
[my post on steering Claude](/posts/2026-12-21-steering)

Other kinds of problems have languages too:

| If your booleans are about | e.g.                            | Look at                    |
| -------------------------- | ------------------------------- | -------------------------- |
| How something is drawn     | `colorByStrand`                 | A grammar of graphics      |
| Which records you get      | `includeArchived`, `hideDrafts` | A query or filter language |
| What state you are in      | `isLoading`, `isError`          | A state machine            |
| Who can do what            | `isAdmin`, `canEdit`            | Roles and policies         |

If there isn't one for your problem, you can still fix the names, but you'd have
to invent the rest yourself, and that is a lot harder

It's a lot of work even when there is one. For JBrowse it took more than a month
of upgrading one part after another, and we aren't done. While helping me with
this post, Claude noticed that our main view still has a `hideHeader` next to a
`showCenterLine`. If you only have a few options, fixing the names might be all
you need

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes and the JBrowse code_
