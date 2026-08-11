# Asset Management Guide

Complete guide for managing images, icons, fonts, and other static assets in the Prismatic Platform Flowbite component library.

## Asset Organization

```
assets/
├── images/              # Raster images (JPEG, PNG, WebP)
│   ├── hero/           # Hero section images
│   ├── features/       # Feature card images
│   ├── testimonials/   # Testimonial avatars
│   ├── products/       # Product images
│   └── logos/          # Brand logos
├── icons/              # SVG icons
│   ├── ui/            # UI icons (nav, buttons, etc.)
│   ├── features/      # Feature icons
│   ├── social/        # Social media icons
│   └── flags/         # Country flags
└── fonts/              # Custom fonts (WOFF2 preferred)
    ├── inter/         # Inter font family
    ├── poppins/       # Poppins font family
    └── custom/        # Custom fonts
```

## Image Management

### Image Formats

| Format | Best For | Compression | Support |
|--------|----------|------------|---------|
| **WebP** | Modern browsers | 30% smaller | Chrome, Firefox, Edge |
| **JPEG** | Photography | Medium | Universal |
| **PNG** | Graphics, transparency | Large | Universal |
| **AVIF** | Next-gen compression | Best | Recent browsers |
| **SVG** | Icons, logos | Excellent | Universal |

### Recommended Approach: JPEG + WebP

```html
<!-- Use picture element for fallback -->
<picture>
  <source srcset="image.webp" type="image/webp">
  <img src="image.jpg" alt="Description" loading="lazy">
</picture>
```

### Image Optimization

#### Using ImageMagick

```bash
# Convert to WebP
convert input.jpg -quality 80 output.webp

# Convert to multiple formats
convert input.jpg \
  \( -clone 0 -write output.webp \) \
  \( -clone 0 -write output.jpg \) \
  null:

# Batch resize
for img in *.jpg; do
  convert "$img" -resize 1200x800 "resized_$img"
done
```

#### Using FFmpeg

```bash
# Create WebP from JPEG
ffmpeg -i input.jpg -q:v 80 output.webp

# Create thumbnails
ffmpeg -i input.jpg -vf scale=400:300 thumbnail.jpg
```

#### Online Tools

- **TinyPNG/TinyJPG** — https://tinypng.com/
- **ImageOptim** — https://imageoptim.com/
- **Squoosh** — https://squoosh.app/

### Responsive Images

```html
<!-- Srcset for different screen sizes -->
<img 
  src="image-medium.jpg"
  srcset="
    image-small.jpg 600w,
    image-medium.jpg 1000w,
    image-large.jpg 1400w
  "
  sizes="(max-width: 640px) 100vw, (max-width: 1024px) 80vw, 1000px"
  alt="Responsive image"
  loading="lazy"
>
```

### Lazy Loading

```html
<!-- Native lazy loading -->
<img src="image.jpg" alt="Description" loading="lazy">

<!-- For better control, use Intersection Observer -->
<img src="placeholder.jpg" data-src="actual-image.jpg" alt="Description">
```

JavaScript:
```javascript
const observer = new IntersectionObserver((entries) => {
  entries.forEach(entry => {
    if (entry.isIntersecting) {
      const img = entry.target;
      img.src = img.dataset.src;
      observer.unobserve(img);
    }
  });
});

document.querySelectorAll('img[data-src]').forEach(img => {
  observer.observe(img);
});
```

## Icon Management

### SVG Icons (Recommended)

Store SVG icons inline or as files:

```html
<!-- Inline SVG -->
<svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z"></path>
</svg>

<!-- SVG File -->
<img src="assets/icons/search.svg" alt="Search icon" class="w-6 h-6">
```

### Icon Libraries

Use free icon libraries instead of creating custom:

**Recommended:**
- **Heroicons** — https://heroicons.com/ (Used in Flowbite)
- **Feather Icons** — https://feathericons.com/
- **Material Icons** — https://fonts.google.com/icons
- **FontAwesome** — https://fontawesome.com/

