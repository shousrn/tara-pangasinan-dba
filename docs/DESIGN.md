# Tara Pangasinan: Design System

The single source of truth for how the app looks and behaves. Every page, component and future change follows this file. The tokens live in [`css/global/variables.css`](../css/global/variables.css) and the shared components in [`css/global/components.css`](../css/global/components.css). Where code and this file disagree, fix the code.

## 1. Intent

- **Who:** a student, a visitor or a classmate planning a day trip in Pangasinan, usually on a phone. Also the instructor, who grades the database through these pages.
- **Task:** find a town, see what is there (spots, food, festivals), save it, book a tour, and come back to the booking.
- **Feel:** a clear provincial guidebook. The green of rice fields and mangroves, white sand, dark slate. Calm and readable, never salesy: every figure on screen comes from the database (see §8).
- **Mode:** Operate (task pages: explore, plan, profile) with Persuade moments (landing, home hero). Task pages favour scanability and familiar patterns; the heroes may carry photography.
- **Signature:** the **green page header with the wave edge**, and the **Province → District → Town** path (breadcrumbs, district cards, the town fact cards). New pages reuse both instead of inventing a new header.

## 2. Colour

One brand hue, used for action and identity; neutrals do the structure (about 60% canvas/white, 30% slate text, 10% green).

| Token | Value | Use | Contrast |
|---|---|---|---|
| `--brand` | `#168260` | Buttons, links, active states, small green text | 4.78:1 on white (AA) |
| `--brand-strong` | `#126b4f` | Hover/pressed for `--brand` | 6.48:1 |
| `--brand-accent` | `#1D9E75` | Decoration only: icons, borders, rings, large display text (≥24px) | 3.39:1, large text/non-text only |
| `--brand-tint` | `#e8f5f0` | Selected chip background, soft badges | |
| `--brand-on-dark` | `#3dbf8f` | Green text on the dark navbar/footer | 6.03:1 on `--footer` |
| `--ink` | `#1f2937` | Headings | |
| `--text` | `#374151` | Body text | 9.85:1 on canvas |
| `--text-light` | `#6b7280` | Secondary text, captions, placeholders | 4.62:1 on canvas |
| `--border` / `--border-strong` | `#e5e7eb` / `#d1d5db` | Dividers / input outlines | |
| `--surface` / `--canvas` | `#ffffff` / `#f8fafc` | Cards / page background | |
| `--footer` | `#2C2C2A` | Navbar and footer | |
| `--text-on-dark-muted` | `#9ca3af` | Muted text on the dark bars (footer copyright) | 5.3:1 on `--footer` |
| `--star` | `#FFB400` | Filled rating stars (icons; the rating is also given as a number or label) | non-text |

**Semantic** (text colour on white and on its own tint both pass AA):

| Token | Text | Tint | Use |
|---|---|---|---|
| `--success` | `#15803d` | `#dcfce7` | Completed booking, saved |
| `--danger` | `#b91c1c` | `#fee2e2` | Errors, cancel, delete |
| `--warning` | `#b45309` | `#fef3c7` | Notices |
| `--info` | `#0369a1` | `#e0f2fe` | Upcoming booking, hints |

**Categories** (white label text on the colour passes AA; one map, used by badges, chips and map pins alike):
beach `#0369a1` · nature `#047857` · historical `#57534e` · festival `#b45309` · food `#b91c1c` · religious `#6d28d9`.
In JS, use `TaraUI.categoryColor(name)` (the Map page builds the same `var(--cat-<name>)` itself, because its script runs before `main.js`). Never hard-code a category colour.

**Rules:** no new hex values in page CSS, only tokens. No gradients except the page-header green (brand → brand-strong) and photo scrims. Saved hearts use `--heart` (`#e63946`); they are icons, not text.

## 3. Typography

Three families, each with one job. They are self-hosted in `assets/fonts/` (WOFF2, latin + latin-ext, OFL licences alongside) and declared in `css/global/fonts.css`, which `variables.css` imports, so every page gets them with no `<link>` and no internet.

| Role | Family | Where |
|---|---|---|
| Display | **Outfit** 500–700 | Page-header titles, hero titles, big figures (stats, prices), card titles |
| Body / UI | **Inter** 400–700 | Paragraphs, labels, buttons, inputs, tables, chips |
| Section accent | **Playfair Display** 600 | Only the heading that opens a content section: `.section-title` for new sections, and the existing page-specific section headings (`.discover-title`, `.category-title`, `.saved-header h2`, `.step-panel-header h2` …). Never body text, cards or buttons. |

