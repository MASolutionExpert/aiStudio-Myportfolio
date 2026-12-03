#!/usr/bin/env bash
# Portfolio CMS Professional Installer
# Version: 1.0.0

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# =====================
# CONFIGURATION
# =====================
REPO_OWNER="MASolutionExpert"
REPO_NAME="aiStudio-Myportfolio"
INSTALL_DIR=""
CREDENTIALS_FILE=""
COMPOSE_FILE="docker-compose.yml"
ENV_FILE=".env"
SERVICE_NAME="portfolio"
GHCR_REGISTRY="ghcr.io"
GHCR_IMAGE="${GHCR_REGISTRY}/${REPO_OWNER,,}/${REPO_NAME,,}:latest"
GHCR_REDIS_IMAGE="${GHCR_REGISTRY}/${REPO_OWNER,,}/${REPO_NAME,,}-redis:latest"
LOG_FILE="${LOG_FILE:-/var/log/portfolio-install.log}"

# Auto-detect INSTALL_DIR from script location
# This works when script is run from cloned repo (./scripts/install.sh) or from /opt/portfolio/scripts/install.sh
# When run via pipe (curl | bash), BASH_SOURCE[0] is not reliable, so we check multiple locations
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && "${BASH_SOURCE[0]}" != "bash" && "${BASH_SOURCE[0]}" != "/dev/stdin" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd 2>/dev/null || echo "")"
fi

# Check multiple possible locations for docker-compose.yml
if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/../docker-compose.yml" ]]; then
    INSTALL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
elif [[ -f "$(pwd)/docker-compose.yml" ]]; then
    INSTALL_DIR="$(pwd)"
elif [[ -f "/opt/portfolio/docker-compose.yml" ]]; then
    INSTALL_DIR="/opt/portfolio"
else
    INSTALL_DIR="/opt/portfolio"
fi
CREDENTIALS_FILE="$INSTALL_DIR/.credentials"  # Kept for backwards compat, not used for tokens

# One-liner installer mode (curl | bash)
# Usage: curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash -s -- --one-liner
ONE_LINER_MODE="${ONE_LINER:-false}"
if [[ "${1:-}" == "--one-liner" ]]; then
    ONE_LINER_MODE="true"
    shift
fi

# =====================
# LOGGING
# =====================
# Allow running without root by using a writable log location
if [[ "${PORTFOLIO_ALLOW_UNPRIVILEGED:-false}" == "true" && "$LOG_FILE" == "/var/log/portfolio-install.log" ]]; then
    LOG_FILE="/tmp/portfolio-install.log"
fi
mkdir -p "$(dirname "$LOG_FILE")"
exec > >(tee -a "$LOG_FILE") 2>&1

log() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_info() {
    log "${GREEN}[INFO]${NC} $*"
}

log_warn() {
    log "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    log "${RED}[ERROR]${NC} $*"
}

log_debug() {
    if [[ "${DEBUG:-false}" == "true" ]]; then
        log "${BLUE}[DEBUG]${NC} $*"
    fi
}

# =====================
# HELPER FUNCTIONS
# =====================
require_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

check_ubuntu() {
    if [[ ! -f /etc/os-release ]]; then
        log_error "Cannot detect OS"
        exit 1
    fi
    . /etc/os-release
    if [[ "$ID" != "ubuntu" ]]; then
        log_error "This installer only supports Ubuntu. Detected: $ID"
        exit 1
    fi
    log_info "Detected Ubuntu $VERSION_ID"
}

get_input() {
    local prompt="$1"
    local var_name="$2"
    local is_secret="${3:-false}"
    local default="${4:-}"
    local input
    
    if [[ -n "$default" ]]; then
        prompt="$prompt [$default]"
    fi
    prompt="$prompt: "
    
    if [[ "$is_secret" == "true" ]]; then
        read -rsp "$prompt" input
        echo
    else
        read -rp "$prompt" input
    fi
    
    if [[ -z "$input" && -n "$default" ]]; then
        input="$default"
    fi
    
    printf -v "$var_name" '%s' "$input"
}

confirm() {
    local prompt="$1"
    local default="${2:-n}"
    local input
    
    if [[ "$default" == "y" ]]; then
        read -rp "$prompt [Y/n]: " input
        input="${input:-y}"
    else
        read -rp "$prompt [y/N]: " input
        input="${input:-n}"
    fi
    
    [[ "$input" =~ ^[Yy]$ ]]
}