### Using Heroicons via CDN

```bash
# No installation needed, use from CDN
# Or npm install heroicons
npm install heroicons
```

```html
<!-- Import from npm -->
<script type="module">
  import { PencilIcon } from 'heroicons/24/outline';
  // Use in components
</script>
```

### SVG Sprites

Combine multiple SVGs into a single file:

```html
<!-- svg-sprite.svg -->
<svg style="display:none">
  <symbol id="icon-search" viewBox="0 0 24 24">
    <path d="..."></path>
  </symbol>
  <symbol id="icon-menu" viewBox="0 0 24 24">
    <path d="..."></path>
  </symbol>
</svg>

<!-- Usage -->
<svg class="w-6 h-6" fill="currentColor">
  <use xlink:href="svg-sprite.svg#icon-search"></use>
</svg>
```

## Font Management

### System Fonts (Recommended)

Use system fonts for best performance:

```css
body {
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, sans-serif;
}
```

### Google Fonts

```html
<!-- Preconnect for faster loading -->
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>

<!-- Import fonts -->
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700&family=Poppins:wght@600;700&display=swap" 
      rel="stylesheet"
      integrity="sha384-..." 
      crossorigin="anonymous">
```

```css
/* Use fonts */
body {
  font-family: 'Inter', sans-serif;
}

h1, h2, h3 {
  font-family: 'Poppins', sans-serif;
}
```

### Self-Hosted Fonts

```css
@font-face {
  font-family: 'CustomFont';
  src: url('fonts/custom-font.woff2') format('woff2'),
       url('fonts/custom-font.woff') format('woff');
  font-display: swap; /* Show fallback while loading */
}
```

```html
<!-- Preload critical fonts -->
<link rel="preload" href="fonts/custom-font.woff2" as="font" type="font/woff2" crossorigin>
```

### Font Display Strategies

```css
/* Swap - show fallback immediately, then swap when loaded (best for body text) */
@font-face {
  font-display: swap;
}

/* Block - hide text 3s, then show with fallback if still loading (worst) */
@font-face {
  font-display: block;
}

/* Fallback - hide 100ms, then show fallback. Swap for 3s. (good balance) */
@font-face {
  font-display: fallback;
}

/* Optional - hide 100ms, then show fallback. No swap. (best for uncommon fonts) */
@font-face {
  font-display: optional;
}
```

## Performance Optimization

### Image Loading Priority

```html
<!-- Critical images: load immediately -->
<img src="hero-image.jpg" alt="Hero" loading="eager">

<!-- Non-critical images: lazy load -->
<img src="feature-image.jpg" alt="Feature" loading="lazy">
```

### Critical Resource Hints

```html
<!-- Preload critical resources -->
<link rel="preload" href="css/custom.css" as="style">
<link rel="preload" href="js/main.js" as="script">

<!-- Prefetch non-critical resources -->
<link rel="prefetch" href="components.html">
<link rel="prefetch" href="assets/images/feature.jpg">

<!-- DNS prefetch for external resources -->
<link rel="dns-prefetch" href="https://cdn.jsdelivr.net">

<!-- Preconnect for better connection -->
<link rel="preconnect" href="https://fonts.googleapis.com">
```

### Caching Strategy

```nginx
# Nginx: Cache images, fonts, CSS, JS for 30 days
location ~* \.(jpg|jpeg|png|gif|ico|css|js|woff|woff2|ttf|eot)$ {
  expires 30d;
  add_header Cache-Control "public, immutable";
}

# HTML: Don't cache (always check for updates)
location ~* \.html?$ {
  expires 1h;
  add_header Cache-Control "public, must-revalidate";
}
```

### Asset Versioning

```html
<!-- Add hash for cache busting -->
<link rel="stylesheet" href="css/custom.css?v=abc123">
<script src="js/main.js?v=abc123"></script>

<!-- Or use build tools (Webpack, Vite) to auto-version -->
```

