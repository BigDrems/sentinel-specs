# BioMap Leyte — UI/UX Design System

> **Scope:** Design foundation for `sentinel-web` (BioMap Leyte, operated by Makersphere).  
> **Stack Alignment:** `sentinel-web` is built on **Nuxt 4** (Vue 3, Node.js 24 LTS, Yarn via Corepack, prerendered public/compliance routes on Vercel Hobby), paired with `sentinel-api` on **Flask** (Python on Vercel Hobby, returning `{ data, feedback: { opCode, message } }` envelopes).  
> **Single source of truth for implementation:** All visual tokens defined here live in one stylesheet at `sentinel-web/app/assets/css/tokens.css`. Components and layouts must reference CSS custom properties (`var(--bm-*)`) rather than hardcoded hex colors, pixel spacings, or font stacks.

---

## 1. Visual Direction: Field-Journal / Conservation Editorial

BioMap Leyte sits at the intersection of community wildlife observation, ecological science, and legal transparency under the Philippine Data Privacy Act of 2012 (RA 10173). The interface should feel like a calm, trustworthy **field journal and scientific record** — never a generic SaaS template or ad-tech portal:

- **Warm natural paper surfaces** reduce glare for long-form legal reading and field notes.
- **Deep Leyte canopy green** anchors primary actions, navigation identity, and ecological trust.
- **Warm amber / ochre** signals privacy-sensitive states (e.g., `~5 km` grid-masked Sensitive Records, upcoming/not-yet-active disclosures).
- **High readability & accessibility:** All body text and interactive controls target **WCAG 2.1 AA** (≥ 4.5:1 normal text, ≥ 3:1 large text and UI boundaries), with visible keyboard focus rings and reduced-motion support.

---

## 2. Color Tokens

### Surfaces & Borders
| Token | Value | Role |
| --- | --- | --- |
| `--bm-bg-canvas` | `#F7F5EF` | Page canvas (warm field-paper) |
| `--bm-bg-surface` | `#FFFFFF` | Elevated cards, compliance paper, modals |
| `--bm-bg-subtle` | `#EFECE3` | Table headers, code blocks, callout fills |
| `--bm-bg-inset` | `#E6E2D6` | Muted badges, secondary pill backgrounds |
| `--bm-border-subtle` | `#DDD8CA` | Hairline dividers, card borders |
| `--bm-border-strong` | `#B8B1A0` | Input borders, table rules, focus-adjacent edges |

### Ink (Typography)
| Token | Value | Contrast on `#FFFFFF` / `#F7F5EF` | Role |
| --- | --- | --- | --- |
| `--bm-ink-primary` | `#17221D` | 15.8:1 / 14.5:1 | Headings, primary copy |
| `--bm-ink-secondary` | `#3E4D46` | 8.7:1 / 8.0:1 | Body paragraphs, descriptions |
| `--bm-ink-muted` | `#5B6B63` | 5.5:1 / 5.0:1 | Captions, metadata, timestamps |
| `--bm-ink-inverse` | `#F7F5EF` | 14.5:1 on primary | Text on dark forest surfaces |

### Brand (Leyte Canopy Green)
| Token | Value | Role |
| --- | --- | --- |
| `--bm-brand-primary` | `#1B4D3E` | Primary buttons, active navigation, brand mark |
| `--bm-brand-primary-hover` | `#143B2F` | Primary hover state |
| `--bm-brand-soft` | `#E4EFEA` | Active pill tint, subtle brand callout |
| `--bm-brand-border` | `#9EC0B3` | Brand callout / active pill border |

### Semantic Status
| Token | Value | Soft Fill | Role |
| --- | --- | --- | --- |
| `--bm-status-active` | `#1E6B47` | `#E4F3EC` | Active live feature / verified state |
| `--bm-status-planned` | `#8A5300` | `#FDF3E1` | Planned / post-launch disclosure, Sensitive Record notice |
| `--bm-status-danger` | `#9B2C2C` | `#FDECEC` | Destructive action, hard-deletion callout |
| `--bm-focus-ring` | `#0F6E56` | — | 2px outline with 2px offset on `:focus-visible` |

