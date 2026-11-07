# System Architecture & Design System

## 1. Modular Monolith Architecture
```
src/
├── app/
│   ├── (public)/          # Public routes: "/" and "/contact"
│   ├── admin/             # CMS admin control plane (protected by requireAdmin)
│   ├── api/               # API routes (healthz, readyz, auth endpoints)
│   ├── styleguide/        # Dev-only visual QA bench
│   ├── layout.tsx         # Root layout with fonts, atmosphere & providers
│   ├── not-found.tsx      # Glitch mono 404 page
│   └── error.tsx          # Fault-tolerant error boundary
├── core/
│   ├── config/            # Zod-validated environment config
│   ├── db/                # Prisma singleton instance
│   ├── auth/              # Better Auth integration & requireAdmin helper
│   ├── storage/           # StorageDriver interface & LocalStorageDriver
│   ├── logging/           # Structured logging
│   └── audit/             # Transactional audit logging
├── modules/
│   ├── settings/          # SiteSettings repositories & services
│   ├── projects/          # Projects & case-study repositories & services
│   ├── content/           # Stack items, capabilities, FAQs, testimonials
│   ├── contact/           # Consultation request processing & honeypot
│   └── media/             # Media upload handling & metadata persistence
└── shared/
    ├── components/
    │   ├── atmosphere/    # Grain (SVG turbulence), RedGrid (radial wireframe)
    │   ├── cursor/        # CursorProvider (dot 6px, ring 34px, rAF lerp .18)
    │   ├── scroll/        # LenisProvider (smooth scroll & anchor link intercept)
    │   ├── preloader/     # Preloader (monogram, 0->100 counter, clip-path curtain exit)
    │   └── shell/         # SiteNav, SiteFooter, TimeClock, PageTransition, SkipLink
    └── motion/            # RevealLines, ScrambleText, ClipReveal, Magnetic, Marquee, CountUp, SectionLabel, HairlineCard
```

## 2. Design System & Motion Specification

### Token Table
| Token Name | Value | Purpose |
| :--- | :--- | :--- |
| `ink-950` | `#050505` | Deepest background / Preloader backdrop |
| `ink-900` | `#0A0A0A` | Canvas background / Default viewport |
| `ink-800` | `#141414` | Hairline card surfaces / Modals |
| `ink-700` | `#1C1C1C` | Elevated UI surfaces / Inputs |
| `hairline` | `rgba(255,255,255,.08)` | 1px border dividers / Card borders |
| `hairline-bright` | `rgba(255,255,255,.18)` | Hover / active hairline borders |
| `bone` | `#EDEAE6` | Primary high-contrast typography |
| `muted` | `#9A938E` | Secondary body text & micro labels |
| `crimson-400` | `#FF6A55` | Accent highlights & badges |
| `crimson-500` | `#E2372B` | Brand signature & active glow |
| `crimson-600` | `#B92B20` | Primary interactive buttons |
| `crimson-950` | `#2A0B09` | Radial ambient glow backdrop |
| `font-display` | `Inter Tight` | Headlines & display typography |
| `font-mono` | `JetBrains Mono` | Tabular metrics & micro labels |
| `ease-expo` | `cubic-bezier(0.16, 1, 0.3, 1)` | Cinematic spring/easing curve |

### Primitive Catalog
- **`RevealLines`**: Splits content into overflow-hidden line masks, sliding up (`y: 110% -> 0%`) with staggered delay.
- **`ScrambleText`**: Hacker/cybernetic text decode sequence, progressively revealing text and terminating cleanly.
- **`ClipReveal`**: Curtain reveal via `clip-path: inset(100% 0 0 0) -> inset(0 0 0 0)` accompanied by image scale decompression (`1.15 -> 1.0`).
- **`Magnetic`**: Pulls interactive CTAs up to ±12px toward the pointer using spring physics, returning smoothly to center on mouseleave.
- **`Marquee`**: GPU-accelerated CSS keyframe ticker with duplicated track, edge mask gradients, and pause-on-hover.
- **`CountUp`**: Tabular mono metric ticker incrementing with expo easing once in viewport.
- **`SectionLabel`**: Micro-typography badge (`JetBrains Mono 10px uppercase tracking-[0.35em]`) with leading `//` prefix.
- **`HairlineCard`**: Rounded-2xl card with 1px hairline border, inner radial glow, and smooth hover crimson transition.
- **`Grain`**: Ultra-subtle film grain overlay using SVG `feTurbulence`.
- **`RedGrid`**: 72px red wireframe grid motif with radial mask.
- **`CursorProvider`**: Custom cursor with 6px dot, 34px ring, rAF lerp 0.18, and `data-cursor` modes (`default`, `link`, `view`, `drag`, `hidden`).
- **`LenisProvider`**: Smooth scrolling engine with anchor click interception and reduced-motion bypass.
- **`Preloader`**: Cinematic monogram + counter entry with clip-path curtain exit, persisted in `sessionStorage`.
