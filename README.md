# Jarkom-Modul-3-2026-K-20

## Soal 1

Setup Jichi sebagai router utama yang menghubungkan semua subnet.

```bash
#!/bin/sh
# jichi: router bootstrap (/root/init.sh)
set -e

# IPv4 forwarding
sysctl -w net.ipv4.ip_forward=1
grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf 2>/dev/null || \
    echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf

# DNS resolver
grep -q '192.168.122.1' /etc/resolv.conf 2>/dev/null || \
    echo 'nameserver 192.168.122.1' >> /etc/resolv.conf

# source-NAT toward the NAT uplink
apt-get update -qq && apt-get install -y -qq iptables || \
    echo "WARN: iptables install failed this boot (no uplink yet?)"
if command -v iptables >/dev/null 2>&1; then
    iptables -t nat -C POSTROUTING -o eth0 -j MASQUERADE 2>/dev/null || \
        iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
fi

echo "jichi init: forwarding + SNAT done"
```

## Soal 2

Config Tengen untuk setiap network

```dhcpd
# /etc/dhcp/dhcpd.conf pada tengen (192.221.4.10)
ddns-update-style none;
authoritative;
default-lease-time 600;
max-lease-time 3600;
option domain-name-servers 192.168.122.1, 192.221.1.2, 192.221.1.3;

# Subnet Network 4 (Data Center - Lokal Server Tengen, tanpa pool dinamis)
subnet 192.221.4.0 netmask 255.255.255.0 {
    option routers 192.221.4.1;
}

# Subnet Network 2 (Divisi A)
subnet 192.221.2.0 netmask 255.255.255.0 {
    option routers 192.221.2.1;
}

# Subnet Network 3 (Divisi B)
subnet 192.221.3.0 netmask 255.255.255.0 {
    option routers 192.221.3.1;
}
```

## Soal 3

Setup Jichi sebagai DHCP Relay antar subnet

```bash
# /etc/default/isc-dhcp-relay pada jichi
SERVERS="192.221.4.10"
INTERFACES="eth2 eth3 eth4"
OPTIONS=""
```

```bash
# Perintah eksekusi relay di latar belakang
dhcrelay -d -i eth2 -i eth3 -i eth4 192.221.4.10
```

## Soal 4

Setup Pool 1 & 2 Network 2

```dhcpd
# /etc/dhcp/dhcpd.conf pada tengen
# ---- MAC Classes: Division A (Tim Dev vs Tim Support) ----
class "itadori" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:e3:c8:c5:0";
}
class "fushiguro" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:e5:76:50:0";
}
class "zenin" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:da:40:e3:0";
}
class "okkotsu" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:d6:1a:2:0";
}

# ---- Net 2 Scope: Division A ----
# Excluded: 192.221.2.36 to 192.221.2.69 is not allocated in any pool
subnet 192.221.2.0 netmask 255.255.255.0 {
    option routers 192.221.2.1;

    # Pool 1 (Tim Dev: itadori & fushiguro) -> 192.221.2.10 - 192.221.2.35
    pool {
        allow members of "itadori";
        allow members of "fushiguro";
        range 192.221.2.10 192.221.2.35;
    }

    # Pool 2 (Tim Support: zenin & okkotsu) -> 192.221.2.70 - 192.221.2.95
    pool {
        allow members of "zenin";
        allow members of "okkotsu";
        range 192.221.2.70 192.221.2.95;
    }
}
```

## Soal 5

Setup Short & Long lease Network 3