---

## 3. Typography

### Font Stacks
- **Display / Headings (`--bm-font-display`):** `Georgia, 'Iowan Old Style', 'Palatino Linotype', 'Book Antiqua', serif` — editorial authority with zero external font-CDN tracking (strictly privacy-first: no third-party Google Fonts requests).
- **UI & Body (`--bm-font-sans`):** `system-ui, -apple-system, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif` — crisp legibility across desktop and mobile without network font requests.
- **Monospace (`--bm-font-mono`):** `ui-monospace, 'SFMono-Regular', Menlo, Consolas, 'Liberation Mono', monospace` — storage keys (`biomap_cookie_consent`), policy versions (`v1.0`), table names, and coordinates.

> **Privacy Note:** Using system editorial stacks avoids leaking visitor IP addresses to third-party font CDNs (such as Google Fonts), keeping third-party disclosures minimal and truthful.

### Type Scale
| Token | Size | Line Height | Usage |
| --- | --- | --- | --- |
| `--bm-text-xs` | `0.75rem` (12px) | `1.4` | Badges, legal metadata, uppercase eyebrows |
| `--bm-text-sm` | `0.875rem` (14px) | `1.5` | Footer links, table cells, captions |
| `--bm-text-base` | `1rem` (16px) | `1.65` | Body copy, policy paragraphs |
| `--bm-text-lg` | `1.125rem` (18px) | `1.55` | Lead paragraphs, card titles |
| `--bm-text-xl` | `1.375rem` (22px) | `1.35` | Section headings (`h2` in policies) |
| `--bm-text-2xl` | `1.875rem` (30px) | `1.2` | Page headings (`h1` on compliance pages) |
| `--bm-text-3xl` | `clamp(2rem, 4vw, 2.75rem)` | `1.12` | Hero display heading |

---

## 4. Spacing, Layout & Radii

### Spacing Scale (`4px` base unit)
- `--bm-space-1`: `0.25rem` (4px)
- `--bm-space-2`: `0.5rem` (8px)
- `--bm-space-3`: `0.75rem` (12px)
- `--bm-space-4`: `1rem` (16px)
- `--bm-space-5`: `1.25rem` (20px)
- `--bm-space-6`: `1.5rem` (24px)
- `--bm-space-8`: `2rem` (32px)
- `--bm-space-10`: `2.5rem` (40px)
- `--bm-space-12`: `3rem` (48px)
- `--bm-space-16`: `4rem` (64px)

### Layout Measures
- `--bm-container-max`: `72rem` (1152px) — global shell, navbar, footer, landing grid
- `--bm-prose-max`: `46rem` (736px / ~68–75ch) — compliance reading column
- `--bm-nav-height`: `4rem` (64px) — sticky top navigation bar

### Radii & Elevation
- `--bm-radius-sm`: `0.375rem` (6px) — badges, code chips, compact controls
- `--bm-radius-md`: `0.625rem` (10px) — buttons, inputs, callouts
- `--bm-radius-lg`: `1rem` (16px) — cards, legal paper panels, modals
- `--bm-radius-pill`: `9999px` — status pills, toggle switches
- `--bm-shadow-sm`: `0 1px 2px rgba(23, 34, 29, 0.06)`
- `--bm-shadow-md`: `0 8px 24px rgba(23, 34, 29, 0.08)`
- `--bm-shadow-lg`: `0 20px 48px rgba(23, 34, 29, 0.16)`

---

## 5. Base Components

1. **Navigation Bar (`SiteHeader`)**
   - Full-width sticky bar (`--bm-nav-height`), `--bm-bg-surface` with hairline bottom border.
   - **Left:** BioMap Leyte SVG emblem (leaf + map-pin motif in `--bm-brand-primary`) + product name (`BioMap Leyte`) wrapped in a single `<NuxtLink to="/">` home link.
   - **Right:** Lightweight navigation links to the compliance center (Privacy, Terms, Cookies, Data Deletion) that wrap gracefully on small screens.

