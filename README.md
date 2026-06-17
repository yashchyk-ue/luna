# Luna – Private E2EE Discord Alternative

<p align="center">
  <strong>Schlanke, sichere Chat-App mit Ende-zu-Ende-Verschlüsselung. Zero-Knowledge. Keine Backdoors.</strong>
</p>

---

## Inhaltsverzeichnis

1. [Überblick](#überblick)
2. [Architektur](#architektur)
3. [Sicherheitsmodell](#sicherheitsmodell)
4. [Projektstruktur](#projektstruktur)
5. [Voraussetzungen](#voraussetzungen)
6. [Lokale Entwicklung](#lokale-entwicklung)
7. [Self-Hosting & Deployment](#self-hosting--deployment)
8. [Docker Compose](#docker-compose)
9. [Reverse Proxy (Caddy / Traefik)](#reverse-proxy-caddy--traefik)
10. [WireGuard VPN](#wireguard-vpn)
11. [Backups & Updates](#backups--updates)
12. [Slash Commands](#slash-commands)
13. [API Endpunkte](#api-endpunkte)
14. [Roadmap](#roadmap)

---

## Überblick

**Luna** ist eine Discord-ähnliche Chat-Anwendung mit maximalem Fokus auf Privatsphäre:

| Feature | Status |
|---------|--------|
| Account (Username + #Discriminator) | ✅ |
| Argon2id Passphrase-Auth | ✅ |
| Geräte-Schlüssel + Fingerprint/QR | ✅ |
| 1:1 E2EE (Double Ratchet) | ✅ (Rust crate) |
| Gruppen E2EE (MLS scaffolding) | 🔶 |
| Server, Channels, Kategorien, Rollen | ✅ |
| Nachrichten senden/editieren/löschen/pinnen | ✅ |
| Reactions, Typing, @Mentions | 🔶 |
| Verschlüsselte Datei-Uploads | 🔶 |
| Voice/Video (WebRTC) | 🔶 |
| Self-Destruct Timer | ✅ |
| Security Dashboard | ✅ |
| Slash Commands | ✅ |

---

## Architektur

```
┌─────────────────────────────────────────────────────────────┐
│  Tauri 2.0 Desktop Client                                   │
│  ┌─────────────┐  ┌──────────────┐  ┌─────────────────────┐ │
│  │ React UI    │  │ luna-crypto  │  │ Tauri Native APIs   │ │
│  │ (shadcn/ui) │  │ E2EE Engine  │  │ FS, Dialog, Notify  │ │
│  └──────┬──────┘  └──────┬───────┘  └─────────────────────┘ │
└─────────┼────────────────┼──────────────────────────────────┘
          │ HTTPS/WSS      │ Nur Ciphertext
          ▼                ▼
┌─────────────────────────────────────────────────────────────┐
│  luna-server (Axum + Tokio + SQLx)                          │
│  • Zero-Knowledge: speichert nur verschlüsselte Blobs       │
│  • Rate Limiting, prepared statements, Input Sanitization   │
│  • WebSocket für Echtzeit-Events                            │
└─────────────────────────┬───────────────────────────────────┘
                          │
                          ▼
                   ┌─────────────┐
                   │ SQLite / PG │
                   └─────────────┘
```

### Technologie-Stack

| Schicht | Technologie |
|---------|-------------|
| Desktop | Tauri 2.0 (Rust + React + TypeScript) |
| UI | TailwindCSS 4 + shadcn/ui + Lucide Icons |
| Backend | Rust (Axum 0.8 + Tokio + SQLx 0.8) |
| DB | SQLite (Standard), PostgreSQL (optional) |
| 1:1 Crypto | Double Ratchet (Signal-inspiriert) |
| Gruppen | MLS scaffolding (OpenMLS-ready) |
| Symmetrisch | XChaCha20-Poly1305 |
| Signaturen | Ed25519 |
| PQC | Kyber768 Hybrid (Scaffolding) |
| Auth | Passphrase + Argon2id + Device Keys |
| Voice/Video | WebRTC (geplant) |

---

## Sicherheitsmodell

### Zero-Knowledge Prinzipien

1. **Client-seitige Verschlüsselung** – Jede Nachricht wird vor dem Senden verschlüsselt
2. **Keine zentrale Schlüsselverwaltung** – Private Keys verlassen nie das Gerät
3. **Server sieht nur Ciphertext** – Metadaten minimal (Zeitstempel, gehashte Device-ID)
4. **Perfect Forward Secrecy (PFS)** – Double Ratchet rotiert Schlüssel pro Nachricht
5. **Post-Compromise Security (PCS)** – MLS Epoch-Rotation bei Mitgliederänderungen
6. **Keine Telemetrie** – Kein Analytics, kein Klartext-Logging
7. **Argon2id** – Memory-hard KDF für Passphrasen (64 MiB, t=3, p=4)

### Geräte-Verifizierung

- Jedes Gerät erhält Ed25519/X25519 Schlüsselpaare
- **Fingerprint** (BLAKE3-Hash) für manuelle Verifizierung
- QR-Code Vergleich zwischen Geräten (UI im Security Dashboard)
- Verifizierte Sessions markiert im Dashboard

### Server-Härtung (Empfehlungen)

- Full Disk Encryption (LUKS) auf dem Host
- WireGuard VPN vor dem Reverse Proxy
- Fail2ban + UFW Firewall
- Regelmäßige verschlüsselte Backups
- JWT_SECRET mit `openssl rand -hex 64` generieren

---

## Projektstruktur

```
luna/
├── src/                        # React Frontend
│   ├── components/             # UI (Sidebar, Chat, MemberList)
│   ├── layouts/                # MainLayout
│   ├── pages/                  # Login, Register, Security
│   ├── stores/                 # Zustand (auth, chat)
│   └── lib/                    # API, Crypto, Commands
├── src-tauri/                  # Tauri 2.0 Native Shell
│   ├── src/lib.rs              # Native Crypto Commands
│   └── tauri.conf.json
├── crates/
│   ├── luna-crypto/            # E2EE Engine (Ratchet, MLS, AEAD)
│   └── luna-server/            # Axum Backend API
├── migrations/                 # SQLx DB Migrations
├── deploy/                     # Caddyfile, Backup Script
├── docker-compose.yml
├── Dockerfile
└── README.md
```

---

## Voraussetzungen

### Entwicklung

- **Rust** ≥ 1.80 (`rustup` empfohlen)
- **Node.js** ≥ 20
- **Tauri CLI**: `cargo install tauri-cli --version "^2"`
- Platform-deps: [Tauri Prerequisites](https://v2.tauri.app/start/prerequisites/)

### Server (Self-Hosting)

- Docker + Docker Compose
- Domain mit DNS A-Record
- Optional: Hetzner / Contabo VPS (2 vCPU, 2 GB RAM reicht für kleine Communities)

---

## Lokale Entwicklung

### 1. Repository klonen

```bash
git clone https://github.com/your-org/luna.git
cd luna
```

### 2. Umgebungsvariablen

```bash
cp .env.example .env
# JWT_SECRET setzen:
# openssl rand -hex 64
```

### 3. Backend starten

```bash
export DATABASE_URL=sqlite://luna.db?mode=rwc
export JWT_SECRET=dev-secret-change-in-production
cargo run -p luna-server
```

Server läuft auf `http://localhost:8080`

### 4. Frontend starten

```bash
npm install
npm run dev
```

Frontend auf `http://localhost:1420`

### 5. Tauri Desktop App

```bash
npm run tauri:dev
```

### SQLx Compile-Time Checks (optional)

```bash
export DATABASE_URL=sqlite://luna.db?mode=rwc
cargo sqlx database create
cargo sqlx migrate run
cargo sqlx prepare --workspace
```

---

## Self-Hosting & Deployment

### Schnellstart (Hetzner / Contabo / eigener Server)

```bash
# 1. Server vorbereiten
ssh root@your-server
apt update && apt install -y docker.io docker-compose-plugin ufw

# 2. Firewall
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw enable

# 3. Full Disk Encryption (empfohlen bei Hetzner)
# → LUKS bei Installation oder Hetzner Vault

# 4. Projekt deployen
git clone https://github.com/your-org/luna.git /opt/luna
cd /opt/luna
cp .env.example .env
nano .env  # JWT_SECRET, LUNA_DOMAIN, BACKUP_PASSPHRASE setzen

# 5. Starten
docker compose up -d --build

# 6. Health Check
curl https://luna.example.com/health
```

---

## Docker Compose

Die `docker-compose.yml` enthält drei Services:

| Service | Beschreibung |
|---------|--------------|
| `luna-server` | Rust Backend (Port 8080 intern) |
| `caddy` | Reverse Proxy + automatisches HTTPS |
| `backup` | Tägliche verschlüsselte SQLite-Backups |

```bash
# Starten
docker compose up -d

# Logs
docker compose logs -f luna-server

# Stoppen
docker compose down

# Update
docker compose pull && docker compose up -d --build
```

---

## Reverse Proxy (Caddy / Traefik)

### Caddy (Standard in Luna)

Die `deploy/Caddyfile` ist vorkonfiguriert:

- Automatisches Let's Encrypt TLS
- Security Headers (HSTS, nosniff, DENY frame)
- WebSocket Upgrade für Echtzeit-Chat

Setze `LUNA_DOMAIN=chat.deine-domain.de` in `.env`.

### Traefik Alternative

```yaml
# docker-compose Traefik Labels Beispiel
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.luna.rule=Host(`luna.example.com`)"
  - "traefik.http.routers.luna.tls.certresolver=letsencrypt"
  - "traefik.http.services.luna.loadbalancer.server.port=8080"
```

---

## WireGuard VPN

**Empfohlen** für private Instanzen – Server nicht öffentlich exponieren:

```bash
# WireGuard installieren (Ubuntu/Debian)
apt install wireguard

# Schlüssel generieren
wg genkey | tee /etc/wireguard/private.key | wg pubkey > /etc/wireguard/public.key

# /etc/wireguard/wg0.conf
[Interface]
PrivateKey = <server-private-key>
Address = 10.0.0.1/24
ListenPort = 51820

[Peer]
PublicKey = <client-public-key>
AllowedIPs = 10.0.0.2/32

# Caddy nur auf WireGuard Interface binden oder Firewall:
ufw allow from 10.0.0.0/24 to any port 443
```

Clients verbinden sich via VPN und greifen auf `https://10.0.0.1` zu.

---

## Backups & Updates

### Automatische Backups

Der `backup` Service erstellt täglich AES-256-verschlüsselte Archive:

```bash
# Manuelles Backup wiederherstellen
openssl enc -d -aes-256-cbc -pbkdf2 -pass pass:"DEIN_BACKUP_PASSPHRASE" \
  -in backups/luna-20260101-120000.tar.gz.enc | tar -xzf - -C /restore/
```

Backups auf externen Speicher kopieren (rsync, S3 mit Client-Side Encryption).

### Update-Mechanismus

```bash
cd /opt/luna
git pull origin main
docker compose build --no-cache luna-server
docker compose up -d
```

**Zero-Downtime:** Caddy puffert während Neustart. DB-Migrationen laufen automatisch via SQLx beim Serverstart.

---

## Slash Commands

| Befehl | Beschreibung |
|--------|--------------|
| `/help` | Alle Befehle anzeigen |
| `/security` | E2EE Status |
| `/howto-deploy` | Self-Hosting Kurzanleitung |
| `/create-server` | Server erstellen |
| `/friends` | Freundesliste öffnen |
| `/verify` | Geräte-Fingerprint anzeigen |
| `/self-destruct <s>` | Timer für nächste Nachricht |

---

## API Endpunkte

| Method | Path | Auth | Beschreibung |
|--------|------|------|--------------|
| GET | `/health` | ❌ | Health Check |
| POST | `/api/v1/auth/register` | ❌ | Registrierung |
| POST | `/api/v1/auth/login` | ❌ | Login |
| GET | `/api/v1/users/@me` | ✅ | Eigenes Profil |
| GET/POST | `/api/v1/servers` | ✅ | Server CRUD |
| GET/POST | `/api/v1/servers/:id/channels` | ✅ | Channels |
| GET/POST | `/api/v1/channels/:id/messages` | ✅ | Nachrichten (E2EE blobs) |
| PUT/DELETE | `/api/v1/messages/:id` | ✅ | Edit/Delete |
| GET/POST | `/api/v1/friends` | ✅ | Freundesliste |
| GET | `/api/v1/devices` | ✅ | Geräte |
| POST | `/api/v1/devices/:id/verify` | ✅ | Gerät verifizieren |
| GET | `/api/v1/ws` | ✅ | WebSocket Events |

---

## Roadmap

- [ ] OpenMLS vollständige Integration
- [ ] libsignal / pqcrypto-kyber Production Keys
- [ ] WebRTC Voice/Video + Screen Share
- [ ] Verschlüsselte Datei-Uploads mit Chunked Encryption
- [ ] PostgreSQL Backend Option
- [ ] Mobile Clients (Tauri Mobile)
- [ ] Federated / Multi-Instance (ActivityPub-inspiriert)

---

## Lizenz

AGPL-3.0 – Freie Software mit Copyleft. Self-Hosting erlaubt und erwünscht.

---

<p align="center"><em>Luna – Because your conversations belong to you.</em></p>