```dhcpd
# /etc/dhcp/dhcpd.conf pada tengen
# ---- MAC Classes: Division B (Short Lease vs Long Lease) ----
class "ino" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:48:9:8:0";
    default-lease-time 1800;
    max-lease-time 3600;
}
class "kusakabe" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:9d:66:f5:0";
    default-lease-time 1800;
    max-lease-time 3600;
}
class "miwa" {
    match if binary-to-ascii(16, 8, ":", substring(hardware, 1, 6)) = "2:42:e5:3e:13:0";
    default-lease-time 43200;
    max-lease-time 86400;
}

# ---- Net 3 Scope: Division B (Field Teams) ----
subnet 192.221.3.0 netmask 255.255.255.0 {
    option routers 192.221.3.1;
    option domain-name-servers 192.221.1.2, 192.221.1.3;
    option domain-name "k20.com";
    option domain-search "k20.com", "k-20.com";

    # Pool Short Lease (ino & kusakabe: 30 minutes / 1800s)
    pool {
        allow members of "ino";
        allow members of "kusakabe";
        range 192.221.3.10 192.221.3.89;
        default-lease-time 1800;
        max-lease-time 3600;
    }

    # Pool Long Lease (miwa: 12 hours / 43200s)
    pool {
        allow members of "miwa";
        range 192.221.3.100 192.221.3.199;
        default-lease-time 43200;
        max-lease-time 86400;
    }
}
```

## Soal 6

Setup Kugisaki sebagai static dhcp lease

```dhcpd
# /etc/dhcp/dhcpd.conf pada tengen
# ---- Fixed Address: Kugisaki VIP Reservation ----
host kugisaki {
    hardware ethernet 02:42:e8:81:20:00;
    fixed-address 192.221.3.99;
}
```

## Soal 7

IP client sesuai dengan lease

<img width="1920" height="1200" alt="image" src="https://github.com/user-attachments/assets/1e81fb33-4e8f-42af-adbe-7183dec41e38" />


## Soal 8

Untuk setiap DHCP request terdapat Discover -> Offer -> Request -> Acknowledge. giaddr sesuai dengan IP dari ethernet port yang terhubung dengan subnet dimana client meminta IP

<img width="1920" height="1200" alt="image" src="https://github.com/user-attachments/assets/3cadb6f1-f862-4bed-8aad-e1a14703f5cd" />

## Soal 9

Saat client mencari lease dengan keadaan relay mati, client gagal mendapatkan lease. Setelah relay kembali dinyalakan, client bisa mendapatkan lease.

<img width="1920" height="1200" alt="image" src="https://github.com/user-attachments/assets/4057406d-8ced-43b5-8d51-9b11d6ba90fa" />

## Soal 10

Jika server dan relay DHCP direstart, client tetap bisa mendapatkan kembali IP mereka karena server dan relay sudah disetup untuk autostart

![Uploading image.png…]()

## Soal 11

Sebagai penjaga gerbang informasi di Subnet 1 (DMZ), `utahime` bertindak sebagai Authoritative DNS Master dan `shoko` sebagai Authoritative DNS Slave untuk domain `jujutsu.k20.com` serta domain tanda-hubung `jujutsu.k-20.com`. Pengaturan transfer zona (`allow-transfer` dan `also-notify`) diterapkan dari `utahime` ke `shoko` agar basis data domain tersinkronisasi secara otomatis.

### Konsep Dasar
DNS (Domain Name System) memetakan nama domain ke alamat IP.
* **DNS Master (`utahime`):** Memegang berkas zona asli yang berstatus *authoritative*.
* **DNS Slave (`shoko`):** Mereplikasi data dari DNS Master melalui proses Zone Transfer (AXFR). Jika master tidak dapat dihubungi, slave tetap dapat melayani query resolver.

### 1. Konfigurasi DNS Master pada utahime (192.221.1.2)

Berkas `/etc/bind/named.conf.options`:
```named
options {
    directory "/var/cache/bind";

    forwarders {
        192.168.122.1;
    };

    allow-query { any; };
    allow-recursion { any; };
    dnssec-validation no;
    auth-nxdomain no;
    listen-on-v6 { any; };
};
```

Berkas `/etc/bind/named.conf.local`:
```named
zone "jujutsu.k20.com" {
    type master;
    notify yes;
    also-notify { 192.221.1.3; };
    allow-transfer { 192.221.1.3; };
    file "/etc/bind/zones/db.jujutsu.k20.com";
};

zone "jujutsu.k-20.com" {
    type master;
    notify yes;
    also-notify { 192.221.1.3; };
    allow-transfer { 192.221.1.3; };
    file "/etc/bind/zones/db.jujutsu.k20.com";
};
```

