# OMRISE websites

Umbrella repository for the websites under **omrise.net**. GitHub Pages serves one custom domain per
repository, so every site has its own repository `igpkb/omrise-<site>`, linked here as a git submodule
under `sites/`. The real working copy of each site is its **source folder** on Puneet's laptop
(the folder of its Claude/Cowork project), which is itself the git repository; edit there, not in `sites/`.

## Sites

| Site | Source folder = local git repo | GitHub repo | Pages serves | Status |
|---|---|---|---|---|
| https://ii.omrise.net | `Downloads\Cowork\book-to-website\websites\understanding-integrative-intelligence` | [igpkb/omrise-ii](https://github.com/igpkb/omrise-ii) | `gh-pages` (encrypted build) | On GitHub; DNS still Bluehost |
| https://rur.omrise.net | `Downloads\Cowork\book-to-website\websites\rethinking-university` | [igpkb/omrise-rur](https://github.com/igpkb/omrise-rur) | `gh-pages` (encrypted build) | On GitHub; DNS still Bluehost |
| https://ist.omrise.net | `Downloads\Cowork\book-to-website\websites\integrating-simplification` | [igpkb/omrise-ist](https://github.com/igpkb/omrise-ist) | `gh-pages` (encrypted build) | On GitHub; DNS still Bluehost |
| https://ispica.omrise.net | `Downloads\Cowork\Cowork-Spica\spica` | [igpkb/omrise-ispica](https://github.com/igpkb/omrise-ispica) | `main` | On GitHub; DNS still Bluehost |
| https://sim.omrise.net | `Downloads\Cowork\bluehost_sim_upload` | [igpkb/omrise-sim](https://github.com/igpkb/omrise-sim) | `main` | On GitHub; DNS still Bluehost |
| https://bens2027.omrise.net | `Downloads\Cowork\Cowork-Nyenrode-Events\bens-symposium` (site = `dist`, built with `python build.py`) | [igpkb/omrise-bens2027](https://github.com/igpkb/omrise-bens2027) | `gh-pages` (copy of `dist`) | On GitHub; DNS still Bluehost |
| https://bae.omrise.net | `Downloads\Cowork\Cowork - BZ IZA\bae` | igpkb/omrise-bae (not created) | | On hold: 1.1 GB, over GitHub Pages' 1 GB limit |
| https://livingdharma.omrise.net | `Downloads\Cowork\bluehost_static_uploads\livingdharma` | igpkb/omrise-livingdharma (not created) | | On hold: live site is a gated "Data Access" page that differs from this folder |
| https://livingdharma26.omrise.net | `Downloads\Surya - Hinduism-NL\Hinduism-NL-Book\LivingDharmaConference\website` | igpkb/omrise-livingdharma26 (not created) | | On hold: 1.6 GB and a 113 MB PDF, over GitHub limits; no DNS record yet |

Older copies: `Downloads\Cowork\bluehost_static_uploads\{ii,ist,rur}` are the last Bluehost uploads of the
three book sites (generated, not sources).

### The three book sites (ii, rur, ist)

Their source folders contain the consultant kit in plain form and `access-codes.txt`. Those files are
listed in a managed block of each folder's `.gitignore` and never pushed. `main` holds the source; the
public site is produced by
`Downloads\Cowork- Discipline Article\static_site\books\build_book_sites.py` (kit files AES-encrypted,
shared access codes, Google Form request links from `forms.json`) and pushed to the `gh-pages` branch,
whose working tree is `Cowork-websites\.publish\<site>`.

### BenS 2027 (bens2027)

`main` holds the generator (build.py etc.); `editorial-hold/`, `registration/` and `.openai/` stay out of git.
The monthly job publishes `dist` as it is; it does not run `build.py`, so rebuild after content edits.

## Monthly publish

`publish\publish-sites.ps1` commits and pushes each site from its source folder (and rebuilds the book
sites). Sites and folders are listed in `publish\sites.json`; it also covers kkshatriya.in and udarka.eu.
A Windows scheduled task **Publish websites to GitHub** runs it on the 1st of every month at 09:00.
Log: `publish\publish.log` (not committed).

```powershell
# run by hand (all sites, or some), optionally as a dry run
powershell -NoProfile -ExecutionPolicy Bypass -File publish\publish-sites.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File publish\publish-sites.ps1 -Only ii,ispica -DryRun
```

## DNS (Bluehost) to move a site from Bluehost to GitHub

omrise.net uses Bluehost nameservers (ns1/ns2.bluehost.com), so records are edited in the Bluehost
account: **Domains > omrise.net > DNS**. Each subdomain currently has an **A record → 162.144.16.229**
(the Bluehost server). For each site to move:

1. Delete the A record for the subdomain (host `ii`, `rur`, `ist`, `ispica`, `sim`, ...). A name can't
   have both an A and a CNAME record. If Bluehost refuses because the subdomain was created as a
   cPanel subdomain, remove it under **Advanced (cPanel) > Domains/Subdomains** first.
2. Add **CNAME**, host = the subdomain, points to = `igpkb.github.io`, TTL 4 hours (or lowest offered).
3. After DNS resolves (minutes to a few hours), tick **Enforce HTTPS** in the repo's Settings > Pages
   once GitHub has issued the certificate, or run
   `gh api -X PUT repos/igpkb/omrise-<site>/pages -F https_enforced=true`.

| Host | Type | Value |
|---|---|---|
| ii | CNAME | igpkb.github.io |
| rur | CNAME | igpkb.github.io |
| ist | CNAME | igpkb.github.io |
| ispica | CNAME | igpkb.github.io |
| sim | CNAME | igpkb.github.io |
| bens2027 | CNAME | igpkb.github.io |
| bae, livingdharma, livingdharma26 | CNAME | igpkb.github.io (only after their repos exist) |

**Leave untouched:** the apex `omrise.net` A record, `www`, `mail` (A 162.144.16.229), `magazine`, the MX
records (`mail.omrise.net`, `omrise.net`) and the SPF TXT record (`v=spf1 a mx include:websitewelcome.com ~all`).
Email for omrise.net stays on Bluehost, so keep the Bluehost plan while mail is used. The old files on
Bluehost can stay as a fallback until each site is confirmed on GitHub.
