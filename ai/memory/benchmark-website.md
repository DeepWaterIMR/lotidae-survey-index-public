---
name: benchmark-website
description: Rendered HTML documents are shared via GitLab Pages repo deepwater/public/lotidae-benchmark; how to publish
metadata:
  type: reference
---

- Repo: https://git.imr.no/deepwater/public/lotidae-benchmark (internal visibility, Pages for IMR users and invited members). Local clone: `../lotidae-benchmark` next to this project.
- Website: https://deepwater.pages.imr.no/public/lotidae-benchmark/ once the unique domain is off (otherwise https://lotidae-benchmark-d44ca9.pages.imr.no).
- Only HTML goes there; code stays in the private GitHub repo. Publish: `./publish-site.sh`, then commit and push in the clone. `public/index.html` is hand-written and describes documents 0–6.
- 2026-11-30: the Pages pipeline runs and deploys. Project is `internal` with `pages_access_level: private` (members only, so intranet/login only); outside access needs Settings > General > Visibility > Pages = "Everyone" (Maintainer; Claude's token cannot change it). `publish-site.sh` also copies `presentations/`; the decks stay off the site until the user has reviewed them (user, 2026-11-30; rsync with `--exclude='presentations/'` to leave them out).
- 2026-12-03: colleagues could not open the site. Cause: `pages_access_level: private` and only 3 project members (<user>, <user>, <user>), and the unique domain is still on, so the `deepwater.pages.imr.no/public/...` link is not the served URL. Fix (UI, Maintainer): Pages access "Everyone with access" (all IMR GitLab logins; not "Everyone", as the documents contain reference-fleet-derived results) and untick "Use unique domain" under Deploy > Pages.
- 2026-12-03 (later): settings now unique domain off, `pages_access_level: public` ("Everyone"); deepwater URL and all 13 document links return 200 without login (checked from the user's Mac). A "stopped working" report after that is client-side (old unique-domain link, stale login cookie, off VPN/intranet).
- 2026-12-04: presentations now go on the site one by one after the user approves each deck: copy the rendered deck to `public/benchmark/presentations/<deck>/` in the clone (not `publish-site.sh`, which would also copy unapproved decks and changed documents) and list it under the "Presentations" section of `public/index.html` (empty `<span class="num"></span>` keeps the grid). First: ling-data. Pages access was found as `pages_access_level: enabled` (IMR GitLab login needed; every page returns a 302 to the login without one), so an unauthenticated curl cannot confirm a deploy; check the pipeline with `glab ci list -R deepwater/public/lotidae-benchmark`.
- 2026-12-07: all four decks are on the site; the Presentations section lists them as two entries (Survey data, Survey index model) with Ling/Tusk links, like the documents.