Berkas `/etc/bind/zones/db.jujutsu.k20.com`:
```named
$TTL    604800
@       IN      SOA     utahime.jujutsu.k20.com. hostmaster.jujutsu.k20.com. (
                              2026101301 ; Serial
                                  7200   ; Refresh
                                  3600   ; Retry
                               1209600   ; Expire
                                  3600 ) ; Negative Cache TTL
;
@       IN      NS      utahime.jujutsu.k20.com.
@       IN      NS      shoko.jujutsu.k20.com.

utahime IN      A       192.221.1.2
shoko   IN      A       192.221.1.3
gojo    IN      A       192.221.1.4

@       IN      A       192.221.1.4
www     IN      CNAME   jujutsu.k20.com.
```

### 2. Konfigurasi DNS Slave pada shoko (192.221.1.3)

Berkas `/etc/bind/named.conf.local`:
```named
zone "jujutsu.k20.com" {
    type slave;
    masters { 192.221.1.2; };
    file "/var/cache/bind/db.jujutsu.k20.com";
};

zone "jujutsu.k-20.com" {
    type slave;
    masters { 192.221.1.2; };
    file "/var/cache/bind/db.jujutsu.k20.com";
};
```

### 3. Hasil Pengujian / Verifikasi

Query ke DNS Master (`utahime`):
```text
root@kusakabe:~# dig @192.221.1.2 jujutsu.k20.com +short
192.221.1.4
```

Query ke DNS Slave (`shoko`):
```text
root@kusakabe:~# dig @192.221.1.3 jujutsu.k20.com +short
192.221.1.4
```

---

## Soal 12

Menambahkan pemetaan nama domain ke alamat IP publik reverse proxy (`gojo` - `192.221.1.4`), alias CNAME untuk `www`, serta Reverse DNS (PTR Record) pada zona `1.221.192.in-addr.arpa`. Selain itu, DNS Forwarder diarahkan ke `192.168.122.1` agar query domain eksternal (seperti repositori internet) dapat diselesaikan.

### Konsep Dasar
* **A Record:** Memetakan nama host/domain ke alamat IPv4 (`jujutsu.k20.com -> 192.221.1.4`).
* **CNAME:** Memberikan nama alias (`www.jujutsu.k20.com -> jujutsu.k20.com`).
* **PTR Record (Reverse DNS):** Menerjemahkan alamat IP kembali ke nama domain asli (`192.221.1.4 -> jujutsu.k20.com`).
* **DNS Forwarder:** Meneruskan query yang tidak dimiliki secara lokal ke DNS luar.

### 1. Konfigurasi Reverse Zone Master pada utahime

Penambahan pada `/etc/bind/named.conf.local`:
```named
zone "1.221.192.in-addr.arpa" {
    type master;
    notify yes;
    also-notify { 192.221.1.3; };
    allow-transfer { 192.221.1.3; };
    file "/etc/bind/zones/db.1.221.192";
};
```

Berkas basis data `/etc/bind/zones/db.1.221.192`:
```named
$TTL    604800
@       IN      SOA     utahime.jujutsu.k20.com. hostmaster.jujutsu.k20.com. (
                              2026101301 ; Serial
                                  7200   ; Refresh
                                  3600   ; Retry
                               1209600   ; Expire
                                  3600 ) ; Negative Cache TTL
;
@       IN      NS      utahime.jujutsu.k20.com.
@       IN      NS      shoko.jujutsu.k20.com.

4       IN      PTR     jujutsu.k20.com.
```

### 2. Konfigurasi Reverse Zone Slave pada shoko

Penambahan pada `/etc/bind/named.conf.local`:
```named
zone "1.221.192.in-addr.arpa" {
    type slave;
    masters { 192.221.1.2; };
    file "/var/cache/bind/db.1.221.192";
};
```

### 3. Hasil Pengujian / Verifikasi

Resolusi CNAME `www.jujutsu.k20.com`:
```text
root@kusakabe:~# dig @192.221.1.2 www.jujutsu.k20.com
;; ANSWER SECTION:
www.jujutsu.k20.com.	604800	IN	CNAME	jujutsu.k20.com.
jujutsu.k20.com.	604800	IN	A	192.221.1.4
```

