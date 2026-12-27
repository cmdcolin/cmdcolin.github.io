---
title: A data analysis of 'Code was never the hard part'
date: 2026-12-23
---

A common refrain in debates about AI and programming jobs is "code was never the
hard part". I had Claude check how often this is said on reddit, Hacker News and
lobste.rs, and what people say the hard part is

## The phrase took off in 2025 and 2026

![Hacker News comments saying code was never the hard part, by half month](/media/codewasneverthehardpart-trend.png)

- The wording is old. On Hacker News, the "hard part" version shows up by
  [2013](https://news.ycombinator.com/item?id=5522990) and the "bottleneck"
  version by [2010](https://news.ycombinator.com/item?id=1415600)
- It was rare for years, then took off in 2025 and again in 2026. Even leaving
  out the one big thread arguing about it, Hacker News went from 4 to 13
  comments a year in 2020 to 2024, to 41 in 2025 and 125 in 2026 through Nov 20
- The 2025 jump was mostly the "bottleneck" version, with 28 comments vs 13 for
  "hard part". In 2026 both are common, with 70 and 55
- Posts and threads about it:
  - [Generating code was never the hard part](https://nick.scialli.me/blog/generating-code-was-never-the-hard-part/)
  - ["Code was never the hard part" is an insult to all programmers](https://news.ycombinator.com/item?id=49222189)
  - [Why does everyone say writing code was not the hard part?](https://redd.it/1xnk3av)

## "Code", "coding" and "typing" versions of the phrase

- Of the 215 Hacker News comments since 2024, 77 say "code", 70 say something
  like "writing code", 48 say "coding" and 16 say "typing"
- The "typing" ones are nearly all "typing was never the bottleneck"
- Are these all the same claim? Coding could include the design and debugging
  too, not just the typing
- Some people point out the difference:
  - "The article is misunderstanding a phrase 'writing code isn't the hard
    part', conflating it with 'coding isn't the hard part'"
    ([reddit](https://reddit.com/comments/1vjqvtt/_/p2ne5gg))
  - "I always heard this as 'typing was never the hard part'"
    ([lobste.rs](https://lobste.rs/c/tt0kgp))

## What people say the hard part is

![What Hacker News commenters say the hard part is](/media/codewasneverthehardpart-answers.png)

- The top answers are tied: knowing what to build, and people, product and
  leadership, with 45 comments each. Design and correctness aren't far behind
- Of the 215 comments, 123 name a hard part, 54 don't say, and 38 only say the
  phrase is cope
- The smaller reddit sample gives similar answers, but with 7 to 13 comments for
  each one, it's too small to rank them

The phrase gets used in different ways:

- AI skeptics: "LLMs still do a terrible job in many of my domains. writing the
  code was never the hard part"
  ([Hacker News](https://news.ycombinator.com/item?id=48634808))
- AI enthusiasts: "I've never learned so much and so fast as I do with LLMs
  [...] coding was never the hard part"
  ([Hacker News](https://news.ycombinator.com/item?id=46641105))
- By analogy: "mathematical notations is not the hard part of mathematics"
  ([reddit](https://reddit.com/comments/1vjqvtt/_/p2nfhq9))
- Against it: "Anytime someone says writing code isn't the hard part I know they
  never worked on anything remotely complex"
  ([reddit](https://reddit.com/comments/1xnk3av/_/19s4gz51bn8f8))

## Some say the hard part is reviewing

About 10 of the Hacker News comments talk about reviewing or checking the code.
Did AI make this the hard part, or was it always?

- It was always hard, and AI makes it harder: "The second step has always been
  hard and AI makes it a magnitude harder"
  ([Hacker News](https://news.ycombinator.com/item?id=47076871)), where the
  second step is understanding the thought process behind the code
- It's the hard part now: "writing code was the bottleneck which has been
  eliminated. The bottleneck is now design, review, and quality assessments"
  ([Hacker News](https://news.ycombinator.com/item?id=47761113))
- It used to be part of writing: "when you write it manually you are doing the
  review and sanity checking in real time"
  ([Hacker News](https://news.ycombinator.com/item?id=47284427))

## Data

- reddit: Arctic Shift archive, 5 programming subreddits, 2024 to Nov 2026. A
  capped sample, checked by Claude for false matches, so not charted over time
- Hacker News: Algolia exact phrase search for 18 variants. The site had 3.7 to
  4.6 million posts and comments every year since 2020, so the rise isn't from
  the site getting busier. Claude read each comment since 2024 to sort it into
  the hard part categories. Older ones weren't checked, so a few may be false
  matches
- The lines in the trend charts leave out 45 comments from
  [one thread](https://news.ycombinator.com/item?id=49222189) arguing about the
  phrase, since it hid the rest of the trend. The triangles show the count with
  it included, not drawn to scale. The other counts include them. Without that
  thread, "writing code" is the most common wording, since the thread's title
  says "code", and the order of the hard part answers stays the same
- lobste.rs: site search, too few hits to chart
- The wording counts depend on which 18 variants were searched for. Claude
  sorted them with a text match and then read through the matches
- CSV files and the R script:
  [Hacker News comments](/data/codewasneverthehardpart/hn_comments.csv),
  [Hacker News totals](/data/codewasneverthehardpart/hn_totals.csv),
  [reddit counts](/data/codewasneverthehardpart/reddit_counts.csv),
  [plot.R](/data/codewasneverthehardpart/plot.R)

_First drafted on November 20, 2026. I started this by hand a little, but it is
mostly written by Claude, which also collected the comments and made the charts_
