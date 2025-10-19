#!/bin/bash
# ================================
# Pterodactyl Panel Full Script
# Made for Ubuntu 22.04 / 24.04
# ================================

set -e

echo "------------------------------------"
echo "     PTERODACTYL PANEL INSTALLER"
echo "------------------------------------"
echo "Select an option:"
echo "1) Uninstall old setup"
echo "2) Install new panel"
echo "------------------------------------"
read -p "Enter choice (1 or 2): " choice

# ================================
# OPTION 1 - UNINSTALL
# ================================
if [ "$choice" == "1" ]; then
    echo "🧹 Removing old Pterodactyl installation..."
    sudo systemctl stop nginx mariadb php8.2-fpm || true
    sudo rm -rf /var/www/pterodactyl
    sudo rm -f /etc/nginx/sites-enabled/pterodactyl.conf
    sudo rm -f /etc/nginx/sites-available/pterodactyl.conf
    sudo apt purge -y nginx mariadb-server php* || true
    sudo apt autoremove -y
    sudo apt clean
    echo "✅ Old Pterodactyl and related packages removed successfully!"
    exit 0
fi

# ================================
# OPTION 2 - INSTALL
# ================================
if [ "$choice" == "2" ]; then
    echo "🚀 Starting Pterodactyl installation..."
    sudo apt update -y && sudo apt upgrade -y
    sudo apt install -y software-properties-common curl apt-transport-https ca-certificates gnupg unzip git

    echo "📦 Installing PHP, MariaDB, Nginx, and Composer..."
    sudo add-apt-repository ppa:ondrej/php -y
    sudo apt update -y
    sudo apt install -y nginx mariadb-server php8.2 php8.2-fpm php8.2-cli php8.2-mbstring php8.2-bcmath php8.2-json php8.2-common php8.2-mysql php8.2-xml php8.2-curl composer

    echo "🗄️ Setting up MySQL..."
    sudo mysql -e "CREATE DATABASE panel;"
    sudo mysql -e "CREATE USER 'pterodactyl'@'127.0.0.1' IDENTIFIED BY 'StrongPass123!';"
    sudo mysql -e "GRANT ALL PRIVILEGES ON panel.* TO 'pterodactyl'@'127.0.0.1' WITH GRANT OPTION;"
    sudo mysql -e "FLUSH PRIVILEGES;"

    echo "📁 Installing Pterodactyl Panel..."
    sudo mkdir -p /var/www/pterodactyl
    sudo chown -R www-data:www-data /var/www/pterodactyl
    cd /var/www/pterodactyl
    sudo -u www-data composer create-project --no-dev pterodactyl/panel .

    echo "⚙️ Configuring environment..."
    cp .env.example .env
    php artisan key:generate --force

    sed -i "s|APP_URL=.*|APP_URL=http://$(hostname -I | awk '{print $1}')|" .env
    sed -i "s|DB_HOST=.*|DB_HOST=127.0.0.1|" .env
    sed -i "s|DB_DATABASE=.*|DB_DATABASE=panel|" .env
    sed -i "s|DB_USERNAME=.*|DB_USERNAME=pterodactyl|" .env
    sed -i "s|DB_PASSWORD=.*|DB_PASSWORD=StrongPass123!|" .env

    echo "🧱 Migrating database..."
    php artisan migrate --seed --force

    echo "👤 Creating admin account..."
    php artisan p:user:make --email=admin@localhost --admin=1 --username=admin --name-first=Admin --name-last=User --password=Admin123!

    echo "🌐 Setting up Nginx..."
    cat > /etc/nginx/sites-available/pterodactyl.conf <<'EOF'
server {
    listen 80;
    server_name _;
    root /var/www/pterodactyl/public;
    index index.php;

    access_log /var/log/nginx/pterodactyl.access.log;
    error_log /var/log/nginx/pterodactyl.error.log;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php\$ {
        include fastcgi_params;
        fastcgi_split_path_info ^(.+\.php)(/.+)\$;
        fastcgi_pass unix:/var/run/php/php8.2-fpm.sock;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_param HTTP_PROXY "";
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF

    sudo ln -s /etc/nginx/sites-available/pterodactyl.conf /etc/nginx/sites-enabled/
    sudo rm -f /etc/nginx/sites-enabled/default
    sudo nginx -t
    sudo systemctl restart nginx
    sudo systemctl enable nginx mariadb php8.2-fpm

    echo "----------------------------------------"
    echo "✅ INSTALLATION COMPLETE"
    echo "----------------------------------------"
    echo "Panel URL: http://$(hostname -I | awk '{print $1}')"
    echo "Login Email: admin@localhost"
    echo "Password: Admin123!"
    echo "Database: panel"
    echo "DB User: pterodactyl"
    echo "DB Pass: StrongPass123!"
    echo "----------------------------------------"
    echo "Open the URL in your browser to access the panel."
    echo "----------------------------------------"
else
    echo "❌ Invalid option. Please run the script again and choose 1 or 2."
    exit 1
fi