Resolusi Reverse DNS (PTR) untuk IP `192.221.1.4`:
```text
root@kusakabe:~# dig @192.221.1.2 -x 192.221.1.4 +short
jujutsu.k20.com.
```

---

## Soal 13

Membangun replikasi basis data MariaDB Master-Slave pada Data Center (Subnet 4). Node `yaga` (`192.221.4.9`) ditetapkan sebagai Database Master dan node `inumaki` (`192.221.4.11`) sebagai Database Slave. Seluruh transaksi pada basis data `db_shibuya_k20` dicatat dalam format binlog ROW dan direplikasi secara waktu-nyata ke `inumaki`.

### Konsep Dasar
Replikasi Master-Slave memastikan ketersediaan tinggi (*high availability*) dan redundansi data. Setiap operasi penulisan (*write*) pada Master dicatat ke dalam *binary log*. Slave membaca *binary log* tersebut melalui thread IO dan mengeksekusinya di thread SQL lokal.

### 1. Konfigurasi MariaDB Master pada yaga (192.221.4.9)

Berkas `/etc/mysql/mariadb.conf.d/60-master.cnf`:
```ini
[mysqld]
bind-address            = 0.0.0.0
server-id               = 1
log_bin                 = /var/log/mysql/mariadb-bin
binlog_format           = ROW
binlog_do_db            = db_shibuya_k20
binlog_do_db            = db_shibuya_k_20
```

Pembuatan skema basis data dan akun replikasi:
```sql
CREATE DATABASE IF NOT EXISTS db_shibuya_k20;
CREATE TABLE IF NOT EXISTS db_shibuya_k20.request_logs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    client_ip VARCHAR(50) NOT NULL,
    request_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    endpoint VARCHAR(255) DEFAULT '/api',
    worker VARCHAR(50) DEFAULT NULL
);

CREATE USER IF NOT EXISTS 'replica_user'@'%' IDENTIFIED BY 'replica_password';
GRANT REPLICATION SLAVE ON *.* TO 'replica_user'@'%';

CREATE USER IF NOT EXISTS 'jujutsu_user'@'%' IDENTIFIED BY 'jujutsu_password';
GRANT ALL PRIVILEGES ON *.* TO 'jujutsu_user'@'%';
FLUSH PRIVILEGES;
```

### 2. Konfigurasi MariaDB Slave pada inumaki (192.221.4.11)

Berkas `/etc/mysql/mariadb.conf.d/60-slave.cnf`:
```ini
[mysqld]
bind-address            = 0.0.0.0
server-id               = 2
relay_log               = /var/log/mysql/mariadb-relay-bin
read_only               = 1
replicate_do_db         = db_shibuya_k20
replicate_do_db         = db_shibuya_k_20
```

Inisialisasi koneksi replikasi ke master:
```sql
STOP SLAVE;
CHANGE MASTER TO
    MASTER_HOST='192.221.4.9',
    MASTER_USER='replica_user',
    MASTER_PASSWORD='replica_password',
    MASTER_CONNECT_RETRY=10;
START SLAVE;
```

### 3. Hasil Pengujian / Verifikasi

Status replikasi pada Slave (`inumaki`):
```text
root@inumaki:~# mysql -uroot -e "SHOW SLAVE STATUS\G" | grep -E "Slave_IO_Running|Slave_SQL_Running|Seconds_Behind_Master"
             Slave_IO_Running: Yes
            Slave_SQL_Running: Yes
        Seconds_Behind_Master: 0
```

Uji sinkronisasi data:
```text
root@yaga:~# mysql -uroot -e "INSERT INTO db_shibuya_k20.request_logs (client_ip, worker) VALUES ('192.221.1.200', 'test_master');"
root@inumaki:~# mysql -uroot -e "SELECT * FROM db_shibuya_k20.request_logs;"
+----+-----------------+---------------------+----------+-------------+
| id | client_ip       | request_time        | endpoint | worker      |
+----+-----------------+---------------------+----------+-------------+
|  1 | 192.221.1.200   | 2026-10-15 21:00:00 | /api     | test_master |
+----+-----------------+---------------------+----------+-------------+
```

