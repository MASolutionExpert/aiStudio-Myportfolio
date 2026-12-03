#!/usr/bin/env bash
# lib/infra.sh — host prerequisites: apt packages, swap, firewall, Nginx sites, TLS.
#
# Nothing in this file pulls a container image, so a blocked registry can never break the
# host setup. apt is touched at most once per run (see apt_update_once in lib/image.sh).

NGINX_SITE="/etc/nginx/sites-available/portfolio"
NGINX_LINK="/etc/nginx/sites-enabled/portfolio"
BACKUP_DIR="${INSTALL_DIR:-/opt/portfolio}/backups"

ensure_swap_if_low_ram() {
  local mem_kb mem_mb swap_kb want_mb create
  mem_kb="$(awk '/^MemTotal:/{print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  mem_mb=$((mem_kb / 1024))
  swap_kb="$(awk '/^SwapTotal:/{print $2}' /proc/meminfo 2>/dev/null || echo 0)"
  if [ "$mem_mb" -ge 2400 ] || [ "$swap_kb" -gt 0 ]; then
    info "Memory ${mem_mb} MB, swap $((swap_kb / 1024)) MB — no swapfile needed."
    return 0
  fi
  if [ "${ASK_YES:-0}" -eq 1 ]; then create="Y"; else
    printf '%s' "Less than 2.4 GB RAM and no swap: the Node build can be killed. Create a 2 GB /swapfile? [Y/n] "
    read -r ans; ans="${ans:-Y}"
    case "$ans" in [Yy]*) create=1 ;; *) create="" ;; esac
  fi
  [ -n "$create" ] || { warn "Skipping swap; a large build may fail on this size of VM."; return 0; }
  want_mb=2048
  info "Creating ${want_mb} MB /swapfile ..."
  run_as_root fallocate -l "${want_mb}M" /swapfile 2>/dev/null || run_as_root dd if=/dev/zero of=/swapfile bs=1M count=2048 status=none
  run_as_root chmod 600 /swapfile
  run_as_root mkswap /swapfile >/dev/null 2>&1
  run_as_root swapon /swapfile 2>/dev/null || warn "swapon failed"
  grep -q '^/swapfile' /etc/fstab 2>/dev/null || echo '/swapfile none swap sw 0 0' | run_as_root tee -a /etc/fstab >/dev/null
  ok "Swap active."
}

install_host_prerequisites() {
  info "Installing host packages (nginx, openssl, curl, git, certbot, ufw, sqlite3, ca-certificates)..."
  apt_update_once || warn "apt-get update reported a problem; continuing with cached lists."
  local pkgs=(nginx openssl curl git ca-certificates ufw sqlite3 unattended-upgrades)
  local missing=() p
  for p in "${pkgs[@]}"; do
    if command -v "$p" >/dev/null 2>&1; then continue; fi
    case "$p" in
      openssl) command -v openssl >/dev/null 2>&1 && continue ;;
      sqlite3) command -v sqlite3 >/dev/null 2>&1 && continue ;;
    esac
    missing+=("$p")
  done
  if [ ${#missing[@]} -eq 0 ]; then ok "All host packages already installed."; else
    DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends "${missing[@]}" \
      || warn "Some packages could not be installed: ${missing[*]}"
    DEBIAN_FRONTEND=noninteractive run_as_root apt-get install -y --no-install-recommends python3-certbot-nginx 2>/dev/null \
      || run_as_root snap install --classic certbot 2>/dev/null || true
  fi
  command -v python3 >/dev/null 2>&1 || warn "python3 missing: the GHCR helper needs it (apt install python3)."
}

configure_ufw_safe() {
  local sshd_port
  sshd_port="$(ss -Htlnp 2>/dev/null | awk '/:22 |sshd/ {split($4,a,":"); print a[length(a)]; exit}')"
  [ -n "$sshd_port" ] || sshd_port="$(sshd -T 2>/dev/null | awk '/^port /{print $2; exit}')"
  [ -n "$sshd_port" ] || sshd_port=22
  info "Opening UFW for ssh ($sshd_port), http, https — the current SSH port itself."
  run_as_root ufw allow "$sshd_port"/tcp >/dev/null 2>&1 || true
  run_as_root ufw allow 80/tcp >/dev/null 2>&1 || true
  run_as_root ufw allow 443/tcp >/dev/null 2>&1 || true
  if [ "${ASK_YES:-0}" -eq 1 ]; then
    run_as_root ufw --force enable >/dev/null 2>&1 || true
  else
    printf '%s' "Enable the firewall now? [Y/n] "; read -r a; a="${a:-Y}"
    case "$a" in [Yy]*) run_as_root ufw --force enable >/dev/null 2>&1 || true ;; *) warn "UFW left disabled." ;; esac
  fi
  run_as_root ufw status numbered 2>/dev/null | head -n 8 | sed 's/^/    /' || true
}

