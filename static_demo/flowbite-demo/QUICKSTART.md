# Quick Start Guide

Get up and running with the Prismatic Platform Flowbite component library in 5 minutes.

## 1. View the Site (No Installation Required)

### Option A: Direct File Open
```bash
# macOS
open index.html

# Windows
start index.html

# Linux
xdg-open index.html
```

### Option B: Local Web Server (Recommended)

**Python 3 (macOS/Linux/Windows):**
```bash
python -m http.server 8000
# Visit: http://localhost:8000
```

**npm (requires Node.js):**
```bash
npx http-server
# Visit: http://localhost:8080
```

## 2. Explore Components

- **Main Page**: `index.html` — Landing page with all major sections
- **Component Library**: `components.html` — Showcase of individual components
- **Documentation**: `README.md` — Full documentation

## 3. Customize

### Change Colors

Edit `css/custom.css`:
```css
:root {
  --color-primary: #your-color;
  --color-success: #your-color;
}
```

Or directly modify Tailwind classes in HTML (e.g., `bg-blue-600` → `bg-green-600`)

### Add Your Content

1. Edit text in `index.html` or `components.html`
2. Replace placeholder images in `assets/images/`
3. Update logo in header
4. Modify footer links

### Create New Pages

1. Duplicate `index.html`
2. Keep the same CSS/JS imports
3. Modify the content
4. Link from navigation

## 4. Deploy

### GitHub Pages (Free)

```bash
# 1. Create a gh-pages branch
git checkout --orphan gh-pages

# 2. Copy files
cp -r . ..temp && cd ..temp

# 3. Remove non-site files (optional)
rm -rf .git node_modules

# 4. Commit and push
git add .
git commit -m "Deploy site"
git push origin gh-pages

# Site will be at: https://username.github.io/repo-name/
```

### Netlify (Free)

1. Drag and drop the folder to https://app.netlify.com
2. Site deployed instantly

### Traditional Server

```bash
# Upload via FTP or SSH
scp -r . user@server:/var/www/html/
```

## 5. Common Tasks

### Add a Form

```html
<form id="my-form" class="space-y-4">
  <input type="text" name="name" required placeholder="Your name">
  <input type="email" name="email" required placeholder="Your email">
  <textarea name="message" required placeholder="Your message"></textarea>
  <button type="submit">Send</button>
</form>
```

Form validation automatically handled by `js/main.js`

### Add a Modal

```html
<!-- Trigger -->
<button class="modal-trigger" data-modal="my-modal">Open Modal</button>

<!-- Modal -->
<div id="my-modal" class="modal hidden">
  <div class="modal-content bg-white dark:bg-gray-700 rounded-lg shadow-xl max-w-md">
    <div class="flex justify-between items-center p-6 border-b">
      <h3>Modal Title</h3>
      <button class="modal-close">✕</button>
    </div>
    <div class="p-6">
      <p>Modal content here</p>
    </div>
  </div>
</div>
```

### Enable Dark Mode

Add to `<html>` tag:
```html
<html lang="en" class="dark">
```

Or users can toggle with the theme button in the header.

### Add Analytics

Update Google Analytics ID in `index.html`:
```html
<script async src="https://www.googletagmanager.com/gtag/js?id=YOUR_ID"></script>
<script>
  gtag('config', 'YOUR_ID');
</script>
```

### Change Fonts

In `index.html` `<head>`:
```html
<!-- Add Google Fonts -->
<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@700&display=swap" rel="stylesheet">
```

In `css/custom.css`:
```css
h1, h2, h3 {
  font-family: 'Outfit', sans-serif;
}
```

## 6. File Guide

| File | Purpose |
|------|---------|
| `index.html` | Main landing page |
| `components.html` | Component showcase |
| `css/custom.css` | Custom styles |
| `js/main.js` | Interactive features |
| `README.md` | Full documentation |
| `SETUP.md` | Deployment guides |
| `ASSETS.md` | Image/font management |

## 7. Keyboard Shortcuts

- **Tab** — Navigate between elements
- **Enter** — Click buttons/links
- **Escape** — Close modals
- **Arrow Left/Right** — Navigate carousel
- **Space** — Toggle checkboxes

## 8. Browser Support

Works on all modern browsers:
- Chrome 90+
- Firefox 88+
- Safari 14+
- Edge 90+
- Mobile browsers

## 9. Performance Tips

1. **Images**: Compress and optimize
2. **Caching**: Set up cache headers
3. **Compression**: Enable GZIP
4. **Minify**: Minify CSS/JS for production
5. **Lazy Load**: Use `loading="lazy"` on images

## 10. Troubleshooting

### Styles not loading?
- Check browser console (F12)
- Verify CSS file path is correct
- Clear browser cache (Ctrl+Shift+Delete)

### JavaScript not working?
- Ensure `js/main.js` is loading
- Check for console errors (F12)
- Try refreshing page

### Dark mode not working?
- Check if `dark` class on `<html>`
- Clear localStorage: `localStorage.removeItem('theme')`

### Forms not submitting?
- Check required fields are filled
- Verify email format for email inputs
- Open console for validation errors

## Next Steps

1. **Customize** — Change colors, fonts, text
2. **Add Content** — Update with your information
3. **Optimize** — Compress images, minify CSS/JS
4. **Deploy** — Push to GitHub Pages or Netlify
5. **Monitor** — Set up analytics and uptime monitoring

## Helpful Resources

- **Flowbite Docs** — https://flowbite.com/docs/
- **Tailwind CSS** — https://tailwindcss.com/docs/
- **MDN Web Docs** — https://developer.mozilla.org/
- **Web Accessibility** — https://www.w3.org/WAI/

## Support

For detailed information:
- See `README.md` for complete documentation
- See `SETUP.md` for deployment options
- See `ASSETS.md` for image/font management
- Check `components.html` for component examples

---

**Ready to deploy? Follow SETUP.md for detailed deployment guides.**

**Need help? Check README.md for comprehensive documentation.**
