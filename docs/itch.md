# Publishing to itch.io

## A build to upload by hand

```
tools/publish_itch.sh
```

This exports the web build and writes `build/itch/last-boss-web-<commit>.zip` (about 10 MB),
with `index.html` at its root as itch.io requires.

## One-time setup on itch.io (done by you, in the browser)

1. Create the game page: Dashboard > Create new project.
   - **Kind of project:** HTML.
   - **Upload:** the zip, ticked "This file will be played in the browser".
   - **Embed options:**
     - Viewport about 390 x 844, or 450 x 800 to suit a phone.
     - "Mobile friendly" on, orientation Portrait.
     - A fullscreen button on.
   - **SharedArrayBuffer support:** leave it off. The build does not use threads.
   - **Visibility:** Draft or Restricted (password) while it is a playtest.
2. Note the page's slug (`https://<user>.itch.io/<slug>`): `ITCH_TARGET` is `<user>/<slug>`.

## Pushing from this machine with butler

butler is itch.io's own upload tool. It uploads only what changed since the last push, and tags
each build with the commit it came from.

1. Install butler from https://itch.io/docs/butler/installing.html. Put `butler.exe` on PATH.
2. Run `butler login` once. It opens the browser to authorise this machine and stores a key in
   your user folder, not in the repo.
3. Push:

   ```
   ITCH_TARGET=<user>/<slug> tools/publish_itch.sh --push
   ```

   This refuses if the working tree has uncommitted changes. The `html5` channel then becomes
   the page's playable build. On the first push, tick "This file will be played in the browser"
   on the upload in the page's edit screen.

## Pushing from CI (later)

The repo has no remote yet. Once it is on GitHub, a workflow can do the same thing on every
tag:
- install Godot 4.7.2 and its export templates
- run `tools/publish_itch.sh --push`, with `BUTLER_API_KEY` from the repo's secrets and
  `ITCH_TARGET` as a variable

Godot's export and butler both run headless, so nothing else changes.

## Things to know

- **Download size:** the engine file is about 40 MB uncompressed and 10 MB zipped. I have not
  checked whether itch.io's CDN compresses it in transit; open the browser's network tab on the
  live page to see. A trimmed engine build (see DECISIONS_TO_REVIEW.md) would cut it to an
  estimated 4–5 MB compressed.
- **Saves:** the save (`user://run.json`) lives in the browser's storage for the itch.io game
  domain, so it survives reloads and new uploads on the same page.
- **The PWA service worker** registers inside itch.io's frame and caches the game. Each upload
  gets a new URL on itch.io, so an old cached build is not served by mistake. Check the build
  stamp on the title screen after a push.