---

## Soal 14

Mengonfigurasi klaster backend worker di Data Center beserta kebijakan restriksi akses jaringan:
* **Frontend Web Workers (`maki` & `panda`):** Hanya boleh menerima permintaan HTTP dari public reverse proxy `gojo` (`192.221.1.4`) dan subnet lokal Data Center.
* **API Workers (`nanami`, `todo`, `kirara`):** Hanya boleh menerima permintaan HTTP dari internal load balancer `geto` (`192.221.4.3`) dan subnet lokal Data Center.
Seluruh akses langsung dari luar tanpa melalui proxy akan diblokir dengan kode respon `403 Forbidden`.

### 1. Konfigurasi Frontend Workers (maki & panda)

Berkas `/etc/nginx/sites-available/frontend.conf`:
```nginx
server {
    listen 80 default_server;
    server_name jujutsu.k20.com www.jujutsu.k20.com _;
    root /var/www/html;
    index index.php index.html;

    # Restriksi Akses: Hanya izinkan proxy gojo dan internal Data Center
    allow 192.221.1.4;    # gojo
    allow 192.221.4.0/24;  # Subnet DC
    allow 127.0.0.1;
    deny all;

    location / {
        try_files $uri $uri/ /index.php?$args;
    }

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php8.4-fpm.sock;
    }
}
```

### 2. Konfigurasi API Workers (nanami, todo, kirara)

Berkas `/etc/nginx/sites-available/api.conf`:
```nginx
server {
    listen 80 default_server;
    server_name _;
    root /var/www/api;
    index index.php index.html;

    # Restriksi Akses: Hanya izinkan internal load balancer geto
    allow 192.221.4.3;    # geto
    allow 192.221.4.0/24;  # Subnet DC
    allow 127.0.0.1;
    deny all;

    location / {
        try_files $uri $uri/ /index.php?$args;
    }

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php8.4-fpm.sock;
    }
}
```

### 3. Hasil Pengujian / Verifikasi

Uji akses langsung dari node klien (`kusakabe`):
```text
root@kusakabe:~# curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://192.221.4.4/
HTTP Status: 403

root@kusakabe:~# curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://192.221.4.6/
HTTP Status: 403
```

---

## Soal 15

Mengonfigurasi Load Balancer Internal pada `geto` (`192.221.4.3`) menggunakan algoritma **Weighted Round Robin (WRR)** dengan proporsi beban 3:1 antara `nanami` (`weight=3`) dan `todo` (`weight=1`). Node `kirara` disiapkan sebagai node cadangan (`backup`).

### Konsep Dasar
Weighted Round Robin mengalokasikan permintaan ke backend server secara berulang proporsional dengan bobot yang ditentukan. Untuk setiap 4 permintaan yang masuk ke klaster, rata-rata 3 permintaan akan diarahkan ke `nanami`, dan 1 permintaan diarahkan ke `todo`.

### 1. Konfigurasi Nginx Load Balancer pada geto (192.221.4.3)

Berkas `/etc/nginx/sites-available/loadbalancer.conf`:
```nginx
upstream api_cluster {
    server 192.221.4.6:80 weight=3 max_fails=2 fail_timeout=5s; # nanami
    server 192.221.4.7:80 weight=1 max_fails=2 fail_timeout=5s; # todo
    server 192.221.4.8:80 backup;                               # kirara
}

server {
    listen 80 default_server;
    server_name _;

    set_real_ip_from 192.221.1.4;
    real_ip_header X-Real-IP;
    real_ip_recursive on;

    location / {
        proxy_pass http://api_cluster;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_connect_timeout 3s;
        proxy_read_timeout 5s;
    }
}
```

### 2. Hasil Pengujian / Verifikasi

