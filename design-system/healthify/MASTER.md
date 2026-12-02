# Design System Master File

> **LOGIC:** When building a specific page, first check `design-system/pages/[page-name].md`.
> If that file exists, its rules **override** this Master file.
> If not, strictly follow the rules below.

---

**Project:** Healthify
**Generated:** 2026-12-02 12:23:01
**Category:** Healthcare App
**Token files:** `tokens.json` (W3C Design Tokens Community Group JSON).
Token files are master-level only; `--page` overrides do not emit tokens.
**Design Dials:** Motion 4/10 (Standard) | Density 5/10 (Standard)

---

## Global Rules

### Color Palette

| Role | Hex | CSS Variable |
|------|-----|--------------|
| Primary | `#0891B2` | `--color-primary` |
| On Primary | `#000000` | `--color-on-primary` |
| Secondary | `#22D3EE` | `--color-secondary` |
| On Secondary | `#0F172A` | `--color-on-secondary` |
| Accent/CTA | `#059669` | `--color-accent` |
| On Accent/CTA | `#000000` | `--color-on-accent` |
| Background | `#ECFEFF` | `--color-background` |
| Foreground | `#164E63` | `--color-foreground` |
| Card | `#FFFFFF` | `--color-card` |
| Card Foreground | `#164E63` | `--color-card-foreground` |
| Muted | `#E8F1F6` | `--color-muted` |
| Muted Foreground | `#475569` | `--color-muted-foreground` |
| Border | `#A5F3FC` | `--color-border` |
| Destructive | `#DC2626` | `--color-destructive` |
| On Destructive | `#FFFFFF` | `--color-on-destructive` |
| Ring | `#0891B2` | `--color-ring` |

**Color Notes:** Calm cyan + health green

### Typography

