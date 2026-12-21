# My blog

Deployed on github pages, built with [pox](bin/pox), a small static site
generator made of POSIX shell and Perl. No `node_modules`.

https://cmdcolin.github.io/

## dev

    ./bin/pox build       # build into _site
    ./bin/pox serve       # local server
    ./bin/pox new "Title" # new post

Posts live in `content/posts/`, pages in `content/`, layouts in `_layouts/`.
Drafts are in `_drafts/`. Syntax highlighting shells out to the `arborium` CLI,
which must be on your PATH:

    cargo install arborium-cli --version 2.18.1 --locked

## deploy

Pushing to `main` builds and publishes to the `gh-pages` branch via GitHub
Actions (`.github/workflows/deploy.yml`).