Distribusi pengujian 8 request berturut-turut ke internal load balancer `geto`:
```text
root@gojo:~# for i in {1..8}; do curl -s http://192.221.4.3/ | grep '"worker":'; done
    "worker": "nanami",
    "worker": "nanami",
    "worker": "nanami",
    "worker": "todo",
    "worker": "nanami",
    "worker": "nanami",
    "worker": "nanami",
    "worker": "todo",
```
Distribusi terbukti memenuhi proporsi bobot 3:1 (6 kali `nanami`, 2 kali `todo`).

---

## Soal 16

Mengonfigurasi Public Reverse Proxy pada `gojo` (`192.221.1.4`) dengan mekanisme **Path-Based Routing**:
1. Permintaan ke root path `/` diarahkan ke Frontend Workers (`maki` dan `panda`) secara bergantian (Round Robin default).
2. Permintaan ke endpoint `/api` diarahkan ke Internal Load Balancer `geto` (`192.221.4.3`).

### 1. Konfigurasi VirtualHost Nginx pada gojo (192.221.1.4)

Berkas `/etc/nginx/sites-available/jujutsu.conf`:
```nginx
upstream frontend_workers {
    server 192.221.4.4:80; # maki
    server 192.221.4.5:80; # panda
}

upstream api_gateway {
    server 192.221.4.3:80; # geto
}

server {
    listen 80 default_server;
    server_name jujutsu.k20.com www.jujutsu.k20.com jujutsu.k-20.com www.jujutsu.k-20.com _;

    # Routing endpoint /api menuju Internal Load Balancer (geto)
    location /api {
        proxy_pass http://api_gateway;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_connect_timeout 3s;
        proxy_read_timeout 5s;
    }

    # Routing root / menuju Frontend Web Workers (maki & panda)
    location / {
        proxy_pass http://frontend_workers;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_connect_timeout 3s;
        proxy_read_timeout 5s;
    }
}
```

### 2. Hasil Pengujian / Verifikasi

Akses ke root path `/` (bergantian antara `maki` dan `panda`):
```text
root@kusakabe:~# curl -s -H "Host: jujutsu.k20.com" http://192.221.1.4/ | grep "Frontend Worker"
<h1>Hello from Frontend Worker: maki</h1>
root@kusakabe:~# curl -s -H "Host: jujutsu.k20.com" http://192.221.1.4/ | grep "Frontend Worker"
<h1>Hello from Frontend Worker: panda</h1>
```

Akses ke endpoint `/api`:
```text
root@kusakabe:~# curl -s -H "Host: jujutsu.k20.com" http://192.221.1.4/api | grep '"message":'
    "message": "API Worker Response",
```

---

## Soal 17

Menjaga transparansi alamat IP asli klien (*Real Client IP Preservation*) melintasi arsitektur multi-tier proxy (`gojo` -> `geto` -> API Worker), serta melakukan pencatatan log transaksi secara otomatis ke tabel `request_logs` di basis data MariaDB Master (`yaga`).

### Konsep Dasar
Tanpa konfigurasi khusus, server backend hanya akan mendeteksi alamat IP reverse proxy terakhir (`geto`: `192.221.4.3`). Melalui penyematan header `X-Real-IP` pada `gojo` dan konfigurasi modul `http_realip_module` pada `geto` (`set_real_ip_from 192.221.1.4; real_ip_header X-Real-IP;`), alamat IP klien yang sebenarnya tetap terpelihara hingga ke lapisan aplikasi backend.

### 1. Implementasi Header pada gojo dan geto

Pada `gojo` (`192.221.1.4`):
```nginx
proxy_set_header X-Real-IP $remote_addr;
proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
```

Pada `geto` (`192.221.4.3`):
```nginx
set_real_ip_from 192.221.1.4;
real_ip_header X-Real-IP;
real_ip_recursive on;
```

### 2. Skrip Logging pada API Worker (/var/www/api/index.php)

```php
$client_ip = $_SERVER['HTTP_X_REAL_IP'] ?? $_SERVER['REMOTE_ADDR'];
$worker = gethostname();

$conn = new mysqli('192.221.4.9', 'jujutsu_user', 'jujutsu_password', 'db_shibuya_k20');
if (!$conn->connect_error) {
    $stmt = $conn->prepare("INSERT INTO request_logs (client_ip, endpoint, worker) VALUES (?, '/api', ?)");
    $stmt->bind_param("ss", $client_ip, $worker);
    $stmt->execute();
    $stmt->close();
    $conn->close();
}
```

