# Setup & Deployment Guide

Complete guide for deploying the Prismatic Platform Flowbite component library.

## Prerequisites

- Web browser (Chrome, Firefox, Safari, Edge)
- Text editor (VS Code, Sublime, etc.)
- Optional: Local web server (Python, Node, Docker)
- Optional: Git for version control

## Local Development

### Option 1: Python HTTP Server (Recommended)

```bash
# Navigate to project directory
cd /path/to/prismatic-platform/static_demo/flowbite-demo

# Python 3
python -m http.server 8000

# Python 2
python -m SimpleHTTPServer 8000

# Access at http://localhost:8000
```

### Option 2: Node.js HTTP Server

```bash
# Install globally (one time)
npm install -g http-server

# Run server
cd flowbite-demo
http-server

# Access at http://localhost:8080
```

### Option 3: Docker

```bash
# Build image
docker build -t prismatic-flowbite .

# Run container
docker run -p 8000:80 prismatic-flowbite

# Access at http://localhost:8000
```

**Dockerfile:**
```dockerfile
FROM nginx:alpine
COPY . /usr/share/nginx/html
EXPOSE 80
```

### Option 4: VS Code Live Server Extension

1. Install "Live Server" extension
2. Right-click `index.html`
3. Click "Open with Live Server"
4. Browser opens automatically at `http://localhost:5500`

## Production Deployment

### GitHub Pages

#### Setup (One Time)

```bash
# Create gh-pages branch
git checkout --orphan gh-pages

# Clean directory
git rm -rf .

# Add placeholder
echo "# GitHub Pages" > README.md
git add README.md
git commit -m "Initial commit"
git push -u origin gh-pages

# Return to main
git checkout main
```

#### Deploy

```bash
# Copy files to gh-pages
git checkout gh-pages
cp -r ../flowbite-demo/* .
rm -rf ../flowbite-demo

# Commit and push
git add .
git commit -m "Deploy Flowbite site"
git push origin gh-pages

# Site available at https://username.github.io/prismatic-platform
```

#### Using GitHub Actions (Automatic)

Create `.github/workflows/deploy.yml`:

```yaml
name: Deploy to GitHub Pages

on:
  push:
    branches: [ main ]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v2
    
    - name: Deploy to gh-pages
      uses: peaceiris/actions-gh-pages@v3
      with:
        github_token: ${{ secrets.GITHUB_TOKEN }}
        publish_dir: ./static_demo/flowbite-demo
        cname: example.com  # Optional custom domain
```

### Netlify

#### Option 1: Drag & Drop

1. Go to https://app.netlify.com
2. Drag and drop the `flowbite-demo` folder
3. Site deployed instantly

#### Option 2: CLI

```bash
# Install Netlify CLI
npm install -g netlify-cli

# Login
netlify login

# Deploy
cd flowbite-demo
netlify deploy --prod

# Production URL: https://your-site.netlify.app
```

#### Option 3: Git Integration

1. Push to GitHub/GitLab
2. Connect repository in Netlify
3. Set publish directory: `static_demo/flowbite-demo`
4. Auto-deploys on push

### Vercel

#### Via CLI

```bash
# Install Vercel CLI
npm install -g vercel

# Deploy
cd flowbite-demo
vercel --prod

# Production URL: https://flowbite-demo.vercel.app
```

#### Via Git

1. Push to GitHub
2. Import project in Vercel
3. Root directory: `static_demo/flowbite-demo`
4. Deploy

### Traditional Web Server (Apache/Nginx)

#### Nginx Configuration

```nginx
server {
    listen 80;
    server_name example.com www.example.com;
    root /var/www/prismatic-flowbite;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "no-referrer-when-downgrade" always;
    
    # Compression
    gzip on;
    gzip_types text/plain text/css application/javascript;
    
    # Caching
    location ~* \.(jpg|jpeg|png|gif|ico|css|js)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    
    # Redirect HTML requests
    location / {
        try_files $uri $uri/ /index.html;
    }
    
    # Security
    location ~ /\. {
        deny all;
    }
}
```

#### Apache Configuration

