---
title: A data analysis of 'Code was never the hard part'
date: 2026-12-23
---

![Hacker News comments saying code was never the hard part by half month, and what commenters say the hard part is](/media/codewasneverthehardpart.png)

A common refrain in debates about AI and programming jobs is "code was never the
hard part". I had Claude check how often this is said on reddit, Hacker News and
lobste.rs, and what people say the hard part is

## The phrase took off in 2025 and 2026

- The wording is old. On Hacker News, the "hard part" version shows up by
  [2013](https://news.ycombinator.com/item?id=5522990) and the "bottleneck"
  version by [2010](https://news.ycombinator.com/item?id=1415600)
- It was rare for years, then took off in 2025 and again in 2026. Even leaving
  out the one big thread arguing about it, Hacker News went from 4 comments in
  2024 to 41 in 2025 and 126 in 2026 through Nov 20
- Posts and threads about it:
  - [Generating code was never the hard part](https://nick.scialli.me/blog/generating-code-was-never-the-hard-part/)
  - ["Code was never the hard part" is an insult to all programmers](https://news.ycombinator.com/item?id=49222189)
  - [Why does everyone say writing code was not the hard part?](https://redd.it/1xnk3av)

## "Typing" and "coding" versions of the phrase

- "Typing was never the bottleneck" is specific and true, and lends the broader
  claim credibility
- "Coding was never the hard part" is broader, and uses "coding" to mean typing
- The "bottleneck" version caught on first, and both are common now
- People mix them up, and some point it out:
  - "The article is misunderstanding a phrase 'writing code isn't the hard
    part', conflating it with 'coding isn't the hard part'"
    ([reddit](https://reddit.com/comments/1vjqvtt/_/p2ne5gg))
  - "I always heard this as 'typing was never the hard part'"
    ([lobste.rs](https://lobste.rs/c/tt0kgp))

## What people say the hard part is

The phrase gets used from every side:

- AI skeptics: "the bottleneck has moved downstream"
  ([reddit](https://reddit.com/comments/1wzhdj4/_/peng3ip))
- AI enthusiasts: "Coding is just tedious work"
  ([reddit](https://reddit.com/comments/1pdid2j/_/nsaa5ea))
- By analogy: "mathematical notations is not the hard part of mathematics"
  ([reddit](https://reddit.com/comments/1vjqvtt/_/p2nfhq9))
- Against it: "Anytime someone says writing code isn't the hard part I know they
  never worked on anything remotely complex"
  ([reddit](https://reddit.com/comments/1xnk3av/_/19s4gz51bn8f8))

## My take

I don't have a strong prior here, but my guess before looking was that people
mean understanding people and the domain: what the user needs, what the
requirements really are, and the social side of building software. The tally
points that way. "Requirements / knowing what to build" is the most common named
answer on both sites. "People, product, leadership" ties it on Hacker News, at
roughly a fifth of comments each, but is much less common on reddit. No single
answer dominates. A quarter of the Hacker News comments don't say what the hard
part is, and about a fifth say the phrase is cope

That also matches what I found when I looked back through my own prompts to
Claude Code. The prompts that changed the outcome were mostly about what the
person at the screen needs to see and what the data really looks like, and
hardly ever about how to write the code. I'm not sure that means the code was
never the hard part, since an agent now writes most of mine. It might mean the
hard part was always something else and typing was just where the time went

## Data

- reddit: Arctic Shift archive, 5 programming subreddits, 2024 to Nov 2026. A
  capped sample, checked by Claude for false matches, so not charted over time
- Hacker News: Algolia exact phrase search for 18 variants. The site had 3.7 to
  4.6 million posts and comments every year since 2020, so the rise isn't from
  the site getting busier. Claude read each comment since 2024 to sort it into
  the hard part categories. Older ones weren't checked, so a few may be false
  matches
- The charts over time leave out 45 comments from
  [one thread](https://news.ycombinator.com/item?id=49222189) arguing about the
  phrase, since it hid the rest of the trend. The hard part tally includes them,
  and dropping them would move each category by 3 points at most
- lobste.rs: site search, too few hits to chart
- The two sites were tallied separately, and HN comments tend to name more
  things, so the order of the bars means more than the gaps between sites
- CSV files and the R script:
  [Hacker News comments](/data/codewasneverthehardpart/hn_comments.csv),
  [Hacker News totals](/data/codewasneverthehardpart/hn_totals.csv),
  [reddit counts](/data/codewasneverthehardpart/reddit_counts.csv),
  [plot.R](/data/codewasneverthehardpart/plot.R)

_First drafted on November 20, 2026. I started this by hand a little, but it is
mostly written by Claude, which also collected the comments and made the charts_
