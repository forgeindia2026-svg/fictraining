# FIC Banking Training App — Live Production Deployment Guide

Everything in this repository is 100% live-API wired (Spring Boot + PostgreSQL + Flyway V1–V5 + Cloudinary CDN + Neural TTS + Ollama AI + React Admin Web + Flutter Candidate App).

Follow these 5 steps to go live on any Cloud VPS (AWS EC2, DigitalOcean, Hostinger KVM, Hetzner, etc.):

---

## 1. Recommended Server Specs
- **OS:** Ubuntu 22.04 / 24.04 LTS with Docker & Docker Compose installed
- **RAM:** 4 GB minimum (**8 GB recommended** if running local `ollama` `llama3.2:1b`)
- **Domain:** Point two DNS A-records to your VPS IP:
  - `admin.yourdomain.com` → Admin Portal (port 3000)
  - `api.yourdomain.com` → Spring Boot API (port 8081)

---

## 2. Production `.env` File (on VPS)
Create `.env` in the project root on the VPS (never commit `.env` to Git):

```env
CLOUDINARY_CLOUD_NAME=giteeaam
CLOUDINARY_API_KEY=your_api_key
CLOUDINARY_API_SECRET=your_api_secret
```

Also update `docker-compose.yml` on the VPS:
- Change `JWT_SECRET` to a random 64-character secret
- Change `POSTGRES_PASSWORD` & `DB_PASSWORD` to a strong password
- Set `VITE_API_BASE_URL: https://api.yourdomain.com/api/v1` under `admin-web-react.build.args`

---

## 3. Start All Live Services on VPS
```bash
docker compose --profile ai up -d --build
docker exec fic-ollama ollama pull llama3.2:1b
```

Verify containers:
```bash
docker ps
```
All 5 containers (`fic-postgres`, `fic-backend-spring`, `fic-admin-web`, `fic-tts`, `fic-ollama`) should show `Up`.

---

## 4. Enable HTTPS (Mandatory for Camera & Microphone!)
Chrome & mobile browsers require **HTTPS** for live webcam recording and voice recognition.
Install Nginx + Certbot on the VPS:

```bash
sudo apt update && sudo apt install -y nginx certbot python3-certbot-nginx
```

Proxy `api.yourdomain.com` → `http://127.0.0.1:8081` (with `client_max_body_size 150M;` for video uploads) and `admin.yourdomain.com` → `http://127.0.0.1:3000`, then run:

```bash
sudo certbot --nginx -d admin.yourdomain.com -d api.yourdomain.com
```

---

## 5. Build Live Candidate App (Android APK / Web)
Point the Flutter app to your live HTTPS backend URL:

```powershell
# Android APK for candidates
flutter build apk --release --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1

# Or Flutter Web Candidate Portal
flutter build web --release --dart-define=API_BASE_URL=https://api.yourdomain.com/api/v1
```
