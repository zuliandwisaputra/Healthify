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

### Gaya: "Daun" (Opsi E), prinsip tetap "Accessible & Ethical"
Dipilih pemilik pada 4 Des 2026 setelah membandingkan beberapa mockup
(menggantikan gaya kartu datar cyan dan percobaan "Kaca iOS").
Neumorphism tetap tidak dipakai (*accessibility risk: high*).
- **Header hijau melengkung** (`LeafHeader`): gradasi hutan `#1F5C46 → #17493A`,
  sudut bawah 40, hiasan daun lime transparan. Teks/ikon di atasnya putih.
  Layar tab memakai `AppPage(headerStatusBar: true)` agar status bar tetap
  hijau (ikon putih terbaca) saat isi digulir.
- **Latar krem** `#F7F5EE`, **kartu putih** ber-border 1 px `#ECE8DC`, radius **24**
  (bentuk *superellipse*). Kartu penting (obat berikutnya) boleh naik menimpa
  header (`OverlapUp`) dengan bayangan hijau tipis.
- **Aksen lime** `#D9F99D` hanya untuk sorotan kecil: ring Skor Sehat, pill
  status, hari terpilih, tombol di atas header. Teks di atas lime `#1A2E05`.
- **Tab bar putih melayang** (`AppTabBar`): tab aktif = pill hijau muda
  `#DCEFD9` + ikon terisi + label tebal (bukan warna saja). Label dibatasi
  130% agar bar tidak pecah.
- Kontras teks ≥ 4.5:1, ikon/elemen grafis ≥ 3:1 (dikunci `test/app/theme_test.dart`).
- Target sentuh **≥ 48 dp** (PRD bagian 9), jarak antar target ≥ 8 dp.
- Hormati pengaturan ukuran font sistem (jangan kunci `textScaler`), diuji 130%.
- Ikon: Material Symbols (rounded). **Dilarang emoji sebagai ikon.**
- Status tidak boleh hanya mengandalkan warna (selalu ada ikon/teks: "Diminum", "Terlewat").

### Logo
Tiga lingkaran bertumpuk ("bloom", `BloomPainter` di `lib/widgets/brand_mark.dart`)
= kebiasaan sehat + orang tersayang yang saling terhubung. **Bukan hati/salib**
agar tidak terasa seperti aplikasi medis. Versi utama: bloom hijau hutan di
lingkaran lime; versi ubin: bloom lime di kotak hijau hutan.

### Tipografi
**Plus Jakarta Sans** (SIL OFL, dibundel di `assets/fonts`, subset Latin,
bobot 400–800). Huruf geometris yang ramah; angka besar memakai w800.
Skala: display 42/32, headline 26/21, title 19/16/14, body 16/15, label 16/13/11.5.
Letter-spacing diatur eksplisit (judul negatif, teks kecil 0), bukan bawaan M3.

### Peran warna (hasil cek kontras WCAG)
| Peran | Terang | Gelap | Catatan |
|---|---|---|---|
| primary / tombol utama | `#1F5C46` (putih di atasnya 7.84) | `#D9F99D` (teks `#1A2E05`, 12.52) | |
| background | `#F7F5EE` | `#0D1411` | krem / hijau sangat gelap |
| card / surface | `#FFFFFF` | `#16201B` | border `#ECE8DC` / `#24302A` |
| label (teks utama) | `#17352A` (13.3) | `#EEF3EF` (14.88) | |
| label2 (teks sekunder) | `#5B6B63` (5.63 di kartu, 5.16 di krem) | `#A3B5AB` (7.76) | |
| onHeader2 | `#BFD8C8` (5.18 di header) | sama | teks kecil di header |
| selectedPill | `#DCEFD9` (teks `#1F5C46`, 6.5) | `#29473A` (teks lime, 8.75) | tab aktif |
| error | `#BE123C` | `#FDA4AF` | khusus peringatan, **bukan** tombol utama |

Warna metrik (grafis ≥ 3:1 / teks ≥ 4.5:1 terhadap kartu putih):
langkah `#EA580C`/`#C2410C`, air `#0284C7`/`#0369A1`, tidur `#7C3AED`/`#6D28D9`,
mood `#D97706`/`#B45309`, obat `#E11D48`/`#BE123C`, sehat `#2F7D5A`/`#2A7353`.
Versi gelap ada di `AppPalette.dark` (`lib/app/theme.dart`).

### Komponen Flutter (`lib/widgets/surface.dart`)
| Komponen | Pakai untuk |
|---|---|
| `AppPage` | kerangka layar (latar krem, opsi `headerStatusBar`) |
| `LeafHeader` + `HeaderBar` + `HeaderButton` | header hijau layar tab (judul, eyebrow, tombol 48 dp) |
| `OverlapUp` | kartu yang menimpa tepi bawah header |
| `AppCard`, `SectionCard` | kartu putih ber-border |
| `CardList` + `ListRow` | daftar dalam satu kartu dengan pemisah |
| `TintIcon`, `SoftBar`, `SectionHeader` | ikon berlatar warna, batang progres, judul bagian |
| `pagePadding` / `bodyPadding` | padding isi yang memperhitungkan status bar & tab bar melayang |

Sub-layar (form, riwayat, kartu darurat) memakai `Scaffold` + `AppBar` biasa;
tampilannya ikut tema. Daftar di sub-layar wajib memakai `pagePadding(...)`
agar tombol terakhir tidak tertutup tab bar.

### Motion (skill flutter-animations)
- Animasi implisit dulu (`AnimatedSwitcher`, `TweenAnimationBuilder`); `AnimationController` hanya jika perlu.
- Durasi 200–400 ms, kurva `Curves.easeOutCubic`; keluar lebih cepat dari masuk.
- Wajib cek `MediaQuery.disableAnimationsOf(context)` → tampilkan state akhir langsung.
- Hindari overshoot (`back.out`) di daftar data/riwayat; boleh ringan di ring Skor Sehat.