```apache
<VirtualHost *:80>
    ServerName example.com
    ServerAlias www.example.com
    DocumentRoot /var/www/prismatic-flowbite
    
    <Directory /var/www/prismatic-flowbite>
        RewriteEngine On
        RewriteBase /
        RewriteRule ^index\.html$ - [L]
        RewriteCond %{REQUEST_FILENAME} !-f
        RewriteCond %{REQUEST_FILENAME} !-d
        RewriteRule . /index.html [L]
    </Directory>
    
    # Compression
    <IfModule mod_deflate.c>
        AddOutputFilterByType DEFLATE text/html text/plain text/css text/javascript application/javascript
    </IfModule>
    
    # Caching
    <FilesMatch "\.(jpg|jpeg|png|gif|ico|css|js)$">
        Header set Cache-Control "max-age=2592000, public"
    </FilesMatch>
    
    # Security headers
    Header set X-Frame-Options "SAMEORIGIN"
    Header set X-Content-Type-Options "nosniff"
    Header set X-XSS-Protection "1; mode=block"
</VirtualHost>
```

### AWS S3 + CloudFront

```bash
# Create S3 bucket
aws s3 mb s3://prismatic-flowbite

# Upload files
aws s3 sync ./flowbite-demo s3://prismatic-flowbite --delete

# Set bucket policy for public access
aws s3api put-bucket-policy --bucket prismatic-flowbite --policy '{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::prismatic-flowbite/*"
  }]
}'

# Create CloudFront distribution (via AWS Console)
# Set origin: prismatic-flowbite.s3.amazonaws.com
# Enable compression
# Add cache behaviors for static assets
```

## SSL/TLS Configuration

### Let's Encrypt (Free)

```bash
# Using Certbot
sudo apt-get install certbot python3-certbot-nginx

# Get certificate
sudo certbot certonly --nginx -d example.com -d www.example.com

# Auto-renewal
sudo systemctl enable certbot.timer
sudo systemctl start certbot.timer
```

### Self-Signed (Development Only)

```bash
# Generate certificate (valid 365 days)
openssl req -x509 -newkey rsa:4096 -keyout key.pem -out cert.pem -days 365 -nodes

# Use in Nginx
ssl_certificate /path/to/cert.pem;
ssl_certificate_key /path/to/key.pem;
```

## Performance Optimization

### Enable GZIP Compression

**Nginx:**
```nginx
gzip on;
gzip_types text/plain text/css application/javascript text/xml;
gzip_min_length 1024;
```

**Apache:**
```apache
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/plain text/css text/javascript application/javascript
</IfModule>
```

### Enable Browser Caching

**Nginx:**
```nginx
location ~* \.(jpg|jpeg|png|gif|ico|css|js|woff|woff2)$ {
  expires 30d;
  add_header Cache-Control "public, immutable";
}
```

### Image Optimization

```bash
# Install ImageMagick
sudo apt-get install imagemagick

# Compress PNG
convert original.png -quality 80 optimized.png

# Compress JPEG
convert original.jpg -quality 85 optimized.jpg

# Batch processing
for img in assets/images/*.jpg; do
  convert "$img" -quality 85 "optimized_$img"
done
```

### Minify CSS & JavaScript (Optional)

```bash
# Install terser (JS minifier)
npm install -g terser

# Install cssnano (CSS minifier)
npm install -g cssnano

# Minify JS
terser js/main.js -o js/main.min.js

# Minify CSS
cssnano css/custom.css > css/custom.min.css
```

Update HTML to use minified versions:
```html
<link rel="stylesheet" href="css/custom.min.css">
<script src="js/main.min.js"></script>
```

## Analytics Setup

### Google Analytics

```html
<!-- Add to <head> -->
<script async src="https://www.googletagmanager.com/gtag/js?id=G-XXXXXXXXXX"></script>
<script>
  window.dataLayer = window.dataLayer || [];
  function gtag(){dataLayer.push(arguments);}
  gtag('js', new Date());
  gtag('config', 'G-XXXXXXXXXX');
</script>
```

### Cloudflare Analytics

