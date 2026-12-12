# Changelog

## 0.5.0 (12 December 2026)

**The business itself comes from Nibble.** `GET /api/v1/businesses/:slug`
now answers with the name, the registered name, the tagline, what it
trades as, the areas it covers, the social links, where to read its
Google reviews, and the one number customers ring. The build reads it and
lays it over `business.yml`, key by key.

Until now every site kept its own copy of those. They were read off the
merchant's old site when the site was built and never updated again, and
nothing in Nibble knew they existed: one site spent two months showing a
phone number that had changed.

**Nothing to do.** A site needs no change: the same keys, filled in from
Nibble instead of from the file.

- **What Nibble has nothing to say about is left alone**, not blanked.
  **Empty is nothing to say**: a merchant who has not typed their areas
  yet leaves Nibble sending `[]`, which means "I do not know", not "there
  are none". A site keeps its own `order_url`, the Google review figures
  it fetches live, and anything the merchant has yet to fill in.
- **An older Nibble is not a broken build.** No business endpoint means
  the file is used, exactly as before.
- **`business.yml` is still the place for a preview**, and for a local
  build with no `NIBBLE_API_URL`. Worth keeping roughly right, but it is
  no longer what a live site shows.

The merchant types all of it on **Settings → Business details**, under
"On your website".

## 0.4.0 (3 December 2026)

**`enquiry_post_url`**: where a site's enquiry form posts, so an enquiry
reaches the merchant's Nibble dashboard instead of nowhere.

A site's form posts it from the browser, so the address has to be in the
built HTML — it is not the one the build itself used to read the API, though
it follows `NIBBLE_API_URL` so a preview posts to the Nibble it was built
against rather than to the live one.

```erb
<form data-controller="enquiry" data-enquiry-url-value="<%= enquiry_post_url %>">
```

Nibble takes `name`, `email`, `phone`, `kind`, `package`, `event_on`,
`guests`, `place`, `message`, and two fields that tell a person from a bot:
`website` (a field a person never sees) and `form_seconds` (how long the
page was open). Send both — without them every enquiry is filed as a
suspected bot and the merchant is not emailed. One of `email` or `phone` is
required; the answer is `{"ok": true}` with 201, or 422 with `errors`.

## 0.3.0 (3 December 2026)

**A page is a shell and an ordered list of typed parts**, not one body.

**A site has to act on this:** a `page` layout that rendered `paragraphs`
now gets `sections`. See the table in README.md, and `example/`'s layout,
which renders all four kinds.

- Each page carries `eyebrow`, `heading` (the heading on the page, which a
  merchant usually writes differently from what Google is told),
  `summary`, `hero_url` and `page_type` (`simple`, `catering`, `event`).
- `sections` is the parts in order: `prose` (with `paragraphs` already
  split), `points`, `faqs` and `cta`.
- **Render the kinds you know and skip the rest.** Nibble may grow a kind
  before every site is updated for it, and a page must not break when it
  does; `example/` carries an unrendered kind to keep that honest.

## 0.2.3 (3 December 2026)

- **A default `/404.html`**, in the site's own layout, so a site on the
  engine is not left with the web server's bare "404 Not Found". A site
  that wants its own writes `src/404.html` and the engine's is left out.
- README: **the Caddy directive that actually serves it.** Hatchbox's
  Caddy serves `output/` and answers a miss itself, without reaching Puma,
  so the page was being built and never seen. The Rack app serves it
  correctly, which is why it looks fine locally.

## 0.2.2 (3 December 2026)

- **A site's own `sitemap.xml`, `robots.txt` or `llms.txt` wins.** The
  engine ships defaults as content, and Bridgetown published both the
  engine's and the site's at the same address, with the engine's winning.
  Moving Bosca Capaill onto the engine silently replaced a hand-written
  `llms.txt` — curated page order, the business's own wording — with the
  generated default. The engine's copy is now left out wherever the site
  has one, with a line in the build log. Told apart by Bridgetown's
  `PluginOrigin` against `RepoOrigin`: both report the same relative path,
  so nothing else distinguishes them.

## 0.2.1 (3 December 2026)

- **`page_layout`**, so a site can say which layout the pages written in
  Nibble use. "page" is a common name for a site's own simple pages --
  terms, privacy, cookies -- and such a layout renders the file's own
  content, so a Nibble page sent through it comes out blank. A site that
  already has a `page` layout sets `page_layout: "nibble_page"` rather
  than giving the name up. The default is still `page`, so 0.2.0 sites are
  unaffected. Found moving Bosca Capaill onto the engine.

## 0.2.0 (3 December 2026)

**Pages the merchant writes in Nibble.** A business can now write its own
About, catering or anything else in Nibble (Settings > Your website >
Pages) and the site builds a page for each at `/<slug>/`.

**A site has to act on this:** add a `page` layout
(`src/_layouts/page.erb`), as it has a `location` one. Each page resource
carries `page_slug`; find the page with
`site.data.nibble.pages.find { |p| p["slug"] == resource.data.page_slug }`.
A site with no `page` layout and no pages written in Nibble is unaffected.

- Pages read from `GET /api/v1/businesses/:slug/pages` at build time, into
  `site.data.nibble.pages`, beside locations and menus. A Nibble that does
  not serve them yet answers 404, which is taken as "no pages" rather than
  a broken build; every other failure still stops the build.
- The body arrives already split into `paragraphs` on blank lines, so a
  site does not have to decide what a paragraph is.
- Title and description are the merchant's own: what they wrote for Google
  if they wrote anything, otherwise the page's heading and summary.
- **A page whose address the site already publishes is left out**, with a
  warning in the build log. The site's own page wins: it was written on
  purpose, and without this a merchant creating a page called "Contact"
  silently replaced the designer's `/contact/`.
- `src/_data/nibble/pages.yml` stands in for the API on a local build, as
  `locations.yml` and `menus.yml` do.

## 0.1.0 (18 November 2026)

The first release, extracted from Nibble's first vendor website:

- Locations and menus from the Nibble API at build time (`NIBBLE_API_URL`,
  `NIBBLE_BUSINESS`); a failed call stops the build.
- A page for each location; samples left out on the live site; locations
  with no address and no hours left out; counties written "Co. Wicklow".
- Template helpers, `nibble_head_tags`, structured data for every page.
- `sitemap.xml`, `robots.txt`, `llms.txt`.
- Rack middleware: `/up`, `/reviews.json` (Google rating and review count),
  old-site redirects from `src/_data/redirects.yml`, the canonical domain,
  cache and security headers.
- `nibble-site optimize-images`, `share-images`, `google-place-id`.
- `site_metadata.yml` `logo` sets the logo in structured data.
- `llms.txt` lists online ordering only when the business takes it.
