---
title: Escape the maze of booleans
date: 2026-12-23
---

**TL;DR:** before you add another boolean to your program's configuration, check
if it is really something else, and if someone has already worked out a language
for that kind of problem. A lot of booleans are really:

- One choice out of a few
- A filter
- A field in your data
- Several settings at once

If it really is just on or off, name the thing and give it a `show` or an
`enabled`, instead of having a mix of `hideThis` and `showThat`

It's easy to add one more boolean every time someone wants a new option. Each
one gets named on the spot, so you end up with a `hideXylophone` next to a
`showZebra`, and after a few years your configuration is a maze

My example is [JBrowse](https://jbrowse.org), a genome browser I work on. You
don't need to know any genomics for this. A 'read' is a short piece of DNA from
a sequencing machine, and one of the things JBrowse does is draw big piles of
them. Each kind of data is drawn on its own track, and each track has settings,
some from a config file and some from a menu. v4 is the old version with the
maze. For v5, we redesigned the settings around the grammar of graphics, which
is a way of describing plots that ggplot2 uses. v5 is still a release candidate,
so most of our users haven't tried it yet

## Some booleans are really one choice

JBrowse v4 had `useGenomicPositions: true` on one kind of track. The name
doesn't tell you what you get when it's false, which was to draw everything in
columns of equal width. In v5 it is `variantLayout`, and you pick `"genomic"` or
`"columns"`

It also had `fitToHeight: true`, which is now `heightMode: "fit"` or `"fixed"`.
Other tracks have a third one, `"grow"`. With booleans, that would have been
another boolean, and then you'd have to work out what happens if both are on

This only works if you can't want two of them at once. We had a `displayMode`
that was `"normal"`, `"compact"`, `"superCompact"` or `"collapsed"`, and we
split it up this month, because you might want it collapsed and compact

## Some booleans are really filters

These are three settings from v4. They were on three different ways of drawing
the same reads, each with its own name and its own code:

```
drawInter: false        // read arcs: hide links to other chromosomes
drawSingletons: false   // read cloud: hide reads with no mate
minArcScore: 5          // coverage: hide splice arcs with under 5 reads
```

The last one is a number, but all three are doing the same job, which is to say
which records you want to see. In v5, they are entries in one list:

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

It isn't always obvious what is a filter. `drawProperPairs` was right next to
`drawSingletons` in v4, but it became a `show` in v5, because it only hides
those reads in one part of the track. A filter would have removed them from the
other parts too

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

v4 already did some of this for color, but not for other things. It had
`mismatchAlpha: true`, which faded out the low quality mismatches (a mismatch is
where a read differs from the reference genome). How much it faded them was hard
coded. In v5, the opacity comes from a field too, and you can change the
numbers:

```json
{
  "pileup": {
    "mismatches": {
      "encoding": {
        "opacity": {
          "field": "baseQuality",
          "scale": { "domainMin": 0, "domainMax": 30, "range": [0.2, 1] }
        }
      }
    }
  }
}
```

`baseQuality` is the only field that works there right now, so this one is less
general than it looks

## Some booleans are really several settings

v4 had `drawCloud: true`, which switched the reads to a 'read cloud' plot. In
v5, that is three settings:

```json
{
  "pileup": { "show": false },
  "readConnections": { "show": true, "mark": "rule" }
}
```

There's nothing wrong with having a shortcut for this, and we still have one
menu item for it. The problem is when the shortcut is all you have, and you
can't change one of the parts. A `--production` flag on a command line tool can
have the same problem

## For the rest, name the thing and give it a `show`

Some things really are just on or off, and a boolean is fine for those. Then the
problem is just the names. With `hideXylophone` and `showZebra` you have to
remember which things are 'hide' and which are 'show', and
`hideXylophone: false` is a double negative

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
It's a bit lossy, since some old settings have no equivalent and get dropped,
like `hideSmallIndels`

Simple things can also stay short, and unpack into the full version when you
need more. `"color": "strand"` is short for `"color": { "field": "strand" }`,
and then you can add a scale or a legend to that

## A systematic design helps agents too

Coding agents can add booleans a lot faster than we can, but a systematic design
helps them in a couple of ways:

- **There is less to learn.** If an agent knows how to color reads by a field,
  it knows how to color genes by one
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

You can borrow the words without building the whole engine. Each kind of track
in JBrowse still has its own drawing code, and what they share is how you
describe what you want. We measured a generic version of one step, stacking the
reads into rows, and it was about 4 times slower than the code we already had

It doesn't have to be about graphics. For example, if a lot of your options are
about which records you get, look at how query languages do filters. But if your
options are mostly things like timeouts and file paths, there might not be a
language for that, and then it's just the naming and the 'one choice' parts that
will help you

## Arguments against doing this

- **It's harder to override.** With separate booleans, you can change one and
  leave the others alone. With lists and nested objects, you need rules for
  combining them. When we first did the filter list, writing your own filter
  threw away all of the default ones without telling you. Nested objects have a
  similar problem:

```js
{ hideHeader: true, ...options }         // options can't turn it on by accident
{ header: { show: false }, ...options }  // any 'header' in options replaces it
```

- **It looks more general than it is.** You can color reads by `strand`, but to
  filter on it you have to write `flags.REVERSE`. Not every test works on every
  field either, so you need good error messages for the ones that don't
- **It's harder for simple things.** If you just want to hide the mismatches,
  `hideMismatches: true` is easier to guess and to type than
  `pileup.mismatches.show: false`
- **It's more code in some places.** We have a validator, code that rewrites the
  old names, and a test for the spellings, and we have to keep all of that
  working
- **Other people have to change too.** We translate old configs, but we can't
  translate a plugin that reads a setting by its old name
- **It's a lot of work.** For JBrowse it took more than a month of upgrading one
  part after another, and we aren't done. While helping me with this post,
  Claude noticed that our main view still has a `hideHeader` next to a
  `showCenterLine`
- **You might not need it.** If you only have a few options, fixing the names
  might be all you need, or you can leave them alone

I still think it's better, maybe even if the code is more complex. You can
express a lot more with it, and the configuration is one cohesive design, where
before it was whatever had grown there over the years. But I'm open to critique
on this

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes and the JBrowse code_
