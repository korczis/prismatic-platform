# Post-Deployment Checklist

> **Last Updated**: 2026-06-15 | **Version**: 1.0.0

Use this checklist after each deployment to verify the site is functioning correctly.

## Immediate Verification (5 minutes)

### ☐ Workflow Status
- [ ] GitHub Actions workflow completed successfully (green checkmark)
  - URL: https://github.com/korczis/prismatic-platform/actions/workflows/deploy-promo.yml
- [ ] Check job timing is within normal range (350-450 seconds total)
- [ ] No warnings in workflow logs

### ☐ Live Site Responds
- [ ] Homepage loads: https://prismatic-reality-com.github.io/prismatic-promo/
  - Expected: Hero section with "Prismatic Platform" title
  - Load time: < 2 seconds
- [ ] No HTTP errors (curl returns 200)

### ☐ Critical Pages Accessible
- [ ] `/about/` - About page loads correctly
- [ ] `/lab/` - Lab/glossary section loads
- [ ] `/architecture/umbrella-apps/` - Architecture page loads
- [ ] Navbar navigation works (all links respond with 200)

### ☐ Static Assets Load
- [ ] CSS loads correctly (no missing styles)
  - Check browser DevTools → Network → CSS files
  - `tailwind.css` should be minified (~139 KB)
  - No 404 errors for style files
- [ ] JavaScript loads
  - Alpine.js (3.13.5) initialized
  - No console errors (F12 → Console)
- [ ] Images render
  - Logo, hero image, section images visible
  - No broken image icons

## Functional Testing (15 minutes)

### ☐ Navigation
- [ ] Navbar visible on all pages
- [ ] Active state highlighting works
- [ ] Mobile hamburger menu works (if applicable)
- [ ] Footer links present and functional
- [ ] Breadcrumb navigation (if applicable) accurate

### ☐ SEO Elements
- [ ] Page title displays in browser tab
- [ ] Meta description present (inspect HTML)
- [ ] Open Graph tags present (inspect HTML)
  ```html
  <meta property="og:title" content="...">
  <meta property="og:description" content="...">
  <meta property="og:image" content="...">
  ```
- [ ] Canonical links point to correct URL
- [ ] robots.txt accessible: `/robots.txt`
- [ ] Sitemap accessible: `/sitemap.xml`

### ☐ Content Integrity
- [ ] Homepage content matches source (no truncation)
- [ ] Code snippets render correctly
- [ ] Tables format properly
- [ ] Lists (bullet, numbered) display correctly
- [ ] Links in content are not broken (spot check 5 random)

### ☐ Responsive Design
- [ ] Desktop (1920px): Layout clean, no overlaps
- [ ] Tablet (768px): Responsive breakpoints work
- [ ] Mobile (375px): Single column, readable, accessible
- [ ] No horizontal scroll on mobile
- [ ] Text readable without zoom on mobile

### ☐ Performance
- [ ] Page loads in < 2 seconds (desktop)
- [ ] Mobile performance acceptable (< 3 seconds)
- [ ] No slow script warnings
- [ ] Network waterfall looks reasonable
  - CSS before JavaScript
  - Images lazy-loaded (if configured)

## Browser Compatibility (10 minutes)

Test in at least:
- [ ] Chrome/Edge (Chromium) - Latest
- [ ] Firefox - Latest
- [ ] Safari - Latest (macOS)
- [ ] Safari - Latest (iOS)

For each browser:
- [ ] Site loads completely
- [ ] Navigation functions correctly
- [ ] No console errors
- [ ] Responsive layout works

## Search Engine Verification (10 minutes)

