# My blog

Deployed on github pages, built with [pox](bin/pox), a small static site
generator made of Perl. No `node_modules`.

https://cmdcolin.github.io/

## dev

    ./bin/pox build       # build into _site
    ./bin/pox serve       # http://127.0.0.1:4000/
    ./bin/pox new "Title" # new post

`serve` opens your browser and rebuilds on every page request. `--no-open` and
`--no-watch` turn those off, `PORT=8080 ./bin/pox serve` picks another port, and
`DRAFTS=1 ./bin/pox serve` includes drafts.

Posts live in `posts/`, drafts in `drafts/`, pages in `pages/`, layouts in
`layouts/`, partials in `components/`. Markdown (`.md`) is rendered as is;
`.pox` files are JSX-style templates, compiled to Perl. A page's output name
comes from its name or its `permalink`, so `rss.pox` can write `/rss.xml`:

    {page.title}   {url("/about")}   <slot />   <Head />
    {page.date && (<time>{page.date}</time>)}
    {content.posts.slice(0, 8).map(post => (<li>{post.title}</li>))}

Syntax highlighting shells out to the `arborium` CLI, which must be on your
PATH:

    cargo install arborium-cli --version 2.18.1 --locked

Its output is cached in `~/.cache/pox`, so only new or changed code blocks run
it. Rendered pages are cached in `.cache`. Both are safe to delete.

## format

Formatting uses [oxfmt](https://oxc.rs) if it is installed (config in
`.oxfmtrc.json`). `oxfmt` formats in place, `oxfmt --check` is what the pre-push
hook runs.

## deploy

Pushing to `main` builds and publishes to the `gh-pages` branch via GitHub
Actions (`.github/workflows/deploy.yml`).