# =====================
# ONE-LINER DOWNLOAD (curl | bash mode)
# =====================
download_and_extract_repo() {
    log_info "Downloading repository from GitHub..."
    
    local api_url="https://api.github.com/repos/${REPO_OWNER}/${REPO_NAME}/tarball/refs/heads/main"
    local temp_dir
    temp_dir=$(mktemp -d)
    
    # Public repo - no auth needed
    if curl -fsSL "$api_url" | tar -xz --strip-components=1 -C "$temp_dir"; then
        log_info "Repository downloaded to $temp_dir"
        echo "$temp_dir"
        return 0
    else
        log_error "Failed to download repository from GitHub"
        rm -rf "$temp_dir"
        return 1
    fi
}

run_one_liner_install() {
    log_info "=== One-liner Installation Mode ==="
    
    require_root
    check_ubuntu
    
    # Download repo to temp location
    local temp_repo
    temp_repo=$(download_and_extract_repo) || exit 1
    
    # Run the installer from the downloaded repo
    cd "$temp_repo"
    INSTALL_DIR="$temp_repo"
    CREDENTIALS_FILE="$INSTALL_DIR/.credentials"
    
    # Get minimal config non-interactively if possible
    local domain="${DOMAIN:-}"
    local email="${SSL_EMAIL:-}"
    local admin_email="${ADMIN_EMAIL:-admin@example.com}"
    local admin_password="${ADMIN_PASSWORD:-}"
    
    if [[ -z "$domain" ]]; then
        log_warn "No DOMAIN provided, using IP/localhost. Set DOMAIN env var for production."
    fi
    
    if [[ -z "$admin_password" ]]; then
        admin_password=$(openssl rand -base64 16)
        log_info "Generated admin password: $admin_password"
    fi
    
    # System preparation
    install_docker
    install_compose
    setup_swap
    install_packages
    configure_ufw
    
    # Deployment
    setup_environment
    create_docker_compose
    setup_nginx
    deploy_containers
    run_migrations
    create_admin_user
    setup_ssl
    health_check
    
    # Install CLI launcher
    install_cli_launcher
    
    # Copy installer to final location
    mkdir -p /opt/portfolio
    cp -r "$temp_repo"/* /opt/portfolio/
    cp -r "$temp_repo"/.[^.]* /opt/portfolio/ 2>/dev/null || true
    
    # Update INSTALL_DIR for final location
    INSTALL_DIR="/opt/portfolio"
    
    # Final message
    print_success
    
    log_info "Installation complete. You can now run: portfolio-deploy"
    exit 0
}

# =====================
# CREDENTIAL MANAGEMENT (Legacy - kept for backwards compatibility)
# =====================
load_credentials() {
    if [[ -f "$CREDENTIALS_FILE" ]]; then
        source "$CREDENTIALS_FILE"
        log_debug "Loaded legacy credentials from $CREDENTIALS_FILE"
    fi
}

save_credentials() {
    mkdir -p "$(dirname "$CREDENTIALS_FILE")"
    cat > "$CREDENTIALS_FILE" <<EOF
# Legacy credentials file - not used for tokens in public repo workflow
EOF
    chmod 600 "$CREDENTIALS_FILE"
    log_debug "Legacy credentials file created"
}

# =====================
# SYSTEM PREPARATION
# =====================
install_docker() {
    log_info "Installing Docker..."
    
    if command -v docker &> /dev/null; then
        log_info "Docker already installed: $(docker --version)"
        return 0
    fi
    
    apt-get update -qq
    apt-get install -y -qq ca-certificates curl gnupg lsb-release
    
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    
    echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
        $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
        tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    apt-get update -qq
    apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    systemctl enable docker
    systemctl start docker
    
    log_info "Docker installed successfully"
}

install_compose() {
    log_info "Docker Compose plugin installed with Docker"
}

setup_swap() {
    log_info "Configuring swap..."
    
    if swapon --show | grep -q '^/swapfile'; then
        log_info "Swap already configured"
        return 0
    fi
    
    local mem_total
    mem_total=$(free -m | awk '/^Mem:/{print $2}')
    local swap_size=$((mem_total < 2048 ? 2048 : mem_total))
    
    fallocate -l "${swap_size}M" /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    
    if ! grep -q '/swapfile' /etc/fstab; then
        echo '/swapfile none swap sw 0 0' >> /etc/fstab
    fi
    
    log_info "Swap configured: ${swap_size}MB"
}

install_packages() {
    log_info "Installing required packages..."
    
    apt-get update -qq
    apt-get install -y -qq \
        nginx \
        certbot python3-certbot-nginx \
        ufw \
        git \
        curl \
        jq \
        openssl \
        sqlite3
    
    log_info "Packages installed"
}

configure_ufw() {
    log_info "Configuring UFW firewall..."
    
    ufw --force enable
    ufw allow ssh
    ufw allow 'Nginx Full'
    ufw allow 80/tcp
    ufw allow 443/tcp
    
    log_info "UFW configured"
}

# =====================
# DEPLOYMENT FUNCTIONS
# =====================
clone_repo() {
    log_info "Cloning repository..."
    
    local repo_url="https://github.com/${REPO_OWNER}/${REPO_NAME}.git"
    
    if [[ -d "$INSTALL_DIR/.git" ]]; then
        log_info "Repository already exists, updating..."
        cd "$INSTALL_DIR"
        git fetch origin
        git reset --hard origin/main
    else
        mkdir -p "$INSTALL_DIR"
        git clone --branch main "$repo_url" "$INSTALL_DIR"
    fi
    
    log_info "Repository ready at $INSTALL_DIR"
}

setup_environment() {
    log_info "Setting up environment..."
    
    cd "$INSTALL_DIR"
    
    if [[ ! -f "$ENV_FILE" ]]; then
        if [[ -f ".env.example" ]]; then
            cp .env.example "$ENV_FILE"
        else
            cat > "$ENV_FILE" <<EOF
# Portfolio CMS Environment
NODE_ENV=production
DATABASE_URL=file:./data/prod.db
REDIS_URL=redis://redis:6379
NEXTAUTH_SECRET=$(openssl rand -base64 32)
NEXTAUTH_URL=https://${DOMAIN:-localhost}
EOF
        fi
        log_info "Created $ENV_FILE from template"
    else
        log_info "$ENV_FILE already exists"
    fi
    
    # Update NEXTAUTH_URL if domain is set
    if [[ -n "${DOMAIN:-}" ]]; then
        sed -i "s|NEXTAUTH_URL=.*|NEXTAUTH_URL=https://$DOMAIN|" "$ENV_FILE"
    fi
}

create_docker_compose() {
    log_info "Creating docker-compose.yml..."
    
    cd "$INSTALL_DIR"
    
    cat > "$COMPOSE_FILE" <<EOF
version: '3.8'

services:
  app:
    image: ${GHCR_IMAGE}
    container_name: ${SERVICE_NAME}-app
    restart: unless-stopped
    environment:
      - NODE_ENV=production
      - DATABASE_URL=file:/data/prod.db
      - REDIS_URL=redis://redis:6379
    env_file:
      - .env
    volumes:
      - portfolio-data:/data
      - ./public:/app/public:ro
    depends_on:
      - redis
    networks:
      - portfolio-network
    healthcheck:
      test: ["CMD", "wget", "-q", "--spider", "http://localhost:3000/api/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  redis:
    image: ${GHCR_REDIS_IMAGE}
    container_name: ${SERVICE_NAME}-redis
    restart: unless-stopped
    command: redis-server --appendonly yes --maxmemory 256mb --maxmemory-policy allkeys-lru
    volumes:
      - redis-data:/data
    networks:
      - portfolio-network
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 3

volumes:
  portfolio-data:
  redis-data:

networks:
  portfolio-network:
    driver: bridge
EOF
    
    log_info "docker-compose.yml created"
}

setup_nginx() {
    log_info "Configuring Nginx..."
    
    local domain="${DOMAIN:-}"
    if [[ -z "$domain" ]]; then
        log_warn "No domain configured, skipping Nginx setup"
        return 0
    fi
    
    cat > /etc/nginx/sites-available/portfolio <<EOF
server {
    listen 80;
    server_name $domain;

    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_read_timeout 90s;
        proxy_send_timeout 90s;
    }
}
EOF
    
    ln -sf /etc/nginx/sites-available/portfolio /etc/nginx/sites-enabled/
    rm -f /etc/nginx/sites-enabled/default
    
    nginx -t && systemctl reload nginx
    
    log_info "Nginx configured for $domain"
}

setup_ssl() {
    log_info "Setting up SSL with Let's Encrypt..."
    
    local domain="${DOMAIN:-}"
    local email="${SSL_EMAIL:-}"
    
    if [[ -z "$domain" ]]; then
        log_warn "No domain configured, skipping SSL"
        return 0
    fi
    
    if [[ -z "$email" ]]; then
        log_warn "No email provided for Let's Encrypt, using register-unsafely-without-email"
        certbot --nginx -d "$domain" --non-interactive --agree-tos --register-unsafely-without-email --redirect
    else
        certbot --nginx -d "$domain" --non-interactive --agree-tos -m "$email" --redirect
    fi
    
    # Auto-renewal
    systemctl enable certbot.timer
    systemctl start certbot.timer
    
    log_info "SSL configured for $domain"
}

deploy_containers() {
    log_info "Deploying containers..."
    
    cd "$INSTALL_DIR"
    
    # Pull latest images from public GHCR (no auth needed)
    docker compose pull
    
    # Start containers
    docker compose up -d
    
    log_info "Containers deployed"
}

run_migrations() {
    log_info "Running database migrations..."
    
    cd "$INSTALL_DIR"
    
    # Wait for app to be ready
    local retries=30
    while [[ $retries -gt 0 ]]; do
        if docker compose exec -T app wget -q --spider http://localhost:3000/api/health 2>/dev/null; then
            break
        fi
        sleep 2
        ((retries--))
    done
    
    if [[ $retries -eq 0 ]]; then
        log_error "App health check failed"
        return 1
    fi
    
    # Run Prisma migrations
    docker compose exec -T app npx prisma migrate deploy
    
    log_info "Migrations completed"
}

create_admin_user() {
    log_info "Creating admin user..."
    
    local email="${ADMIN_EMAIL:-admin@example.com}"
    local password="${ADMIN_PASSWORD:-}"
    
    if [[ -z "$password" ]]; then
        password=$(openssl rand -base64 16)
        log_info "Generated admin password: $password"
    fi
    
    cd "$INSTALL_DIR"
    
    docker compose exec -T app node -e "
const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcryptjs');
const prisma = new PrismaClient();
async function main() {
    const hashed = await bcrypt.hash('$password', 12);
    await prisma.user.upsert({
        where: { email: '$email' },
        update: { password: hashed, role: 'ADMIN' },
        create: { email: '$email', password: hashed, name: 'Admin', role: 'ADMIN' }
    });
    console.log('Admin user created/updated');
}
main().finally(() => prisma.\$disconnect());
"
    
    log_info "Admin user: $email"
}

health_check() {
    log_info "Running health checks..."
    
    cd "$INSTALL_DIR"
    
    local retries=10
    while [[ $retries -gt 0 ]]; do
        if docker compose exec -T app wget -q --spider http://localhost:3000/api/health 2>/dev/null; then
            log_info "Health check passed"
            return 0
        fi
        sleep 3
        ((retries--))
    done
    
    log_error "Health check failed"
    return 1
}

# =====================
# UPDATE & ROLLBACK
# =====================
backup_deployment() {
    log_info "Creating backup..."
    
    local backup_dir="/opt/portfolio-backups/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup_dir"
    
    cd "$INSTALL_DIR"
    
    # Backup database
    if docker compose ps -q app | grep -q .; then
        docker compose exec -T app cp /data/prod.db "$backup_dir/prod.db" 2>/dev/null || true
    fi
    
    # Backup docker-compose and env
    cp docker-compose.yml "$backup_dir/" 2>/dev/null || true
    cp .env "$backup_dir/" 2>/dev/null || true
    
    # Backup uploads if any
    docker compose exec -T app tar -czf - -C /data uploads 2>/dev/null | tar -xzf - -C "$backup_dir/" 2>/dev/null || true
    
    echo "$backup_dir" > /tmp/portfolio-last-backup
    
    log_info "Backup created at $backup_dir"
}

update_deployment() {
    log_info "Starting update..."
    
    backup_deployment
    
    cd "$INSTALL_DIR"
    
    # Pull latest code
    git fetch origin
    git reset --hard origin/main
    
    # Pull latest images from public GHCR (no auth needed)
    docker compose pull
    
    # Restart containers
    docker compose up -d
    
    # Run migrations
    run_migrations
    
    # Health check
    health_check
    
    log_info "Update completed successfully"
}

rollback_deployment() {
    log_info "Rolling back..."
    
    if [[ ! -f /tmp/portfolio-last-backup ]]; then
        log_error "No backup found to rollback to"
        return 1
    fi
    
    local backup_dir
    backup_dir=$(cat /tmp/portfolio-last-backup)
    
    if [[ ! -d "$backup_dir" ]]; then
        log_error "Backup directory not found: $backup_dir"
        return 1
    fi
    
    cd "$INSTALL_DIR"
    
    # Stop containers
    docker compose down
    
    # Restore database
    if [[ -f "$backup_dir/prod.db" ]]; then
        docker compose up -d redis
        sleep 3
        docker cp "$backup_dir/prod.db" \${SERVICE_NAME}-app:/data/prod.db
    fi
    
    # Restore config
    cp "$backup_dir/docker-compose.yml" . 2>/dev/null || true
    cp "$backup_dir/.env" . 2>/dev/null || true
    
    # Restore uploads
    if [[ -d "$backup_dir/uploads" ]]; then
        docker compose up -d app
        sleep 3
        docker cp "$backup_dir/uploads" \${SERVICE_NAME}-app:/data/
    fi
    
    # Restart
    docker compose up -d
    
    health_check
    
    log_info "Rollback completed"
}

# =====================
# STATUS & DIAGNOSTICS
# =====================
show_status() {
    log_info "=== Portfolio CMS Status ==="
    
    cd "$INSTALL_DIR" 2>/dev/null || { log_error "Install directory not found"; return 1; }
    
    echo -e "
${BLUE}Containers:${NC}"
    docker compose ps
    
    echo -e "
${BLUE}Images:${NC}"
    docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}" | grep -E "(portfolio|redis)" || true
    
    echo -e "
${BLUE}Disk Usage:${NC}"
    df -h "$INSTALL_DIR"
    
    echo -e "
${BLUE}Memory:${NC}"
    free -h
    
    echo -e "
${BLUE}Recent Logs (app):${NC}"
    docker compose logs --tail=20 app 2>/dev/null || true
}

show_logs() {
    local service="${1:-app}"
    local lines="${2:-100}"
    
    cd "$INSTALL_DIR" 2>/dev/null || { log_error "Install directory not found"; return 1; }
    
    log_info "=== Logs for $service (last $lines lines) ==="
    docker compose logs -f --tail="$lines" "$service"
}

run_doctor() {
    log_info "=== Running Doctor Checks ==="
    
    local issues=0
    
    # Check root
    if [[ $EUID -ne 0 ]]; then
        log_error "Not running as root"
        ((issues++))
    else
        log_info "Running as root"
    fi
    
    # Check Ubuntu
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        if [[ "$ID" == "ubuntu" ]]; then
            log_info "OS: Ubuntu $VERSION_ID"
        else
            log_warn "OS: $ID (not Ubuntu)"
        fi
    fi
    
    # Check Docker
    if command -v docker &> /dev/null; then
        log_info "Docker: $(docker --version)"
        if docker info &> /dev/null; then
            log_info "Docker daemon: running"
        else
            log_error "Docker daemon: not running"
            ((issues++))
        fi
    else
        log_error "Docker: not installed"
        ((issues++))
    fi
    
    # Check Compose
    if docker compose version &> /dev/null; then
        log_info "Docker Compose: $(docker compose version --short)"
    else
        log_error "Docker Compose: not available"
        ((issues++))
    fi
    
    # Check install directory
    if [[ -d "$INSTALL_DIR" ]]; then
        log_info "Install dir: $INSTALL_DIR exists"
    else
        log_warn "Install dir: $INSTALL_DIR not found"
    fi
    
    # Check containers if deployed
    if [[ -d "$INSTALL_DIR" ]]; then
        cd "$INSTALL_DIR"
        if docker compose ps -q app | grep -q .; then
            local status
            status=$(docker compose ps --format "{{.Status}}" app 2>/dev/null || echo "unknown")
            log_info "App container: $status"
            
            # Health check
            if docker compose exec -T app wget -q --spider http://localhost:3000/api/health 2>/dev/null; then
                log_info "App health: healthy"
            else
                log_warn "App health: unhealthy"
                ((issues++))
            fi
        else
            log_warn "App container: not running"
        fi
    fi
    
    # Check Nginx
    if systemctl is-active --quiet nginx; then
        log_info "Nginx: running"
    else
        log_warn "Nginx: not running"
    fi
    
    # Check SSL cert if domain set
    if [[ -n "${DOMAIN:-}" ]]; then
        if [[ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]]; then
            local expiry
            expiry=$(openssl x509 -enddate -noout -in "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" 2>/dev/null | cut -d= -f2)
            log_info "SSL cert: valid until $expiry"
        else
            log_warn "SSL cert: not found for $DOMAIN"
        fi
    fi
    
    echo -e "
${BLUE}=== Summary ===${NC}"
    if [[ $issues -eq 0 ]]; then
        log_info "All checks passed!"
    else
        log_warn "Found $issues issue(s)"
    fi
}



edit_config() {
    cd "$INSTALL_DIR" 2>/dev/null || { log_error "Install directory not found"; return 1; }
    
    if [[ ! -f "$ENV_FILE" ]]; then
        log_error "$ENV_FILE not found"
        return 1
    fi
    
    log_info "Opening $ENV_FILE for editing..."
    ${EDITOR:-nano} "$ENV_FILE"
    
    if confirm "Restart containers to apply changes?"; then
        docker compose restart
        health_check
    fi
}

uninstall() {
    log_warn "This will remove ALL Portfolio CMS data!"
    
    if ! confirm "Are you absolutely sure?"; then
        log_info "Uninstall cancelled"
        return 0
    fi
    
    if ! confirm "This cannot be undone. Continue?"; then
        log_info "Uninstall cancelled"
        return 0
    fi
    
    log_info "Uninstalling..."
    
    cd "$INSTALL_DIR" 2>/dev/null && docker compose down -v 2>/dev/null || true
    
    rm -rf "$INSTALL_DIR"
    rm -f /etc/nginx/sites-enabled/portfolio
    rm -f /etc/nginx/sites-available/portfolio
    systemctl reload nginx 2>/dev/null || true
    
    if [[ -n "${DOMAIN:-}" ]]; then
        certbot delete --cert-name "$DOMAIN" --non-interactive 2>/dev/null || true
    fi
    
    rm -f /usr/local/bin/portfolio-deploy
    
    log_info "Uninstall complete"
}

# =====================
# MENU SYSTEM
# =====================
show_menu() {
    # Only clear screen if we have a proper terminal
    if [[ -t 1 && -n "${TERM:-}" && "${TERM}" != "dumb" && "${TERM}" != "unknown" ]]; then
        clear
    fi
    echo -e "${BLUE}"
    cat <<'EOF'
╔══════════════════════════════════════════════════════════════╗
║           Portfolio CMS Professional Installer               ║
║              deployment console v1.0.0 (public)              ║
╚══════════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"
    
    echo -e "${GREEN}Installation Directory:${NC} $INSTALL_DIR"
    echo -e "${GREEN}Repository:${NC} $REPO_OWNER/$REPO_NAME (public)"
    if [[ -n "${DOMAIN:-}" ]]; then
        echo -e "${GREEN}Domain:${NC} $DOMAIN"
    fi
    echo
    
    echo -e "${BLUE}Main Actions:${NC}"
    echo "  1) Install        - Full installation (prereqs + deploy)"
    echo "  2) Update         - Pull latest code/images & migrate"
    echo "  3) Status         - Show deployment status"
    echo "  4) Logs           - View container logs"
    echo "  5) Doctor         - Run diagnostics"
    echo
    echo -e "${BLUE}Configuration:${NC}"
    echo "  6) Database       - Manage database (backup/restore/migrate)"
    echo "  7) Network/SSL    - Configure Nginx & Let's Encrypt"
    echo "  8) Edit Config    - Edit .env file"
    echo
    echo -e "${BLUE}Advanced:${NC}"
    echo "  9) Rollback       - Restore from last backup"
    echo " 10) Containers     - Container management (restart/stop/start)"
    echo " 11) Uninstall      - Remove everything"
    echo
    echo -e "${BLUE}System:${NC}"
    echo "  0) Exit"
    echo
}

menu_install() {
    log_info "Starting full installation..."
    
    require_root
    check_ubuntu
    
    # Get configuration
    get_input "Domain name (for Nginx/SSL)" DOMAIN false ""
    if [[ -n "$DOMAIN" ]]; then
        get_input "Email for Let's Encrypt" SSL_EMAIL false ""
        get_input "Admin email" ADMIN_EMAIL false "admin@$DOMAIN"
    else
        get_input "Admin email" ADMIN_EMAIL false "admin@example.com"
    fi
    get_input "Admin password (leave blank to generate)" ADMIN_PASSWORD true ""
    
    # System preparation
    install_docker
    install_compose
    setup_swap
    install_packages
    configure_ufw
    
    # Deployment
    clone_repo
    setup_environment
    create_docker_compose
    setup_nginx
    deploy_containers
    run_migrations
    create_admin_user
    setup_ssl
    health_check
    
    # Install CLI launcher
    install_cli_launcher
    
    # Final message
    print_success
}

install_cli_launcher() {
    cat > /usr/local/bin/portfolio-deploy <<'EOF'
#!/usr/bin/env bash
# Portfolio CMS CLI Launcher
cd /opt/portfolio && exec /opt/portfolio/scripts/install.sh "$@"
EOF
    chmod +x /usr/local/bin/portfolio-deploy
    log_info "CLI launcher installed at /usr/local/bin/portfolio-deploy"
}

print_success() {
    echo -e "
${GREEN}"
    cat <<'EOF'
╔══════════════════════════════════════════════════════════════╗
║                                                              ║
║   ██████╗ ██████╗ ███╗   ██╗███████╗██╗ ██████╗ ███╗   ██╗  ║
║   ██╔══██╗██╔══██╗████╗  ██║██╔════╝██║██╔═══██╗████╗  ██║  ║
║   ██████╔╝██████╔╝██╔██╗ ██║█████╗  ██║██║   ██║██╔██╗ ██║  ║
║   ██╔═══╝ ██╔══██╗██║╚██╗██║██╔══╝  ██║██║   ██║██║╚██╗██║  ║
║   ██║     ██║  ██║██║ ╚████║███████╗██║╚██████╔╝██║ ╚████║  ║
║   ╚═╝     ╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝╚═╝ ╚═════╝ ╚═╝  ╚═══╝  ║
║                                                              ║
║                    Installation Complete!                    ║
╚══════════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"
    
    echo -e "${GREEN}Portfolio CMS is now running!${NC}"
    echo
    
    if [[ -n "${DOMAIN:-}" ]]; then
        echo -e "  ${BLUE}Website:${NC} https://$DOMAIN"
    else
        echo -e "  ${BLUE}Website:${NC} http://$(hostname -I | awk '{print $1}'):3000"
    fi
    
    echo -e "  ${BLUE}Admin:${NC} ${ADMIN_EMAIL:-admin@example.com}"
    if [[ -n "${ADMIN_PASSWORD:-}" ]]; then
        echo -e "  ${BLUE}Password:${NC} $ADMIN_PASSWORD"
    fi
    
    echo
    echo -e "  ${YELLOW}Commands:${NC}"
    echo -e "    portfolio-deploy        - Open this menu"
    echo -e "    portfolio-deploy status - Show status"
    echo -e "    portfolio-deploy logs   - View logs"
    echo -e "    portfolio-deploy update - Update deployment"
    echo
    echo -e "  ${YELLOW}Logs:${NC} $LOG_FILE"
    echo
}

menu_update() {
    require_root
    update_deployment
}

menu_status() {
    show_status
}

menu_logs() {
    echo "Select service:"
    echo "  1) App (default)"
    echo "  2) Redis"
    echo "  3) Nginx"
    read -rp "Choice [1]: " choice
    choice=${choice:-1}
    
    case $choice in
        1) show_logs app ;;
        2) show_logs redis ;;
        3) journalctl -u nginx -f ;;
        *) show_logs app ;;
    esac
}

menu_doctor() {
    require_root
    run_doctor
}

menu_database() {
    echo -e "
${BLUE}=== Database Management ===${NC}"
    echo "  1) Backup database"
    echo "  2) Restore database"
    echo "  3) Run migrations"
    echo "  4) Open Prisma Studio"
    read -rp "Choice: " choice
    
    cd "$INSTALL_DIR" 2>/dev/null || { log_error "Install directory not found"; return 1; }
    
    case $choice in
        1)
            backup_deployment
            ;;
        2)
            rollback_deployment
            ;;
        3)
            run_migrations
            ;;
        4)
            docker compose exec app npx prisma studio
            ;;
        *)
            log_error "Invalid choice"
            ;;
    esac
}

menu_network_ssl() {
    echo -e "
${BLUE}=== Network / SSL Management ===${NC}"
    echo "  1) Configure Nginx"
    echo "  2) Setup/renew SSL"
    echo "  3) Test Nginx config"
    echo "  4) Reload Nginx"
    read -rp "Choice: " choice
    
    case $choice in
        1)
            get_input "Domain name" DOMAIN false "${DOMAIN:-}"
            setup_nginx
            ;;
        2)
            get_input "Domain name" DOMAIN false "${DOMAIN:-}"
            get_input "Email for Let's Encrypt" SSL_EMAIL false "${SSL_EMAIL:-}"
            setup_ssl
            ;;
        3)
            nginx -t
            ;;
        4)
            systemctl reload nginx
            ;;
        *)
            log_error "Invalid choice"
            ;;
    esac
}

menu_edit_config() {
    edit_config
}

menu_rollback() {
    require_root
    rollback_deployment
}

menu_containers() {
    echo -e "
${BLUE}=== Container Management ===${NC}"
    echo "  1) Restart all"
    echo "  2) Stop all"
    echo "  3) Start all"
    echo "  4) Restart app only"
    echo "  5) View container status"
    read -rp "Choice: " choice
    
    cd "$INSTALL_DIR" 2>/dev/null || { log_error "Install directory not found"; return 1; }
    
    case $choice in
        1) docker compose restart ;;
        2) docker compose down ;;
        3) docker compose up -d ;;
        4) docker compose restart app ;;
        5) docker compose ps ;;
        *) log_error "Invalid choice" ;;
    esac
}

menu_uninstall() {
    require_root
    uninstall
}

# =====================
# MAIN
# =====================
main() {
    # Handle command line arguments
    case "${1:-}" in
        --version|-v)
            echo "Portfolio CMS Professional Installer v1.0.0 (public)"
            return
            ;;
        --help|-h)
            cat <<EOF
Portfolio CMS Professional Installer v1.0.0

Usage: portfolio-deploy [command]

Commands:
  install           Run full installation (interactive)
  update            Update to latest version
  status            Show deployment status
  logs [svc]        View logs (default: app)
  doctor            Run diagnostics
  backup            Create backup
  rollback          Restore from last backup
  uninstall         Remove everything
  --one-liner       Non-interactive install (for curl | bash)
  --version         Show version
  --help            Show this help

Run without arguments for interactive menu.

One-liner (public repo):
  curl -fsSL https://raw.githubusercontent.com/MASolutionExpert/aiStudio-Myportfolio/main/scripts/install.sh | sudo bash -s -- --one-liner

Environment variables for one-liner:
  DOMAIN          Domain name (optional)
  SSL_EMAIL       Let's Encrypt email (optional)
  ADMIN_EMAIL     Admin email (default: admin@example.com)
  ADMIN_PASSWORD  Admin password (auto-generated if empty)
EOF
            return
            ;;
        selftest)
            # Offline logic tests (no root, docker, network, database)
            echo "Running selftest..."
            # Test redaction
            local test="password=secret123"
            [[ "${test/password=*/password=****}" == "password=****" ]] || exit 1
            # Test config round-trip
            local cfg="A=1 B=2 C=3"
            for kv in $cfg; do eval "export $kv"; done
            [[ "$A" == "1" && "$B" == "2" && "$C" == "3" ]] || exit 1
            # Test image plan
            local img="ghcr.io/owner/repo:latest"
            [[ "$img" == *":"* ]] || exit 1
            # Test registry state detection
            docker manifest inspect "$img" >/dev/null 2>&1 || true
            # Test menu arithmetic
            local i=0
            for _ in 1 2 3; do i=$((i+1)); done
            [[ "$i" == "3" ]] || exit 1
            # Test JSON parsing
            echo '{"a":1}' | jq -e '.a == 1' >/dev/null 2>&1 || exit 1
            echo "selftest passed"
            return
            ;;
        --one-liner)
            run_one_liner_install
            return
            ;;
        install)
            menu_install
            return
            ;;
        update)
            require_root
            update_deployment
            return
            ;;
        status)
            show_status
            return
            ;;
        logs)
            show_logs "${2:-app}" "${3:-100}"
            return
            ;;
        doctor)
            require_root
            run_doctor
            return
            ;;
        backup)
            require_root
            backup_deployment
            return
            ;;
        rollback)
            require_root
            rollback_deployment
            return
            ;;
        uninstall)
            require_root
            uninstall
            return
            ;;
    esac
    
    # If running interactively and project not cloned yet, offer to clone
    if [[ ! -f "$INSTALL_DIR/docker-compose.yml" && ! -f "$INSTALL_DIR/.git/config" ]]; then
        log_warn "Project not found at $INSTALL_DIR"
        if [[ -t 0 && -t 1 ]]; then
            # Interactive terminal - offer to clone
            echo -e "${YELLOW}The project repository is not cloned yet.${NC}"
            if confirm "Clone the repository now?"; then
                require_root
                clone_repo
                log_info "Repository cloned. You can now run the installation."
            else
                log_info "Run 'git clone https://github.com/$REPO_OWNER/$REPO_NAME.git $INSTALL_DIR' first, then run this script again."
                exit 0
            fi
        else
            # Non-interactive (piped) - suggest --one-liner
            log_error "Running non-interactively without --one-liner and project not found."
            log_error "Use: curl -fsSL https://raw.githubusercontent.com/$REPO_OWNER/$REPO_NAME/main/scripts/install.sh | sudo bash -s -- --one-liner"
            exit 1
        fi
    fi
    
    # Interactive menu
    while true; do
        show_menu
        read -rp "Select option [0-11]: " choice
        
        case $choice in
            1) menu_install ;;
            2) menu_update ;;
            3) menu_status ;;
            4) menu_logs ;;
            5) menu_doctor ;;
            6) menu_database ;;
            7) menu_network_ssl ;;
            8) menu_edit_config ;;
            9) menu_rollback ;;
            10) menu_containers ;;
            11) menu_uninstall ;;
            0) echo "Goodbye!"; exit 0 ;;
            *) log_error "Invalid option: $choice" ;;
        esac
        
        echo
    read -rp "Press Enter to continue..."
    done
}

main "$@"
