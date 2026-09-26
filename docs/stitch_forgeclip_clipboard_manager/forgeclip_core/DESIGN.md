---
name: ForgeClip Core
colors:
  surface: '#f9f9fe'
  surface-dim: '#d9dade'
  surface-bright: '#f9f9fe'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f3f3f8'
  surface-container: '#ededf2'
  surface-container-high: '#e8e8ed'
  surface-container-highest: '#e2e2e7'
  on-surface: '#1a1c1f'
  on-surface-variant: '#414755'
  inverse-surface: '#2e3034'
  inverse-on-surface: '#f0f0f5'
  outline: '#717786'
  outline-variant: '#c1c6d7'
  surface-tint: '#005bc1'
  primary: '#0058bc'
  on-primary: '#ffffff'
  primary-container: '#0070eb'
  on-primary-container: '#fefcff'
  inverse-primary: '#adc6ff'
  secondary: '#5d5e63'
  on-secondary: '#ffffff'
  secondary-container: '#e0dfe4'
  on-secondary-container: '#626267'
  tertiary: '#745b00'
  on-tertiary: '#ffffff'
  tertiary-container: '#d0a600'
  on-tertiary-container: '#4f3d00'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#d8e2ff'
  primary-fixed-dim: '#adc6ff'
  on-primary-fixed: '#001a41'
  on-primary-fixed-variant: '#004493'
  secondary-fixed: '#e3e2e7'
  secondary-fixed-dim: '#c6c6cb'
  on-secondary-fixed: '#1a1b1f'
  on-secondary-fixed-variant: '#46464b'
  tertiary-fixed: '#ffe08b'
  tertiary-fixed-dim: '#f1c100'
  on-tertiary-fixed: '#241a00'
  on-tertiary-fixed-variant: '#584400'
  background: '#f9f9fe'
  on-background: '#1a1c1f'
  surface-variant: '#e2e2e7'
typography:
  headline-md:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-sm:
    fontFamily: Inter
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '450'
    lineHeight: 20px
  label-caps:
    fontFamily: Inter
    fontSize: 10px
    fontWeight: '700'
    lineHeight: 12px
    letterSpacing: 0.05em
  code-snippet:
    fontFamily: JetBrains Mono
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  unit: 4px
  margin-xs: 8px
  margin-sm: 12px
  margin-md: 16px
  gutter: 12px
  item-padding-v: 10px
  item-padding-h: 14px
---

## Brand & Style

The design system for this utility is built on the philosophy of **Native Integration**. It aims to feel like an inseparable part of the macOS environment—professional, high-performance, and discreet. The brand personality is efficient and reliable, targeting power users and developers who value speed and aesthetic harmony.

The visual style is a refined **Glassmorphism**, leveraging system-level vibrancy and material translucency. It prioritizes clarity through high-quality typography and a structured information hierarchy. The interface utilizes background blurs to maintain context while ensuring the clipboard content remains the focal point. Surfaces are layered to provide a sense of depth, mimicking the physical stack of a clipboard.

## Colors

The palette is anchored by **Forge Blue**, the primary action color used for selections and active states. Functional colors are used sparingly to signal specific item statuses: **Yellow** for pinned entries and **Red** for destructive actions or warnings.

The system supports dynamic switching between light and dark modes. In both modes, the background uses "Sidebar" or "Under Window" materials (vibrancy) rather than flat hex codes. 
- **Primary Text:** High contrast (Black or White) at 85% opacity.
- **Secondary Text:** Mid-range grays at 50-60% opacity.
- **Borders:** Subtle 1px strokes with 10% opacity of the opposing mode’s color to define sections without visual noise.

## Typography

This design system uses **Inter** (as a high-fidelity alternative to SF Pro) for the primary interface and **JetBrains Mono** for technical metadata and code snippets. 

The hierarchy is strictly defined to help users scan large amounts of text quickly:
- **Headlines:** Medium-to-SemiBold weights for item titles.
- **Body:** Regular weight for general content and description.
- **Monospaced:** Used exclusively for hex codes, terminal commands, and code clips to distinguish them from natural language.
- **Label Caps:** Small, bold, uppercase tracking for category headers (e.g., "TEXT", "IMAGE").

## Layout & Spacing

The layout follows a **Fixed-Width Sidebar** or **Compact List** model. It uses a vertical stack approach where each clipboard entry is a self-contained row. 

- **Alignment:** Consistent left-aligned content with a fixed-width action area on the right for icons.
- **Grid:** A 4px baseline grid ensures all elements align rhythmically.
- **Scanning:** 16px horizontal margins provide breathing room from the window edge.
- **Responsiveness:** On mobile/compact views, metadata (date/source) moves below the title; on desktop, it sits at the bottom-right of the item container.

## Elevation & Depth

Hierarchy is established through **Material Layers** rather than heavy shadows:
- **Base Layer:** The background uses a background-blur material (Glassmorphism).
- **Secondary Layer:** Insets like the search bar use a recessed, darker/lighter semi-transparent fill to appear "carved" into the surface.
- **Hover State:** Items utilize a "Tonal Lift"—a subtle white (light mode) or gray (dark mode) overlay at 5-10% opacity to indicate interactivity.
- **Active State:** The primary color is applied as a solid background to the entire item row, with text shifting to white for maximum contrast.

## Shapes

The design system utilizes **Rounded** shapes to align with modern macOS aesthetics. 
- **Containers:** 10px-12px corner radii for the main window and large card-like elements.
- **Inputs:** 8px radii for search bars and text fields to maintain a compact look.
- **Buttons/Chips:** Full pill shapes are used for status indicators, while standard buttons follow the 8px rule.
- **Selection:** Active list highlights use a 6px radius to sit comfortably within the 12px parent margin.

## Components

### List Items
The core component. Features a title (Body-MD), a subtitle/source (Body-SM), and a right-aligned action group. Action icons are 16px and only reveal full opacity on hover to reduce visual clutter.

### Search Bar
A full-width input at the top of the list. It features a subtle "Search" icon prefix and a clear button suffix. Background is semi-transparent with a 1px inner stroke.

### Metadata Badges
Small, monochromatic chips using **Label-Caps**. They denote the type of clip (e.g., URL, COLOR, CODE). They should have a background opacity of 10% of the text color.

### Code Preview
A dedicated container within a list item for monospaced text. It uses a slightly darker/more opaque background than the list item to set it apart as a distinct block of data.

### Interaction States
- **Hover:** 10% overlay opacity.
- **Pressed:** 15% overlay opacity + subtle scale down (99%).
- **Pinned:** Persistent yellow pin icon at 100% opacity, placed at the top-right of the item.