### ☐ Google Search Console
- [ ] Site indexed (https://search.google.com/search-console)
- [ ] No index coverage errors
- [ ] Sitemap submitted and processed
- [ ] No manual actions

### ☐ Bing Webmaster Tools (Optional)
- [ ] Site accessible via Bing
- [ ] Sitemap indexed
- [ ] No crawl errors

### ☐ Robots.txt & Sitemap
- [ ] Robots.txt accessible: `curl https://.../robots.txt`
  ```bash
  # Should contain:
  User-agent: *
  Allow: /
  Sitemap: ...
  ```
- [ ] Sitemap XML valid (https://www.xml-sitemaps.com/validate-xml-sitemap.html)
  - [ ] Proper XML structure
  - [ ] All critical pages included
  - [ ] URLs use correct domain

## Link Validation (15 minutes)

### ☐ Internal Links
- [ ] Cross-references work (e.g., glossary → lab)
- [ ] Navigation links loop back to homepage
- [ ] Breadcrumb links accurate
- [ ] Footer links functional
- [ ] No 404 errors in critical content

### ☐ External Links (Spot Check)
- [ ] GitHub links active
- [ ] Documentation links resolve
- [ ] Social media links correct
- [ ] External resources load

### ☐ Special Links
- [ ] Email links (mailto:) open mail client
- [ ] Phone links (tel:) work on mobile
- [ ] Download links functional

## Analytics & Monitoring (5 minutes)

### ☐ Analytics Setup
- [ ] Analytics enabled (if configured)
- [ ] Tracking pixel firing (check Network tab)
- [ ] No tracking errors in console
- [ ] Google Analytics shows pageview

### ☐ Error Monitoring
- [ ] No error logging in console (F12 → Console)
- [ ] No 500 errors in server logs
- [ ] CDN returning normal status codes (200, 301, 404)

## Rollback Verification (If Needed)

If deployment fails verification:

### ☐ Pre-Rollback
- [ ] Identify last known-good commit SHA
  ```bash
  git -C /path/to/deploy-repo log --oneline | grep "deploy:"
  ```
- [ ] Document what's broken (links, screenshots)
- [ ] Alert team before rolling back

### ☐ Rollback Steps
- [ ] Reset to previous commit
  ```bash
  git reset --hard <previous-sha>
  git push origin main --force-with-lease
  ```
- [ ] Wait 5 minutes for CDN propagation
- [ ] Verify homepage loads correctly
- [ ] File GitHub issue with failure details

### ☐ Post-Rollback
- [ ] Root cause analysis
- [ ] Fix issue in source repo
- [ ] Create hotfix branch
- [ ] Re-test locally before redeploying

## Performance Benchmarks

Reference metrics for comparison (normal range):

```
Load Time (FCP):        0.8 - 1.2s  (First Contentful Paint)
Load Time (LCP):        1.2 - 1.8s  (Largest Contentful Paint)
Interaction Ready (TTI): 1.5 - 2.2s (Time to Interactive)
Total Page Size:        1.2 - 2.0 MB
Images Size:            600 - 900 KB
JavaScript Size:        150 - 250 KB
CSS Size:              130 - 160 KB
```

## Monitoring Setup

### ☐ Uptime Monitoring
- [ ] Set up uptime monitor (UptimeRobot, Datadog, etc.)
  ```
  Check URL: https://prismatic-reality-com.github.io/prismatic-promo/
  Interval: 5 minutes
  Alert: email@example.com
  ```

### ☐ Performance Monitoring
- [ ] Set up page speed monitoring
  - Google PageSpeed Insights (weekly)
  - Lighthouse CI (per build)
- [ ] Track Core Web Vitals
  - LCP (Largest Contentful Paint) < 2.5s
  - FID (First Input Delay) < 100ms
  - CLS (Cumulative Layout Shift) < 0.1

### ☐ CDN Monitoring
- [ ] Monitor GitHub Pages status
  - https://www.githubstatus.com/
- [ ] Set up alerts for deployment failures
- [ ] Monitor build times weekly

## Sign-Off

**Deployment Date**: ________________

**Verified By**: ________________

**Status**: 
- [ ] ✅ All checks passed - Site production ready
- [ ] ⚠️ Some checks failed - See notes below
- [ ] ❌ Critical issues - Rollback required

**Notes**:
```




```

**Issues to Track**:
```




```

**Next Deployment Window**: ________________

---

**Contact**: deployment-team@prismatic-platform.com | **Slack**: #deployments