The scale (px): 12 caption · 13 meta · 14 UI/label · 16 body · 18 lead · 22 h3 · 28 h2 · 36 section title · 48–64 page title (fluid with `clamp()`).
- Weight and colour do the hierarchy before size: value 600 `--ink`, label 500 `--text`, meta 400 `--text-light`.
- Headings use `text-wrap: balance`; paragraphs keep a measure of at most 70ch.
- Numbers that change (prices, counts, totals) use `font-variant-numeric: tabular-nums`.
- Uppercase is only for short labels (≤3 words) with `letter-spacing: .08em`, never for sentences.

## 4. Space, shape, depth

- **Spacing:** a 4px base. Tokens `--space-1` … `--space-9` = 4, 8, 12, 16, 24, 32, 48, 64, 96. Tight inside a group, generous between groups. Sections are separated by 64–96px.
- **Radius:**
  - `--radius-sm` 8px for inputs, small buttons and chips inside cards;
  - `--radius-md` 12px for cards;
  - `--radius-lg` 16px for panels and modals;
  - `--radius-pill` for pills, chips, badges and round buttons.
  - A nested radius is smaller than its parent.
- **Depth: subtle shadows.**
  - Cards use `--shadow-sm` at rest and `--shadow` on hover; modals and the sticky filter bar use `--shadow-md`/`--shadow-lg`.
  - Borders are for inputs and dividers only. Don't stack a border and a shadow on the same card.
  - No coloured glows, and no one-sided accent bars on rounded boxes.
- **Layout:**
  - `.container` is at most 1200px wide, with 5% side padding.
  - Two-column page grids use `minmax(0, 1fr)` columns, so long content can never push a column past the screen.

## 5. Breakpoints

Desktop-first `max-width` queries, **only these three:**

| Query | Layout |
|---|---|
| `max-width: 1024px` | Sidebars stack under or above the content; 4-col grids go to 2–3 |
| `max-width: 768px` | Hamburger nav; single-column forms; 2-col card grids; header titles shrink |
| `max-width: 480px` | Single-column cards; full-width buttons |

Test every page at **1366, 834 and 390px**. No horizontal scrolling or clipped content at any width.

## 6. Components (in `css/global/components.css`)

| Component | Spec |
|---|---|
| **Page header** `.page-hero` (+ `-label`, `-wave`) | Green gradient `--brand` → `--brand-strong`; centered Outfit title `clamp(2.25rem, 5vw, 4rem)`; Inter subtitle in white at 0.92 opacity; SVG wave at the bottom edge. The label above the title only carries information (district, breadcrumb); no decorative slogans. |
| **Town header photo** `.page-hero.has-photo` | Town pages only, for towns listed in `js/credits.js`. The photo sits under a deep-green scrim (`--brand-strong` mixed with `--ink`, 78% → 86%), which keeps white text above 4.5:1 even over a white pixel. No photo listed: the plain green header. |
| **UI icon** `.ui-icon` (`TaraUI.icon(name)` in `js/main.js`) | 24×24 SVG, 2px stroke in `currentColor`, sized to 1em of the text beside it, `aria-hidden` (the text carries the meaning). Set: `star`, `pin`, `check`, `x`, `sunrise`, `sun`, `sun-cloud`. **No emoji or symbol characters (★ ✓ ✗ 📍) as icons**; the `time_slots.icon` emoji stay in the database but are not shown. |
| **Map offline note** `.map-offline-note` (`js/maps.js`) | Shown inside a map box when Leaflet or the tiles can't load: *Map tiles need an internet connection. The places on this page still work.* `role="status"`; removed once a tile arrives. |
| **Section title** `.section-title` (+ `.section-underline`) | Playfair 600, `clamp(1.75rem, 3vw, 2.25rem)`, `--ink`; the optional bar below it is a separate `.section-underline` element, 48 × 4px `--brand` |
| **Buttons** `.btn` + `.btn-primary` / `.btn-secondary` / `.btn-ghost` / `.btn-danger` | Height 44px (40px for `.btn-sm`); Inter 600 15px; `--radius-pill`; primary = `--brand` background with white text; secondary = white with a `--border-strong` outline; danger = `--danger`. `:active` scales to 0.97; disabled = 0.55 opacity with `cursor: not-allowed`. |
| **Inputs** | Height 44px; 1px `--border-strong`; `--radius-sm`; Inter 15px; focus = `--brand` border plus the focus ring. Every input has a visible `<label>` or an `aria-label`. |
| **Filter chips** | Pill, white with a `--border-strong` outline, Inter 500 14px; selected = `--brand` background with white text; at least 36px tall (44px tap area on mobile). |
| **Spot card** `.explore-card` (+ `-img`, `-badge`, `-body`, `-title`, `-loc`, `-footer`, `-link`) | The one card shell for spots, delicacies and festivals on every page (Home, Explore, Towns, Saved, the spot page). Built by `TaraUI.cardHTML(spot)` where possible. `--surface`, `--radius-md`, `--shadow-sm`; 190px image; hover = `--shadow-md` and a 4px lift only on devices that hover. |
| **Chip button** `.btn-chip` (+ `-danger`) | Small pill action inside a card (Edit / Delete on your own review), 32px tall |
| **Spinner** `.spinner` | Inside a loading `.state` block only |
| **Form error** `.form-error` | Form-level error box (login, register): `--danger` text on `--danger-tint`, `role="alert"` |
| **Category badge** `.cat-badge` | Pill, 12px Inter 600, white on the category colour |
| **Status pill** `.status-*` | Semantic text on its tint (upcoming = info, completed = success, cancelled = danger) |
| **State block** `.state` (+ `.state-error`) | Used for empty, error and not-found. Centered in its container: an icon (optional), a short Outfit line, a one-line explanation, and **one next action** (a link or button). Loading uses the same block with `aria-busy="true"` and the text "Loading …". |
| **Toast** `.tara-toast` | Bottom centre; success/info close after 3s; **errors stay until dismissed** (with a close button and `role="alert"`). Never use `alert()`. |

