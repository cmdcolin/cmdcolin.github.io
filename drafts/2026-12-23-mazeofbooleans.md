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
them (the `pileup` in the settings below). Each kind of data is drawn on its own
track, and each track has settings, some from a config file and some from a
menu. v4 is the old version with the maze. For v5, we redesigned the settings
around the grammar of graphics, where you describe a plot by saying which field
in your data sets the position, the color and so on. v5 is still a release
candidate, so most of our users haven't tried it yet

## Some booleans are really one choice

JBrowse v4 had `useGenomicPositions: true` on one kind of track. The name
doesn't tell you what you get when it's false, which was to draw everything in
columns of equal width. In v5 it is `variantLayout`, and you pick `"genomic"` or
`"columns"`

It also had `fitToHeight: true`, which is now `heightMode: "fit"` or `"fixed"`.
Other tracks can also use `"grow"`. With booleans, you'd need a `growToHeight`
too, and then you'd have to work out what happens if both are on

### When to switch from a boolean to a choice

- **When nobody can tell what `false` does.** `useGenomicPositions` only ever
  had two options, but both of them needed a name
- **When a third option shows up.** Don't add a second boolean next to the first
  one

Otherwise you can leave it as a boolean and wait. It's easy to translate later,
because `true` and `false` each turn into one of the names. For `fitToHeight`,
that is one line of code. If you have a big release coming, like our v5, that's
a good time to go through all of them at once

### How to name the choices

- **Name the setting after what you are choosing, and not after one of the
  answers.** `fitToHeight` is an answer, and there is no room in that name for
  `"grow"`. `heightMode` has room
- **Name each option after what you get.** `"genomic"` and `"columns"` both tell
  you something. A name like `"normal"` or `"default"` doesn't, and we still
  have a `"normal"` in one of ours
- **Don't make 'off' one of the options.** v4 had a `subfeatureLabels` that was
  `"none"`, `"below"` or `"overlay"`. That is two questions, which are if you
  want labels, and where they go. In v5 it is a `show` and a `placement`, so
  turning the labels off doesn't lose where you had them
- **Check that nobody wants two of them at once.** While we were building v5, we
  had a `displayMode` where `"compact"` and `"collapsed"` were two of the
  options. We split it into a `compactness` and a `collapsed` this month,
  because you might want both
- **Use the same words everywhere.** If another track needs the same choice, it
  should have the same name, and the same names for any options they share

## Some booleans are really filters

These are three settings from v4. They were on three different ways of drawing
the same reads, each with its own name and its own code:

```
drawInter: false        // read arcs: hide links to other chromosomes
drawSingletons: false   // read cloud: hide reads with no mate
minArcScore: 5          // coverage: hide splice arcs with under 5 reads
```

The last one is a number, but all three are doing the same job, which is to say
which records you want to see. In v5, you write about the same thing as entries
in one list:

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
`drawSingletons` in v4, and it hid the ordinary pairs of reads, so that you
could see the unusual ones. In v5, that setting only hides the lines joining
those pairs, and the reads stay, so it is a `show` and not a filter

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

Simple things can stay short, and unpack into the full version when you need
more. In the example above, you can also write `"color": "strand"` inside of
`encoding`, and later turn it into the full version to add a scale or a legend

v4 already did some of this for color, but not for other things. It had
`mismatchAlpha: true`, which faded out the low quality mismatches (a mismatch is
where a read differs from the reference genome), and how much it faded them was
hard coded. In v5 you write `"opacity": { "field": "baseQuality" }`, and you can
add a `scale` to change the numbers. `baseQuality` is the only field that works
there right now, so this one is less general than it looks

## Some booleans are really several settings

v4 had `drawCloud: true`, which switched the reads to a 'read cloud' plot. In
v5, you get about the same plot from three settings (a `rule` is just a line):

```json
{
  "pileup": { "show": false },
  "readConnections": { "show": true, "mark": "rule" }
}
```

There's nothing wrong with having a shortcut for this, and the menu still has a
'Read cloud' item. The problem is when the shortcut is all you have, and you
can't change one of the parts. A `--production` flag on a command line tool can
have the same problem

## For the rest, name the thing and give it a `show`

Some things really are just on or off, and a boolean is fine for those. Then the
problem is just the names. With `hideXylophone` and `showZebra` you have to
remember which things are 'hide' and which are 'show', and
`hideXylophone: false` is a double negative

JBrowse v4 had hide, show, draw and display. In v5, the things we draw have
names, and you turn them on and off with `show`:

| v4                                  | v5                              |
| ----------------------------------- | ------------------------------- |
| `hideMismatches: true`              | `pileup.mismatches.show: false` |
| `showSoftClipping: true`            | `pileup.softclips.show: true`   |
| `drawCigar: false`                  | `indels.show: false`            |
| `displayDirectionalChevrons: false` | `chevrons.show: false`          |