- **Heading Font:** Atkinson Hyperlegible
- **Body Font:** Atkinson Hyperlegible
- **Mood:** accessible, readable, inclusive, WCAG, dyslexia-friendly, clear
- **Google Fonts:** [Atkinson Hyperlegible + Atkinson Hyperlegible](https://fonts.googleapis.com/css2?family=Atkinson+Hyperlegible:wght@400;700&display=swap)

**CSS Import:**
```css
@import url('https://fonts.googleapis.com/css2?family=Atkinson+Hyperlegible:wght@400;700&display=swap');
```

### Spacing Variables

*Density: 5/10 — Standard*

| Token | Value | Usage |
|-------|-------|-------|
| `--space-xs` | `4px` / `0.25rem` | Tight gaps |
| `--space-sm` | `8px` / `0.5rem` | Icon gaps, inline spacing |
| `--space-md` | `16px` / `1rem` | Standard padding |
| `--space-lg` | `24px` / `1.5rem` | Section padding |
| `--space-xl` | `32px` / `2rem` | Large gaps |
| `--space-2xl` | `48px` / `3rem` | Section margins |
| `--space-3xl` | `64px` / `4rem` | Hero padding |

### Shadow Depths

| Level | Value | Usage |
|-------|-------|-------|
| `--shadow-sm` | `0 1px 2px rgba(0,0,0,0.05)` | Subtle lift |
| `--shadow-md` | `0 4px 6px rgba(0,0,0,0.1)` | Cards, buttons |
| `--shadow-lg` | `0 10px 15px rgba(0,0,0,0.1)` | Modals, dropdowns |
| `--shadow-xl` | `0 20px 25px rgba(0,0,0,0.15)` | Hero images, featured cards |

---

## Component Specs

### Buttons

```css
/* Primary Button */
.btn-primary {
  background: #059669;
  color: #000000;
  padding: 12px 24px;
  border-radius: 8px;
  font-weight: 600;
  transition: all 200ms ease;
  cursor: pointer;
}

.btn-primary:hover {
  opacity: 0.9;
  transform: translateY(-1px);
}

/* Secondary Button */
.btn-secondary {
  background: transparent;
  color: #164E63;
  border: 2px solid #0891B2;
  padding: 12px 24px;
  border-radius: 8px;
  font-weight: 600;
  transition: all 200ms ease;
  cursor: pointer;
}
```

### Cards

```css
.card {
  background: #ECFEFF;
  border-radius: 12px;
  padding: 24px;
  box-shadow: var(--shadow-md);
  transition: all 200ms ease;
  cursor: pointer;
}

.card:hover {
  box-shadow: var(--shadow-lg);
  transform: translateY(-2px);
}
```

### Inputs

```css
.input {
  padding: 12px 16px;
  border: 1px solid #E2E8F0;
  border-radius: 8px;
  font-size: 16px;
  transition: border-color 200ms ease;
}

.input:focus {
  border-color: #0891B2;
  outline: none;
  box-shadow: 0 0 0 3px #0891B220;
}
```

### Modals

```css
.modal-overlay {
  background: rgba(0, 0, 0, 0.5);
  backdrop-filter: blur(4px);
}

.modal {
  background: white;
  border-radius: 16px;
  padding: 32px;
  box-shadow: var(--shadow-xl);
  max-width: 500px;
  width: 90%;
}
```

---

## Style Guidelines

**Style:** Neumorphism

**Keywords:** Soft UI, embossed, debossed, convex, concave, light source, subtle depth, rounded (12-16px), monochromatic

**Best For:** Health/wellness apps, meditation platforms, fitness trackers, minimal interaction UIs

**Key Effects:** Soft box-shadow (multiple: -5px -5px 15px, 5px 5px 15px), smooth press (150ms), inner subtle shadow

### Page Pattern

**Pattern Name:** Hero + Testimonials + CTA

- **Conversion Strategy:** Social proof before CTA. Use a concise set of verified testimonials with photo, name, and role. CTA after social proof. Provide previous/next and pause controls; stop rotation on focus, hover, and reduced motion; announce slide position. Previous/next buttons and keyboard controls must expose every slide without dragging.
- **CTA Placement:** Hero (sticky) + Post-testimonials
- **Section Order:** Hero > Problem statement > Solution overview > Testimonials carousel > CTA

---

## Motion

**Stagger List** (Standard) — Trigger: load or scroll | Duration: 300-450ms | Easing: `back.out(1.4)`

```js
gsap.from('.grid-item', { opacity: 0, scale: 0.92, y: 16, duration: 0.4, stagger: { each: 0.06, from: 'start', grid: 'auto' }, ease: 'back.out(1.4)' });
```

**Framework notes:** grid: 'auto' lets GSAP infer rows/columns from a CSS grid layout for a natural wave stagger; Use matchMedia('(prefers-reduced-motion: reduce)') to skip non-essential motion and render the final state immediately

- ✅ Combine with from: 'center' for a bento-grid layout to draw the eye inward first
- ❌ Don't use back.out on dense data tables; the overshoot reads as sloppy on informational UI
- ⚡ Group DOM writes; avoid interleaving layout reads (getBoundingClientRect) between staggered tweens

---

## Anti-Patterns (Do NOT Use)

- ❌ Bright neon colors
- ❌ Motion-heavy animations
- ❌ AI purple/pink gradients

### Additional Forbidden Patterns

- ❌ **Emojis as icons** — Use SVG icons (Heroicons, Lucide, Simple Icons)
- ❌ **Missing cursor:pointer** — All clickable elements must have cursor:pointer
- ❌ **Layout-shifting hovers** — Avoid scale transforms that shift layout
- ❌ **Low contrast text** — Maintain 4.5:1 minimum contrast ratio
- ❌ **Instant state changes** — Always use transitions (150-300ms)
- ❌ **Invisible focus states** — Focus states must be visible for a11y

---

## Pre-Delivery Checklist

Before delivering any UI code, verify:

- [ ] No emojis used as icons (use SVG instead)
- [ ] All icons from consistent icon set (Heroicons/Lucide)
- [ ] `cursor-pointer` on all clickable elements
- [ ] Hover states with smooth transitions (150-300ms)
- [ ] Light mode: text contrast 4.5:1 minimum
- [ ] Focus states visible for keyboard navigation
- [ ] `prefers-reduced-motion` respected
- [ ] Responsive: 375px, 768px, 1024px, 1440px
- [ ] No content hidden behind fixed navbars
- [ ] No horizontal scroll on mobile

---

## Penyesuaian Healthify (Flutter / Material 3)

> Bagian ini ditambahkan setelah generate dan **menang atas aturan di atas** bila bertentangan.
> Bagian di atas bersifat web (CSS, cursor, hover, breakpoint desktop); untuk Flutter, ambil token & prinsipnya, bukan sintaks CSS-nya.

**Alasan:** persona utama mencakup Bu Sari (54 th). Prioritas skill #1 (aksesibilitas) dan #2 (target sentuh) diutamakan.

### Gaya: "Accessible & Ethical", bukan Neumorphism
Neumorphism ditandai skill sebagai *accessibility risk: high* (bayangan timbul berkontras rendah). Diganti:
- Kartu Material 3 datar dengan **border 1 px** (`outlineVariant`) + elevasi rendah, radius **16**.
- Kontras teks ≥ 4.5:1, ikon/elemen grafis ≥ 3:1.
- Target sentuh **≥ 48 dp** (PRD bagian 9), jarak antar target ≥ 8 dp.
- Teks isi minimal 16 sp; hormati pengaturan ukuran font sistem (jangan kunci `textScaler`).
- Ikon: Material Symbols (rounded). **Dilarang emoji sebagai ikon.**
- Status tidak boleh hanya mengandalkan warna (selalu ada ikon/teks: "Diminum", "Terlewat").

### Tipografi
Atkinson Hyperlegible (judul & isi) lewat `google_fonts`. Skala: display 40, headline 28, title 20, body 16, label 14.

### Peran warna (hasil cek kontras WCAG)
| Peran M3 | Terang | Gelap | Catatan |
|---|---|---|---|
| primary | `#0E7490` | `#22D3EE` | `#0891B2` (brand) hanya 3.68:1 vs putih → dipakai sebagai warna grafis, bukan teks |
| onPrimary | `#FFFFFF` (5.36) | `#0F172A` (9.88) | |
| primaryContainer | `#CFFAFE` | `#164E63` | |
| tertiary (aksen sehat) | `#047857` | `#34D399` | `#059669` (brand) dipakai untuk ring/grafik |
| onTertiary | `#FFFFFF` (5.48) | `#0F172A` (9.29) | |
| error | `#DC2626` (4.83) | `#F87171` | khusus peringatan (obat terlewat), **bukan** tombol utama |
| surface / background | `#FFFFFF` / `#ECFEFF` | `#1E293B` / `#0F172A` | |
| onSurface | `#164E63` (8.76) | `#E2E8F0` (11.87) | |
| onSurfaceVariant | `#475569` (7.28) | `#94A3B8` (5.71) | teks sekunder |
| outlineVariant | `#A5F3FC` | `#334155` | border kartu |

Warna grafis metrik (ring Skor Sehat, grafik): brand cyan `#0891B2`, hijau `#059669`, + warna per metrik ditentukan di Fase 2 dengan cek kontras ≥ 3:1.

### Motion (skill flutter-animations)
- Animasi implisit dulu (`AnimatedSwitcher`, `TweenAnimationBuilder`); `AnimationController` hanya jika perlu.
- Durasi 200–400 ms, kurva `Curves.easeOutCubic`; keluar lebih cepat dari masuk.
- Wajib cek `MediaQuery.disableAnimationsOf(context)` → tampilkan state akhir langsung.
- Hindari overshoot (`back.out`) di daftar data/riwayat; boleh ringan di ring Skor Sehat.
