# SEO Readiness Plan — The Real City

Status: preparation only. This document does not claim that a public marketing website exists or that the game is released.

## Current verified baseline (2026-12-31)

- Repository: `omarabdallah112010-a11y/The-Real-City-`, default branch `main`.
- Project type: Godot 4 Android-first game source.
- The repository currently has no HTML, CSS, JavaScript website, sitemap, or robots file.
- GitHub repository metadata reports GitHub Pages disabled (`has_pages: false`) and no homepage URL.
- The README accurately describes a prototype and technical foundation; it does not claim the full city or planned systems are complete.
- Geography has progressed beyond the original Corniche sample: the repository now includes separate central Alexandria and Sidi Gaber/Cleopatra OSM extracts. This is still partial coverage, not a complete or continuous Alexandria map; see `docs/alexandria-coverage-status.md`.

## Goals

Prepare a truthful, fast, mobile-first public presence that can later be indexed and understood by search engines. The website must be a separate presentation layer; it must not be confused with the Godot runtime or expose internal development files as a substitute for a product page.

## Recommended information architecture

When a public host/domain is selected, create a small static website with stable, human-readable routes:

- Arabic landing page: overview, current development status, verified gameplay features, screenshots, Android target, and project links.
- English landing page: equivalent translated content, not machine-translated keyword repetition.
- Development / progress page: dated milestones with evidence and explicit prototype/in-progress/completed labels.
- Media page: original screenshots and short clips with descriptive captions and alt text.
- FAQ: supported devices, current availability, privacy/data handling (only once confirmed), installation, and support contact.
- Download page only after a signed, tested, distributable build exists. Never add a fake download button or mark the app as available before release.

## Technical SEO requirements

- Unique, descriptive `title` and meta description for every indexable page.
- Correct document language (`ar` plus RTL for Arabic; `en` for English), semantic headings, descriptive links, and useful image alt text.
- Stable canonical URLs after the production domain and routes are selected.
- Reciprocal `hreflang` links for real Arabic and English page equivalents.
- Open Graph and social preview metadata using original, licensed assets.
- XML sitemap containing only canonical, public, indexable URLs; update `lastmod` only when page content materially changes.
- `robots.txt` that permits crawling of public pages and references the real sitemap URL. Do not block required CSS, JS, or images.
- Structured data only when it accurately describes visible page content. A future game page may use `VideoGame` / `SoftwareApplication` where supported; omit fabricated ratings, reviews, prices, release dates, download links, and availability.
- HTTPS, one preferred hostname, redirect consistency, useful 404 page, and no duplicate URL variants.
- Mobile usability, accessible contrast, keyboard focus, compressed responsive images, lazy-loading below-the-fold media, and sensible Core Web Vitals.
- No keyword stuffing, doorway pages, hidden text, copied map imagery, or unlicensed screenshots/assets.

## Content and search intent

Build useful content around the actual product and its development, not repeated keyword strings. Candidate themes to validate later include:

- لعبة عالم مفتوح في الإسكندرية
- محاكاة حياة في مدينة مصرية
- لعبة عالم مفتوح للأندرويد
- Alexandria open-world city game
- Egyptian city life simulation game

These are topic hypotheses, not confirmed search-volume opportunities or ranking promises. Validate them with Search Console and keyword research after the site is public and has enough data.

## Truthfulness and release gates

Before publishing claims, verify them against the current build:

- City coverage: distinguish the current playable district from planned Alexandria-wide coverage.
- NPCs, vehicles, jobs, shops, interiors, public transport, weather, day/night, and dynamic events: label each as prototype, in progress, or playable only after a reproducible test.
- Android support: state tested device/OS and build type; do not imply broad compatibility from an export preset.
- Screenshots and video: capture from the current build, date them, and do not use concept art as proof of implemented gameplay.
- Downloads: publish only a signed build with version, file size, checksum, installation notes, and tested device requirements.

## Verification checklist before SEO launch

1. Confirm production domain, hosting, HTTPS, and preferred hostname.
2. Validate every page's HTTP status, canonical, language, metadata, links, and mobile layout.
3. Validate sitemap and robots responses; ensure sitemap URLs return 200 and are canonical.
4. Test structured data with Google's supported validators and remove unsupported or misleading fields.
5. Run Lighthouse/PageSpeed on representative mobile conditions; fix major accessibility, performance, and SEO issues.
6. Verify Search Console ownership, submit the sitemap, inspect key URLs, and monitor indexing and Core Web Vitals.
7. Re-check every gameplay claim against the latest reproducible Godot/Android evidence.

## Ownership and separation

- Game systems, art, and Godot runtime remain the core development priority.
- Website source and SEO metadata should live in a separate `site/` directory or a dedicated web repository, not inside gameplay scripts.
- Do not enable or publish a half-finished website just to create an indexable URL.
- Coordinate site files separately from Instinct's world-streaming and game systems.