2. **Footer (`SiteFooter`)**
   - Rendered on every page via the shared shell.
   - Contains product summary, compliance links (`/privacy`, `/terms`, `/cookies`, `/data-deletion`), a **Manage Cookies** button that opens the cookie preferences modal, Data Protection Contact email, and copyright (`© Makersphere. BioMap Leyte.`).

3. **Compliance Layout (`layouts/compliance.vue`)**
   - Shared across `/privacy`, `/terms`, `/cookies`, and `/data-deletion`; opens without signing in.
   - Displays a compliance sidebar / horizontal tab strip linking all four legal documents, a consistent document header (eyebrow, title, policy version, effective date, Data Protection Contact), and a constrained prose container (`--bm-prose-max`) on `--bm-bg-surface`.

4. **Button (`bm-btn`)**
   - Variants: `primary` (`--bm-brand-primary`), `secondary` (surface with `--bm-border-strong`), `ghost` (transparent with subtle hover), `danger` (`--bm-status-danger`).
   - Minimum hit target `40px` height; crisp `:focus-visible` ring.

5. **Status Badge (`bm-badge`)**
   - Pill indicator for disclosure accuracy:
     - `active` (`--bm-status-active` on `--bm-status-active-soft`) — active in the live web app today.
     - `planned` (`--bm-status-planned` on `--bm-status-planned-soft`) — specified in `business-logic-v1.1.md` / `v1.0.0.sql`, activated when Contributor accounts and submissions launch.
     - `danger` (`--bm-status-danger` on `--bm-status-danger-soft`) — hard-deleted on erasure.

6. **Callout (`bm-callout`)**
   - Left-accented (`4px`) notice box for key legal highlights (e.g., RA 10173 rights, `~5 km` Sensitive Record masking, hard-deleted vs. anonymized erasure rules).

7. **Data Table (`bm-table`)**
   - Responsive horizontal scroll wrapper for inventories: browser storage keys, server-recorded datasets, retention schedule, and third-party processors. Uses monospace chips for keys and table names.

8. **One-Time Cookie Notice (`CookieNotice`)**
   - Fixed bottom banner shown only when no current `biomap_cookie_consent` choice is stored.
   - Three actions: **Accept All**, **Essential Only**, and **Manage Cookies**.

9. **Manage Cookies Modal (`CookiePreferencesModal`)**
   - Accessible dialog (`role="dialog"`, `aria-modal="true"`, `Escape` to close) opened from the cookie notice or footer.
   - Displays **Strictly Necessary** (always enabled, locked) and **Preferences** (optional toggle, default off), with Save Preferences, Essential Only, and Accept All actions.

---

## 6. Nuxt & Flask Integration Guidelines

- **Nuxt 4 (`sentinel-web`):**
  - Load `~/assets/css/tokens.css` before `~/assets/css/main.css` in `nuxt.config.ts` so every page, layout, and Vue SFC inherits the same `--bm-*` custom properties.
  - Prerender static/public routes (`/`, `/privacy`, `/terms`, `/cookies`, `/data-deletion`) at build time and keep Nitro server routes minimal (such as `/api/health`) to stay well under Vercel Hobby's 10-second function timeout.
  - Keep Cookie Consent persistence behind one async seam (`app/utils/cookieConsent.ts`) so migrating from browser `localStorage` to a future `sentinel-api` endpoint requires zero component changes.
- **Flask (`sentinel-api`):**
  - `sentinel-api` serves JSON responses in the `{ data, feedback: { opCode, message } }` envelope over strict CORS allowlists (`CORS_ALLOWED_ORIGINS`) with Bearer token authentication.
  - Future form banners, empty states, and error callouts in `sentinel-web` should render `feedback.message` using `.bm-callout` semantic variants (`active`, `planned`, `danger`) without exposing raw stack traces or tokens.
