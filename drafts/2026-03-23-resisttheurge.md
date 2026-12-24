---
title: Write the shitty first draft before letting an LLM write it for you
date: 2026-03-23
---

**TL;DR:** if an LLM writes your first draft, it won't have your voice, or even
your angle, and I couldn't fix that afterwards with probably thousands of
dollars worth of tokens. Write the shitty first draft yourself, and then have
the LLM check it

Preface: I have many opinions that are pretty inconsistent (read: I am a
hypocrite), so take this post with a nice salty snack

## Intro

This post is in response to me writing with an LLM. I did this, and it was not
the right approach. The clearest example is the paper I tried to write with
Claude, which I get into in the next section.

I have done more LLM writing since then, so I'm not going to tell you to never
do it. But I do have a mantra now, and it's the title of this post

Most everyone is now aware that the internet is being flooded with LLM generated
text. The average quality of such text is quite low, and it tends to evoke an
uncanny valley experience.

However, there are legitimate qualities of LLMs. They are extremely powerful,
they are quite clever, and they are just getting smarter.

## Claude wrote the first draft of my paper, and we couldn't fix it

We tried a 100% LLM written draft first, just to brainstorm, and it was just so
bad. It was simply not the voice we would use at all, and it wasn't even the
ANGLE we were trying to write about. When I gave it samples of my own writing
afterwards, it couldn't fix it.

- It got fixated on a word count that I suggested early on
- The paragraphs were impossible to understand without reading the previous one

So I wrote it myself, but then I went and edited it with Claude, and probably
wasted thousands of dollars worth of API tokens doing it. It's astounding how
flawed the edits were, to the point of being almost pointless. I went back
through my logs, and from August to December there were:

- about 3,200 prompts from me, over 338 sessions (some of this was for figures
  and benchmarks)
- 1,063 commits
- about 24,000 lines added to the paper and 23,000 lines deleted from it, for a
  file that is 769 lines long

Some of my prompts from those logs:

> this text sounds extremely robotic just fyi

> the earlier restructure yesterday used tons of terrible salmesman-y language i
> had to revert nearly 100% of it

> I keep saying not to use this exact sentence and it keeps being reintroduced

We even wrote whole guides to try to fix the writing: a checklist of AI writing
tropes (https://github.com/cmdcolin/claudish) and a scientific writing guide
(https://github.com/cmdcolin/scientific-paper-craft). Still not good

What I had to do was go sit outside in the yard, amongst a pile of fall leaves,
and edit it with pen and paper

## Problems with AI generated text: it sounds too confident, even when it is wrong

The text that AI posts is very authoritative. That tends to be a good thing. But
AI is trained to be this way.

Likely, during RLHF
(https://en.wikipedia.org/wiki/Reinforcement_learning_from_human_feedback) and
other factors of their training, they are rewarded for making confident
statements.

LLM chatbots and agents also have system prompts that say things like "Act as a
world-class senior frontend React engineer with deep expertise".

If you have never read system prompts before (or similarly, SKILL.md files) it
can be really silly. They often sound so full of themselves.

But, the thing is, it gets results.

- The text is less wishy washy
- The LLM doesn't ask too many questions
- The text is often very readable

## Problems with human generated text: frequently not comprehensive enough

The text that AI posts is also very comprehensive, summarizing all the changes
made for a PR

But there is, I guarantee it, a distinctly non-human aspect to the way they
write. It is just not quite there

And, particularly if you are doing what I want you to do with AI (Be ambitious,
do extremely complex tasks, don't just go on doing business as usual now that we
have AI superpowers) you will not gain a complete understanding of what you are
saying. If you are just making a run of the mill post, maybe you can say it is
fine. I don't really care. But I am speaking specifically when you are proposing
big impactful things.

## People should be open about using an LLM

I have also seen posts often say (if 'accused' of using LLM) that they are just
using LLM because they are a non-english speaker to "translate it from their
mother tongue". However, these usages are clearly not for mere 'translation' and
it is used for wholesale text generation, which I am not ok with. Sorry if that
sounds insensitive.

I have also seen many posts where people deny up and down that they are using
LLM. This is annoying to me because I think we should come from a place where we
are more open about our AI usage.

## Write the shitty first draft yourself

My mantra at least is that you have to write the 'shitty first draft' before
letting an LLM write it for you. The term isn't mine, it's from Anne Lamott's
book Bird by Bird

With my paper I did this backwards. If you write the shitty first draft, then at
least the voice and the angle came from you

_First drafted in March 2026. I wrote the original by hand. In December, Claude
helped edit it, and went through my logs and wrote up the paper story from what
I told it_