write_nginx_site() { # write_nginx_site DOMAIN TLS(0|1)
  local domain="$1" tls="$2" tmp
  tmp="$(mktemp)"
  cat >"$tmp" <<NGINX
# portfolio — managed by portfolio-deploy v${SCRIPT_VERSION}. Edits will be overwritten.
map \$http_upgrade \$connection_upgrade { default upgrade; '' close; }

server {
    listen 80;
    listen [::1]:80;
    server_name ${domain};

    ${tls:+# TLS is terminated below.}
    client_max_body_size 32m;
    proxy_read_timeout 600s;
    proxy_send_timeout 600s;

    location / {
        proxy_pass http://127.0.0.1:${HOST_PORT:-3000};
        proxy_http_version 1.1;
        proxy_set_header Host              \$host;
        proxy_set_header X-Real-IP         \$remote_addr;
        proxy_set_header X-Forwarded-For   \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Forwarded-Host  \$host;
        proxy_set_header Upgrade           \$http_upgrade;
        proxy_set_header Connection        \$connection_upgrade;
        proxy_buffering off;
    }
}
NGINX
  run_as_root cp "$tmp" "$NGINX_SITE"
  run_as_root chmod 644 "$NGINX_SITE"
  rm -f "$tmp"
  run_as_root rm -f /etc/nginx/sites-enabled/default 2>/dev/null || true
  [ -L "$NGINX_LINK" ] || run_as_root ln -sf "$NGINX_SITE" "$NGINX_LINK"
  if run_as_root nginx -t >/dev/null 2>&1; then
    run_as_root systemctl reload nginx || run_as_root nginx -s reload
    ok "Nginx configured for ${domain}."
  else
    err "nginx -t failed:"; run_as_root nginx -t 2>&1 | tail -n 4 | sed 's/^/    /'
    return 1
  fi
}

issue_certificate() { # issue_certificate DOMAIN EMAIL
  local domain="$1" email="$2"
  command -v certbot >/dev/null 2>&1 || { err "certbot is not installed."; return 1; }
  info "Requesting a Let's Encrypt certificate for ${domain} ..."
  if run_as_root certbot --nginx -d "$domain" -n --agree-tos -m "$email" --redirect; then
    ok "HTTPS enabled (auto-renew via certbot.timer)."
  else
    warn "certbot failed. Check DNS points at this server, then retry from the menu (SSL)."
    return 1
  fi
}

create_host_backup() {
  require_runtime || return 1
  run_as_root mkdir -p "$BACKUP_DIR"
  local stamp out
  stamp="$(date -u +%Y%m%d-%H%M%S)"
  out="$BACKUP_DIR/portfolio-${stamp}.sqlite"
  if compose_cmd exec -T app node -e 'const{PrismaClient}=require("@prisma/client");const p=new PrismaClient();p.$queryRawUnsafe("PRAGMA wal_checkpoint(TRUNCATE);").finally(()=>p.$disconnect()).then(()=>process.exit(0)).catch(()=>process.exit(1))' >/dev/null 2>&1; then
    compose_cmd cp app:/data/database/portfolio.sqlite "$out" >/dev/null 2>&1 && ok "Database snapshot -> $out" || warn "docker cp failed"
  else
    warn "Could not checkpoint through the running container (is it up?); skipping DB snapshot."
  fi
  run_as_root tar -czf "$BACKUP_DIR/config-${stamp}.tar.gz" -C "$(dirname "$ENV_FILE")" "$(basename "$ENV_FILE")" 2>/dev/null || true
  run_as_root find "$BACKUP_DIR" -name 'portfolio-*.sqlite' -mtime +30 -delete 2>/dev/null || true
}
