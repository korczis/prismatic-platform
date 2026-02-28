# DNS Quick Setup - Prismatic Platform

**Pro Korczis** - Rychlý checklist co udělat

---

## 1️⃣ DNS Provider (Cloudflare/Namecheap/Route53)

### Cloudflare (Doporučeno)

```
DNS → Add record
──────────────────────────────────────
Type: CNAME
Name: api
Target: prismatic-api.fly.dev
Proxy: ❌ DNS only (gray cloud)
──────────────────────────────────────
Type: CNAME
Name: @ (root)
Target: korczis.github.io
Proxy: ✅ Proxied (orange cloud)
──────────────────────────────────────
```

### Jiný DNS Provider (Namecheap, Route53, etc.)

#### API Subdomain
```
Type: CNAME
Name: api
Target: prismatic-api.fly.dev
```

#### Root Domain (4x A záznamy)
```
Type: A
Name: @ (root)
Value: 185.199.108.153

Type: A
Name: @ (root)
Value: 185.199.109.153

Type: A
Name: @ (root)
Value: 185.199.110.153

Type: A
Name: @ (root)
Value: 185.199.111.153
```

---

## 2️⃣ GitHub Pages - korczis/prismatic-promo

### Add CNAME File

V repozitáři `korczis/prismatic-promo` (nikoliv prismatic-platform!):

```bash
cd /path/to/prismatic-promo  # Tvůj promo repository
echo "prismatic-reality.com" > CNAME
git add CNAME
git commit -m "Add custom domain"
git push
```

### Configure GitHub Pages

1. Otevři: https://github.com/korczis/prismatic-promo/settings/pages
2. **Custom domain**: `prismatic-reality.com`
3. Klikni **Save**
4. Počkej ~5 minut
5. Zaškrtni **Enforce HTTPS**

---

## 3️⃣ Fly.io SSL Certificate

Po nastavení DNS (počkej ~5-10 minut na propagaci):

```bash
fly certs create api.prismatic-reality.com --app prismatic-api
```

Verify:
```bash
fly certs show api.prismatic-reality.com --app prismatic-api
# Wait for Status: Ready
```

---

## 4️⃣ Verification

### DNS Check
```bash
dig api.prismatic-reality.com CNAME +short
# Expected: prismatic-api.fly.dev

dig prismatic-reality.com A +short
# Expected: 185.199.108.153, 185.199.109.153, ...
```

### API Check
```bash
curl https://api.prismatic-reality.com/api/v1/health
# Expected: {"status":"healthy",...}
```

### Promo Site Check
```bash
curl -I https://prismatic-reality.com
# Expected: HTTP 200 (GitHub Pages)
```

---

## ✅ Done!

Po dokončení všech kroků:

- ✅ `https://prismatic-reality.com` → Promo site (GitHub Pages)
- ✅ `https://api.prismatic-reality.com` → API + Swagger UI
- ✅ Auto-deploy po merge do `main` (GitLab CI/CD)

---

**Kompletní dokumentace**: `docs/DNS_SETUP.md`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
