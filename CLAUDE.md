# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

WebPing is a static, client-side-only web page that measures HTTP latency from the browser to cloud regions and SaaS endpoints (AWS, Azure, Scaleway, Microsoft 365). It has no backend, no build step, no package manager, no tests and no linter. Everything served lives in `html/`.

## Running

- Locally: open `html/index.html` in a browser, or serve the folder (e.g. `python3 -m http.server -d html 8000`).
- Docker (nginx serving `html/` as-is):
  ```
  docker build -t webping .
  docker run -d -p 8080:80 --name webping webping
  ```
  The README has nginx-proxy and Traefik deployment examples.
- The image is stock `nginx:latest` plus `html/`. Extra nginx directives go in `nginx/*.conf`, which the `Dockerfile` copies to `/etc/nginx/conf.d/`, where they apply at `http` level. Check them with `docker build -t webping . && docker run --rm webping nginx -t`.

## Deployment

Production (webping.hleroy.com) doesn't run on this machine. The user's Ansible repo (`~/Devs/ansible`, role `roles/webping`) deploys it to host `jedi` behind Traefik. The role clones `main` from GitHub, rebuilds the image with no cache, and recreates the container when the image changes. So push to `origin/main` first, then the user runs (it prompts for the sudo password, so don't run it yourself):

```
cd ~/Devs/ansible && ansible-playbook -K playbooks/deploy-jedi.yml --tags webping
```

Changes to files in the image don't need a separate nginx reload; the deploy recreates the container.

## Architecture

- `html/index.html` holds the page, including the **list of targets**. The targets live only in the HTML table, not in JS.
- `html/webping.js` holds all the app logic:
  - `webping(url)` times an `<img>` load of `url/?no-cache=<random>`. Cross-origin `<img>` requests bypass the Same Origin Policy. The endpoints don't return images, so **`onerror` counts as a successful response** (both `then` and `catch` resolve with the elapsed time). Only the 5 s `setTimeout` rejects, and the cell then shows "Timeout".
  - `pingAllTargets()` runs every `intervalDuration` (1 s) through `setInterval`. It pings every `.target` cell concurrently and does not wait for the previous round to finish. The "Active" switch (`#switchActive`) starts and stops the interval.
  - `ipinfo.io/json` is fetched once on load to show the client IP, AS/org and country.
- `html/sparkline.js` (fnando/sparkline) and `html/bootstrap.*` are vendored minified third-party files. Don't edit them.

### Table row contract

`webping.js` walks the DOM by position, so every target row must keep this exact shape:

```html
<tr>
  <td>Display name</td>
  <td class="target text-end pe-4" id='unique-id' endpoint='https://host/'></td>  <!-- latest latency -->
  <td class="text-end pe-4"></td>                                                 <!-- best latency -->
  <td><svg class="sparkline sparkline--blue sparkline--filled" width="100" height="30" stroke-width="3" data-latencies=""></svg></td>
</tr>
```

- The best-latency cell is `nextElementSibling` of the `.target` cell, and the sparkline `<svg>` is the first child of the cell after that.
- The last 20 latencies are stored as a comma-separated string in the svg's `data-latencies` attribute.
- `sortTable()` re-sorts rows by the integer in column index 2 ("Best") after each measurement.

To add a target, add a row like the one above. Pick an endpoint that answers fast with any HTTP response (a 404 is fine); S3/blob/DynamoDB regional endpoints are used for that reason.

### Gotchas

- In `pingAllTargets`, the working variables (`latency`, `td_best_lat`, etc.) are declared outside the per-target `async` callback, so all concurrent callbacks share them. This is only safe because nothing after the `await webping(...)` awaits again. Adding another `await` there would cause cross-target bugs; move the declarations inside the callback first.
- The "How it works" text appears in both `README.md` and the `#how` tab of `index.html`. Keep them in sync.
- The "World map" tab is a placeholder (a TODO in the README).
- `README.md` has a Release History section. Update it when shipping user-visible changes.