## CDN Integration

### Using jsDelivr for Assets

```html
<!-- CDN for images stored on GitHub -->
<img src="https://cdn.jsdelivr.net/gh/username/repo@main/assets/images/logo.png" alt="Logo">

<!-- CDN for npm packages -->
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@5.0.0/dist/css/bootstrap.min.css">
```

### CloudFlare Images

```html
<!-- Automatic optimization with CloudFlare -->
<img src="https://yourcdn.com/cdn-cgi/image/width=400,quality=85/image.jpg" alt="Optimized">
```

### AWS CloudFront

```bash
# Upload to S3
aws s3 sync ./assets s3://my-bucket/assets/

# Create CloudFront distribution pointing to S3
# Access via: https://d123456.cloudfront.net/assets/image.jpg
```

## Asset Checklist

### Before Deployment

- [ ] All images optimized (compressed, right format)
- [ ] WebP versions created for modern browsers
- [ ] Responsive images configured (srcset, sizes)
- [ ] Lazy loading enabled for below-fold images
- [ ] Fonts preloaded (critical fonts only)
- [ ] Icons converted to SVG or sprite
- [ ] Alt text added to all images
- [ ] SRI hashes verified for external resources
- [ ] Cache headers configured
- [ ] CDN configured (optional)
- [ ] Asset versioning implemented
- [ ] Lighthouse audit passing

### Performance Targets

- **Largest Contentful Paint (LCP)**: < 2.5s
- **Image File Size**: < 500KB (optimized)
- **Font Load Time**: < 100ms
- **Total Assets Size**: < 2MB

## Example Asset Structure

```
assets/
├── images/
│   ├── hero/
│   │   ├── hero-banner.jpg           (1920x1080, 250KB)
│   │   ├── hero-banner.webp          (1920x1080, 150KB)
│   │   └── hero-banner-mobile.jpg    (640x480, 80KB)
│   ├── features/
│   │   ├── feature-1.jpg
│   │   ├── feature-1.webp
│   │   └── feature-1-thumb.jpg
│   ├── testimonials/
│   │   ├── avatar-1.jpg
│   │   ├── avatar-1.webp
│   │   └── avatar-1-thumb.jpg
│   └── logos/
│       ├── logo-white.svg
│       ├── logo-dark.svg
│       └── logo-color.svg
├── icons/
│   ├── ui/
│   │   ├── search.svg
│   │   ├── menu.svg
│   │   └── close.svg
│   ├── features/
│   │   ├── lightning.svg
│   │   ├── shield.svg
│   │   └── users.svg
│   ├── social/
│   │   ├── twitter.svg
│   │   ├── linkedin.svg
│   │   └── github.svg
│   └── svg-sprite.svg  (combined)
└── fonts/
    ├── inter/
    │   ├── inter-400.woff2
    │   ├── inter-600.woff2
    │   └── inter-700.woff2
    └── poppins/
        ├── poppins-600.woff2
        └── poppins-700.woff2
```

## Tools & Resources

### Image Optimization

- **ImageOptim** — macOS image optimizer
- **Squoosh** — Google's online tool
- **TinyPNG** — PNG/JPEG compression
- **FFmpeg** — Video/image conversion

### Icon Tools

- **Figma** — Design and export SVGs
- **Inkscape** — Free SVG editor
- **SVGO** — SVG optimization

### Performance Analysis

- **Lighthouse** — Chrome DevTools
- **WebPageTest** — Detailed analysis
- **GTmetrix** — Performance monitoring
- **Google PageSpeed Insights** — Mobile optimization

### CDN Services

- **jsDelivr** — Fast, free CDN
- **Cloudflare** — Image optimization + CDN
- **AWS CloudFront** — Enterprise CDN
- **Bunny CDN** — Affordable, fast

---

**Last Updated**: 2026-06-15