The first one isn't an exact match, since the v5 one also hides the insertions
and deletions

It can be more verbose, but it is systematic. It also gives you a place to put
the next option. `pileup.mismatches` can have a `show` and an opacity, where
before you would have added another boolean with 'mismatch' somewhere in the
name

Outside of drawing, `enabled` works the same way. If a program has a `noCache`
and an `enableRetry`, those could be `cache.enabled` and `retry.enabled`

## How to tell which kind you have

| Ask this                                                          | If yes, it's probably                   |
| ----------------------------------------------------------------- | --------------------------------------- |
| Is it one answer out of a few, where you can only have one?       | A choice                                |
| Does it pick which records you get, everywhere they are used?     | A filter                                |
| Is there a column of your data in the name, like `colorByStrand`? | A field                                 |
| Does it change several things that you could want separately?     | Several settings, maybe with a shortcut |
| Is it none of those, and just on or off?                          | A `show` or an `enabled`                |

Some of them are judgment calls, like `drawProperPairs`. If you can't tell, a
boolean with a good name is fine until you know more

## Look for a language that already exists

We didn't come up with the v5 design from nothing. These are where the
inspiration came from:

- [Vega-Lite](https://vega.github.io/vega-lite/), where you write a plot as
  JSON. We mostly use its words
- [GenomeSpy](https://genomespy.app) and [Gosling](https://gosling-lang.org),
  which are grammars like this made for genomics
- [ggplot2](https://ggplot2.tidyverse.org), which does this in R
- The Grammar of Graphics, the book by Leland Wilkinson that the idea comes
  from, though I haven't read it

I wrote about how it came about in JBrowse in
[my post on steering Claude](/posts/2026-12-21-steering)

You can borrow the words without building the whole engine. Each kind of track
in JBrowse still has its own drawing code, and what they share is how you
describe what you want. We measured a generic version of one step, stacking the
reads into rows, and it was about 4 times slower than the code we already had,
mostly from making an object for every read

It doesn't have to be about graphics. For example, if a lot of your options are
about which records you get, look at how query languages do filters. But if your
options are mostly things like timeouts and file paths, there might not be a
language for that, and then it's just the naming and the 'one choice' parts that
will help you

## Arguments against doing this

- **It's harder to override.** With separate booleans, you can change one and
  leave the others alone. With lists and nested objects, you need rules for
  combining them. When we first did the filter list, writing your own filter
  threw away all of the default ones without telling you, so now it only
  replaces the defaults for the fields you wrote. Nested objects have a similar
  problem:

```js
// only a hideHeader in options can change this
{ hideHeader: true, ...options }

// if options has a header with just an overview in it, the header is shown
{ header: { show: false }, ...options }
```

- **It looks more general than it is.** You can color reads by `strand`, but to
  filter on it you have to write `flags.REVERSE`. Not every comparison works on
  every field either, so you need good error messages for the ones that don't
- **A lot of people like flat settings.** I think most programs don't go this
  far, and a flat list of keys is easy to write and easy to search for. It often
  isn't very clear what the keys do though, or which ones go together. VS Code
  has something in between, with keys like `editor.minimap.enabled`, which are
  flat but still say what they belong to
- **It's harder for simple things.** If you just want to hide the mismatches,
  `hideMismatches: true` is easier to guess and to type than
  `pileup.mismatches.show: false`
- **It's more code in some places.** We have a validator, and a test that fails
  if the same setting takes different options on two kinds of track and nobody
  wrote down why, and we have to keep all of that working
- **Other people have to change too.** JBrowse v5 opens a v4 config without you
  having to edit it, and rewrites the old names while it loads. But some old
  settings have no equivalent and get dropped, like `hideSmallIndels`, and we
  can't rewrite a plugin that reads a setting by its old name
- **It's a lot of work.** For JBrowse it took more than a month of upgrading one
  part after another, and we aren't done. Our main view still has a `hideHeader`
  next to a `showCenterLine`
- **You might not need it.** If you only have a few options, fixing the names
  might be all you need, or you can leave them alone

I still think it's better, maybe even if the code is more complex. You can
express a lot more with it, and the configuration is one cohesive design, where
before it was whatever had grown there over the years. The overriding problem is
real though, so work out how your defaults combine before you nest anything. And
the short forms, like `"color": "strand"`, help with the simple things.

Coding agents might change the equation too. The best thing about flat settings
is that they're easy to write by hand, but if an agent is writing them, maybe
being consistent matters more than being easy to write. If an agent knows how to
color reads by a field, it knows how to color genes by one, and if it guesses at
a name that doesn't exist, `jbrowse validate` rejects it and lists what is
allowed. You still have to read what it wrote, and I think being consistent
helps with that too

I'm open to critique on all of this

_First drafted on December 23, 2026. This is LLM aided writing, made with Claude
Code from my notes and the JBrowse code_