## 7. Accessibility and motion

- **AA contrast** for all text. Check new colour pairs before using them (§2 lists the verified pairs).
- **Focus:** every interactive element shows `:focus-visible` = a 2px `--brand` outline with a 2px offset. Never `outline: none` without this replacement.
- **Target size:** at least 24×24px everywhere and 44px for primary actions on mobile. Small links in a row get padding, not a bigger font.
- **Markup:**
  - one `<h1>` per page, no skipped heading levels;
  - images have `alt` (`alt=""` for decorative icons);
  - icon-only buttons have an `aria-label`;
  - native `<button>` and `<a>`, never a clickable `<div>`.
- **Motion:**
  - 150–250ms, with the `--ease-out` curve.
  - Animate only `transform` and `opacity`, and name the properties (never `transition: all`).
  - `prefers-reduced-motion: reduce` turns off movement, parallax and smooth scrolling, and keeps fades.

## 8. Voice and content

- Plain, honest and short. Name the action on buttons ("Book Tour", "Save to List"), never "Submit" or "Click here".
- Errors say what went wrong and what to do next ("Could not load bookings. Refresh the page or try again later.") and never show raw SQL or codes.
- **Never invent content.** Figures, ratings, counts and contact details come from the API. When there is no data, use the empty state, not a placeholder. Tours and prices are demo data, and the About page says so.
- **Photos added after the web-dev phase** come only from Wikimedia Commons under public domain, CC0, CC BY or CC BY-SA, with no watermark, and must clearly show what they are labelled as. Each one is listed in `js/credits.js` (shown on About → Photo Credits) and in `CREDITS.md`. Existing photos are not replaced.

## 9. Decisions

| Decision | Why | Date |
|---|---|---|
| Refine the existing green identity, no redesign | The brand colour and layout were set in the web-dev phase (`docs/webdev/Frontend/FRONTEND_DOCUMENTATION.md`); the DBA project is graded mostly on the database | 2026-12-14 |
| `--brand` darkened from `#1D9E75` to `#168260` for text and buttons | `#1D9E75` with white text is 3.39:1, which fails WCAG AA; `#168260` is 4.78:1. The old green stays as `--brand-accent` for decoration | 2026-12-14 |
| Category colours moved to the 700 shades | White badge text on the old colours was 1.9–2.8:1; one shared map also fixes badges, chips and pins disagreeing between pages | 2026-12-14 |
| Keep three typefaces, with fixed roles | Playfair section titles are part of the identity; the problem was random use, not the font | 2026-12-14 |
| Subtle-shadow depth, borders only on inputs/dividers | Matches the existing cards; avoids mixing strategies | 2026-12-14 |
| One stylesheet entry per page (`css/pages/<page>/main.css` importing the globals) | Seven pages already worked that way; one place to see what a page loads | 2026-12-14 |
| Breakpoints merged to 1024 / 768 / 480 (from 13 values) | 900–1200 → 1024, 700 → 768, 560–600 → 480; the 1366/834/390 test widths keep the rules they had | 2026-12-14 |
| Controls that did nothing were removed | "Remember me" and "Forgot password?" (no code or API behind them) and the Terms link to `#`; Profile "Leave a Review" now opens the real review form instead of a thank-you alert | 2026-12-14 |
| Explore's four hard-coded fallback cards were replaced by a loading state | They showed typed-in ratings (4.6–4.9) that did not come from the database | 2026-12-14 |
| Fonts and Leaflet served from `assets/`, not Google Fonts / unpkg | The presentation laptop may have no internet; without Leaflet the spot page stopped before Nearby and the reviews | 2026-12-14 |
| SVG icons instead of emoji and symbol characters | Emoji render differently on every system and can't take the text colour | 2026-12-14 |
| Town header photos from Wikimedia Commons, credited on About and in `CREDITS.md` | The town pages had no imagery; free licences need attribution, and adding photos must not replace the originals | 2026-12-14 |