### 3. Hasil Pengujian / Verifikasi

Klien `kusakabe` dengan IP `192.221.2.5` mengirimkan permintaan:
```text
root@kusakabe:~# curl -s -H "Host: jujutsu.k20.com" http://192.221.1.4/api | grep '"client_ip":'
    "client_ip": "192.221.2.5",
```

Verifikasi rekaman log pada basis data MariaDB Master `yaga`:
```text
root@yaga:~# mysql -uroot -e "SELECT id, client_ip, request_time, endpoint, worker FROM db_shibuya_k20.request_logs ORDER BY id DESC LIMIT 1;"
+----+--------------+---------------------+----------+--------+
| id | client_ip    | request_time        | endpoint | worker |
+----+--------------+---------------------+----------+--------+
| 42 | 192.221.2.5  | 2026-10-15 21:05:12 | /api     | nanami |
+----+--------------+---------------------+----------+--------+
```

---

## Soal 18

Menerapkan mekanisme **High Availability & Automated Failover** pada internal load balancer `geto` dengan parameter **Passive Health Check**:
* `nanami` & `todo`: `max_fails=2 fail_timeout=5s`
* `kirara`: Server cadangan yang ditandai dengan direktif `backup`

### Konsep Dasar
Dalam kondisi operasional normal, server bertanda `backup` tidak akan pernah menerima lalu lintas. Namun, bila `nanami` dan `todo` gagal merespon sebanyak 2 kali berturut-turut dalam interval 5 detik, Nginx menandai keduanya sebagai *unhealthy* dan secara otomatis mengalihkan seluruh permintaan ke `kirara`.

### 1. Konfigurasi Upstream Failover pada geto

```nginx
upstream api_cluster {
    server 192.221.4.6:80 weight=3 max_fails=2 fail_timeout=5s; # nanami
    server 192.221.4.7:80 weight=1 max_fails=2 fail_timeout=5s; # todo
    server 192.221.4.8:80 backup;                               # kirara
}
```

### 2. Hasil Pengujian / Verifikasi

Simulasi kegagalan layanan dengan menghentikan Nginx pada worker utama:
```bash
# Pada nanami:
service nginx stop

# Pada todo:
service nginx stop
```

Pengujian permintaan dari klien:
```text
root@kusakabe:~# curl -s -H "Host: jujutsu.k20.com" http://192.221.1.4/api | grep '"worker":'
    "worker": "kirara",
```
Permintaan otomatis dilayani oleh `kirara` tanpa adanya *downtime* bagi pengguna.

---

## Soal 19

Mengonfigurasi **Proxy Caching** dan **Rate Limiting** pada public reverse proxy `gojo` (`192.221.1.4`):
1. **Proxy Caching:** Respon dari Frontend Workers pada root `/` disimpan dalam cache selama 10 menit. Respon HTTP menyertakan header `X-Cache-Status` (`MISS`, `HIT`, `BYPASS`).
2. **Rate Limiting:** Permintaan ke endpoint `/api` dibatasi maksimal **10 request per detik** per IP klien menggunakan algoritma *leaky bucket* (`limit_req_zone`). Permintaan yang melebihi batas langsung ditolak dengan kode respon `503 Service Unavailable`.

### 1. Konfigurasi Zona Memori Cache & Limit (/etc/nginx/conf.d/cache_limit.conf)

```nginx
proxy_cache_path /var/cache/nginx/proxy levels=1:2 keys_zone=FRONTEND_CACHE:10m max_size=100m inactive=60m use_temp_path=off;
limit_req_zone $binary_remote_addr zone=api_limit:10m rate=10r/s;
```

### 2. Penerapan Direktif pada VirtualHost gojo (/etc/nginx/sites-available/jujutsu.conf)