```html
<!-- Add before closing </body> -->
<script defer src='https://static.cloudflareinsights.com/beacon.min.js' data-cf-beacon='{"token": "YOUR_TOKEN"}'></script>
```

## SEO Optimization

### Sitemap

Create `sitemap.xml`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url>
    <loc>https://example.com/</loc>
    <changefreq>weekly</changefreq>
    <priority>1.0</priority>
  </url>
  <url>
    <loc>https://example.com/components.html</loc>
    <changefreq>monthly</changefreq>
    <priority>0.8</priority>
  </url>
</urlset>
```

### Robots.txt

Create `robots.txt`:

```
User-agent: *
Allow: /
Disallow: /admin/
Disallow: /private/

Sitemap: https://example.com/sitemap.xml
```

### Meta Tags

```html
<!-- SEO Meta Tags -->
<meta name="description" content="Complete Flowbite component library for Prismatic Platform">
<meta name="keywords" content="components, flowbite, tailwind, responsive">
<meta name="author" content="Prismatic Platform">

<!-- Open Graph (Social Sharing) -->
<meta property="og:title" content="Prismatic Platform Components">
<meta property="og:description" content="Production-ready Flowbite components">
<meta property="og:image" content="https://example.com/og-image.png">
<meta property="og:url" content="https://example.com/">

<!-- Twitter Card -->
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="Prismatic Platform Components">
<meta name="twitter:description" content="Production-ready Flowbite components">
<meta name="twitter:image" content="https://example.com/og-image.png">
```

## Monitoring & Maintenance

### Health Check Endpoint

Create `health.json`:

```json
{
  "status": "healthy",
  "version": "1.0.0",
  "timestamp": "2026-06-15T12:00:00Z",
  "components": {
    "html": "✓",
    "css": "✓",
    "javascript": "✓",
    "cdn": "✓"
  }
}
```

Monitor with:
```bash
# Check every 5 minutes
*/5 * * * * curl -f https://example.com/health.json || alert
```

### Uptime Monitoring

Services like:
- **UptimeRobot** — Free uptime monitoring
- **Pingdom** — Advanced monitoring
- **StatusPage** — Status dashboard for users

### Backup Strategy

```bash
# Daily backup to S3
0 2 * * * aws s3 sync /var/www/prismatic-flowbite s3://backup-bucket/$(date +\%Y-\%m-\%d)

# Local backup
0 2 * * * tar -czf /backups/flowbite-$(date +\%Y-\%m-\%d).tar.gz /var/www/prismatic-flowbite
```

## Troubleshooting

### 404 Errors on Refresh

Add rewrite rule to serve `index.html` for SPA routing:

**Nginx:**
```nginx
try_files $uri $uri/ /index.html;
```

**Apache:**
```apache
RewriteRule . /index.html [L]
```

### CORS Issues

Add headers if using separate domains:

```nginx
add_header Access-Control-Allow-Origin "*" always;
add_header Access-Control-Allow-Methods "GET, POST, OPTIONS" always;
add_header Access-Control-Allow-Headers "Content-Type" always;
```

### Performance Issues

1. Check CDN status
2. Enable caching
3. Enable compression
4. Minify assets
5. Use browser DevTools Network tab

### Dark Mode Not Working

```bash
# Clear browser cache
# Clear localStorage: Open DevTools > Application > Local Storage > Clear All
# Check if theme toggle JavaScript is loading
```

## Security Checklist

- [ ] HTTPS enabled
- [ ] Security headers configured (CSP, X-Frame-Options, etc.)
- [ ] GZIP compression enabled
- [ ] Caching headers set correctly
- [ ] No console errors
- [ ] No mixed content warnings
- [ ] SRI hashes verified for CDN scripts
- [ ] robots.txt and sitemap.xml in place
- [ ] Regular backups configured
- [ ] Uptime monitoring active

## Maintenance Schedule

- **Daily**: Monitor uptime
- **Weekly**: Check analytics
- **Monthly**: Update dependencies, review logs
- **Quarterly**: Security audit, performance review
- **Annually**: Complete backup verification, disaster recovery test

---

**Last Updated**: 2026-06-15
