---
title: A data analysis of 'Code was never the hard part'
date: 2026-11-20
---

A common refrain in debates about AI and programming jobs is "code was never the
hard part". I had Claude check how often this is said on reddit, Hacker News and
lobste.rs, and what people say the hard part is

## The phrase took off in 2025 and 2026

![Hacker News comments using the phrase, per million posts and comments, by quarter, with the insult thread labelled](/media/codewasneverthehardpart_hn_growth.png)

- The wording is old, showing up on Hacker News as early as
  [2013](https://news.ycombinator.com/item?id=5522990)
- It was rare for years, then took off in 2025 and again in 2026, even leaving
  out the one big thread arguing about it
- Posts and threads about it:
  - [Generating code was never the hard part](https://nick.scialli.me/blog/generating-code-was-never-the-hard-part/),
    a blog post (2024)
  - ["Code was never the hard part" is an insult to all programmers](https://news.ycombinator.com/item?id=49222189),
    the HN discussion of a blog post, and the big thread above (2026)
  - [Why does everyone say writing code was not the hard part?](https://redd.it/1xnk3av),
    a reddit question (2026)

## "Typing" and "coding" versions of the phrase

![Hacker News comments per million posts and comments, by year, 'hard part' vs 'bottleneck' wording, excluding the insult thread](/media/codewasneverthehardpart_wording.png)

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

![What reddit and Hacker News commenters say the hard part is, if not the code, as a share of comments on each site](/media/codewasneverthehardpart_bar.png)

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
  capped sample, hand-checked for false matches, so not charted over time
- Hacker News: Algolia exact phrase search for 18 variants, normalized by total
  posts and comments. Comments since 2024 were hand-checked for the hard part
  chart
- lobste.rs: site search, too few hits to chart
- The two sites were tallied separately, and HN comments tend to name more
  things, so the order of the bars means more than the gaps between sites

_First drafted on November 20, 2026. I started this by hand a little, but it is
mostly written by Claude, which also collected the comments and made the charts_