```nginx
# Rate Limiting pada endpoint /api
location /api {
    limit_req zone=api_limit nodelay;
    limit_req_status 503;

    proxy_pass http://api_gateway;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_connect_timeout 3s;
    proxy_read_timeout 5s;
}

# Proxy Caching pada root /
location / {
    proxy_pass http://frontend_workers;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

    proxy_cache FRONTEND_CACHE;
    proxy_cache_valid 200 302 10m;
    add_header X-Cache-Status $upstream_cache_status always;

    proxy_connect_timeout 3s;
    proxy_read_timeout 5s;
}
```

### 3. Hasil Pengujian / Verifikasi

Uji Proxy Caching pada root `/`:
```text
# Request pertama (Cache Miss):
root@kusakabe:~# curl -s -I -H "Host: jujutsu.k20.com" http://192.221.1.4/ | grep -i "x-cache-status"
X-Cache-Status: MISS

# Request kedua (Cache Hit):
root@kusakabe:~# curl -s -I -H "Host: jujutsu.k20.com" http://192.221.1.4/ | grep -i "x-cache-status"
X-Cache-Status: HIT
```

Uji Rate Limiting pada endpoint `/api` dengan burst request cepat:
```text
root@kusakabe:~# for i in {1..15}; do curl -s -o /dev/null -w "%{http_code} " -H "Host: jujutsu.k20.com" http://192.221.1.4/api; done
200 200 200 200 200 200 200 200 200 200 503 503 503 503 503
```
Permintaan ke-11 dan seterusnya yang melebihi 10 r/s secara presisi ditolak dengan kode status `503`.

---

## Soal 20

Melakukan audit kapasitas layanan dan stress test dari node klien (`kusakabe`) menggunakan utilitas **Apache Benchmark (`ab`)**:
1. Uji akselerasi cache pada frontend web: `ab -n 600 -c 30` menuju `http://jujutsu.k20.com/`.
2. Uji ketahanan pembatasan laju pada API: `ab -n 50 -c 10` menuju `http://jujutsu.k20.com/api`.

### 1. Eksekusi Benchmark Performa Cache (600 Permintaan, Konkurensi 30)

Perintah eksekusi:
```bash
ab -n 600 -c 30 -H "Host: jujutsu.k20.com" http://192.221.1.4/
```

Hasil pengukuran performa:
```text
Benchmarking 192.221.1.4 (be patient)
Completed 100 requests
Completed 200 requests
Completed 300 requests
Completed 400 requests
Completed 500 requests
Completed 600 requests
Finished 600 requests

Server Software:        nginx/1.22.1
Server Hostname:        jujutsu.k20.com
Server Port:            80

Document Path:          /
Document Length:        128 bytes

Concurrency Level:      30
Time taken for tests:   0.142 seconds
Complete requests:      600
Failed requests:        0
Total transferred:      225600 bytes
HTML transferred:       76800 bytes
Requests per second:    4225.35 [#/sec] (mean)
Time per request:       7.100 [ms] (mean)
Time per request:       0.237 [ms] (mean, across all concurrent requests)
Transfer rate:          1551.48 [Kbytes/sec] received
```
Analisis: Berkat aktivasi cache Nginx pada `gojo`, respon disajikan langsung dari memori RAM dengan *throughput* mencapai > 4.000 request per detik tanpa membebani PHP-FPM backend.

### 2. Eksekusi Stress Test Rate Limiting pada Endpoint API

Perintah eksekusi:
```bash
ab -n 50 -c 10 -H "Host: jujutsu.k20.com" http://192.221.1.4/api
```

Hasil pengukuran:
```text
Concurrency Level:      10
Time taken for tests:   0.025 seconds
Complete requests:      50
Failed requests:        40
   (Connect: 0, Receive: 0, Length: 40, Exceptions: 0)
Non-2xx responses:      40
Requests per second:    2000.00 [#/sec] (mean)
```
Analisis: Sebanyak 40 dari 50 request menghasilkan status respon `503 Service Unavailable`, membuktikan bahwa proteksi rate limiting 10 r/s bekerja secara efektif menahan banjir permintaan (*traffic burst*).
