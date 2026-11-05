# Cortex OS website

A single-page site for Cortex OS. When someone lands, they see what Cortex does for them right away, in the hero:
- **One promise:** "Your Mac, with a memory."
- **Six benefits:** pick up where you left off, find anything you've seen, keep every promise, hand off the busywork, see how you really work, and stay private by design.
- **The product itself:** each benefit is a tab that switches the real app window just below it.

The page also has **a memory of its own.** Cortex's status item sits in the menu bar at the top right. While someone reads, it notes what they read, click, ask and copy. Clicking it opens a companion panel in the style of WF 09 with the visit log. The page runs everything they type through the same privacy filter the app uses, ends with "Here's where you left off", and welcomes them back on their next visit. Nothing it notes ever leaves their browser.

## Brand: matches the app exactly

- **Logo lockup (WF 10 · Onboarding):** gyrus mark stroked in `#9CA3AF`, then "cortex" in Sora SemiBold `#111827`, then "OS" in Geist Mono Medium.
- **App icon:** the current one from `Sources/CortexApp/Resources/AppIcon-macOS-1024.png`. It's a light `#F3F4F6` squircle with a `#D1D5DB` rim and a `#374151` mark.
- **Colour:** the strict two-colour slate system from `CortexTheme.swift`, with no hue anywhere. The canvas is `#F3F4F6`, surfaces are white, ink is `#374151`, muted is `#9CA3AF`, and headings are `#111827`. The Privacy section is the one dark slate band.
- **Type:** SF Pro Display and SF Pro Text on Macs, falling back to Inter elsewhere. Cortex's own voice (memories, answers) is a serif standing in for the app's New York. It's Instrument Serif, with its digits borrowed from a renamed Source Serif 4 subset because Instrument Serif's "1" reads like an "l".

## What's on the page

| Section | What it does |
| --- | --- |
| Hero | The headline, the one-line promise, and two actions (join the waitlist, or ask Cortex with ⌘K). Below them, the six benefit tabs drive the live app window. The window arrives tilted back and settles flat as you scroll. The tabs autoplay until the visitor touches anything. |
| App window | An interactive replica of all 11 screens and the menu bar companion, built from WF 01–10 and `CortexTheme.swift`. Keys 1–9 match the app's shortcuts. You can check things off, flip switches, drag the timeline and switch agents. |
| Ask | The Command HUD on a desktop, as in WF 08. It types Alex's tracking-link question when scrolled into view, then answers anything about the visit, the docs or the demo day. |
| How it works | Three steps: allow three permissions, work as usual, then ask, resume or hand it off. |
| Privacy (dark) | "Try to leak a secret". The regex patterns are ported 1:1 from `PrivacyFilter.swift`, and every moment of the visit flows through the 5-stage pipeline diagram. |
| Use cases | Six roles, each with a three-beat "day with a memory" story that links back into the app window. |
| Get it | A DMG window with the real app icon, which visitors can drag onto Applications, plus the waitlist. It switches to a real download as soon as you set `downloadUrl`. |
| FAQ | 12 answers grounded in the codebase and spec. |
| Finale | "Here's where you left off": a summary of the visit, the visit as a vault Markdown file, and buttons to share or forget it. |

## Works on every screen

The page is tested at 17 sizes, from a 320px phone to a 3440px ultrawide, with no sideways scrolling at any of them.

- **Phones (under 600px wide):** the app window drops its sidebar and gets a screen picker in its menu bar. Every screen restacks into one column at the app's native 13px text, so nothing is shrunk to fit.
- **Tablets (600 to 1000px):** the app window keeps a slim icon sidebar and reflows each screen to the space.
- **Laptops and desktops:** the app window is the real 1248px layout, scaled to fit. On big displays (1680px and up) the page widens, and the window scales up to 112% so it stays sharp and readable.
- **Short screens and landscape phones:** the hero tightens up, and the visit panel scrolls as one piece so its tools are never cut off.
- **Touch:** keyboard hints are hidden, inputs use 16px text so iOS doesn't zoom, there are no sticky hover states, and the layout respects notches and home indicators.

Two kinds of rules make this work. Container queries in `app-ui.css` reflow the app window by its own width. Media queries in `site.css` handle the page around it. The switch to the reflowing window happens at 1000px, set by `FLUID_BELOW` in `site.js`.

## Run it

Double-click `index.html`, or serve the folder:

```bash
cd Website
python3 -m http.server 8080   # then open http://localhost:8080
```

There's no build step and no dependencies. All fonts are self-hosted, so the page makes zero third-party requests.

## Before you launch

1. **Waitlist.** In `assets/js/config.js`, set `waitlistEndpoint` to a form service URL (Formspree, Getform, Basin, a Google Apps Script web app, or your own API). Until you do, the form shows its success state but **the email isn't saved anywhere.**
2. **Download.** When the .dmg is ready, put it in `downloads/` and set `downloadUrl: "downloads/CortexOS.dmg"`, or use a GitHub Releases URL.
3. **Share previews.** After you deploy, change the `og:image` and `twitter:image` URLs in `index.html` to absolute URLs. Optionally set `shareUrl` in the config too.
4. **Claims to double-check.** Some copy comes from `CORTEX_SYSTEM_SPECIFICATION.md` and the wireframes rather than shipped code:
   - MDM rollout (Jamf, Kandji, Intune) in the Teams use case
   - Agent graduation (98% over 50 runs) and autonomous mode
   - The "GDPR · SOC 2 ready" badge and "CPU 0.4% · 84 MB" on the Privacy screen replica

## Deploy

Upload the folder as-is to any static host: Vercel, Netlify, Cloudflare Pages or GitHub Pages.

## What the page stores about visitors

- **In memory, for the open tab only:** moments such as "Opened Recall in the tour". Anything typed is kept only after the privacy filter has masked it.
- **In `localStorage` (key `cortex.site.memory.v1`):** visit count, last-visit time, last section read, which screens and use cases were opened, a count of masked secrets, and whether the visitor joined the waitlist. **Never** typed text or email addresses.
- **No cookies, no analytics, no network requests.** The only exception is the waitlist form, and only when it's submitted to your endpoint.

## Files

```
Website/
├── index.html                 the whole page
├── assets/
│   ├── css/site.css           marketing layer (CortexTheme slate system)
│   ├── css/app-ui.css         the app replica, scoped under .desk
│   ├── js/config.js           download URL, waitlist endpoint, share URL
│   ├── js/memory.js           the in-browser Cortex: observer, privacy filter, storage
│   ├── js/site.js             benefit tabs, app window, HUD, memory panel, playground, waitlist, finale
│   ├── fonts/                 Sora, Inter, Instrument Serif (+ digit subset), Geist Mono "OS" subset, all SIL OFL
│   └── img/                   app icon (from the app's Resources), slate mark, favicon, og-image.png (1200×630)
└── downloads/                 drop CortexOS.dmg here
```
