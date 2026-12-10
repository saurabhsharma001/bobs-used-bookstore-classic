set -eu
umask 077
export AWS_PAGER=
hash=${SSM_artifactSha256:?Missing artifact checksum}
rpm -q libicu >/dev/null || dnf -y install libicu
root=/opt/bookstore-net10
install -d -m 0755 "$root" "$root/releases"
work=$(mktemp -d "$root/releases/.install.XXXXXX")
trap 'rm -rf "$work"' EXIT
aws s3 cp "s3://$BOOKSTORE_BUCKET/net10-linux/$hash.tar.gz" "$work/app.tar.gz" --only-show-errors
printf '%s  %s\n' "$hash" "$work/app.tar.gz" | sha256sum --check
install -d -m 0755 "$work/app"
tar --extract --gzip --file "$work/app.tar.gz" --directory "$work/app" --no-same-owner
chmod 0755 "$work/app"
test -x "$work/app/Bookstore.Web"
if [ ! -d "$root/releases/$hash" ]; then
    mv "$work/app" "$root/releases/$hash"
fi

getent passwd bookstore >/dev/null || useradd --system --home-dir /var/lib/bookstore-net10 --shell /sbin/nologin bookstore
install -d -o bookstore -g bookstore -m 0700 /var/lib/bookstore-net10
install -d -m 0700 /etc/bookstore-net10
aws s3 cp "s3://$BOOKSTORE_BUCKET/net10-linux/$BOOKSTORE_STACK/sql-server.cer" /etc/bookstore-net10/sql-server.cer --only-show-errors
password=$(aws secretsmanager get-secret-value --secret-id "$BOOKSTORE_SECRET" --query SecretString --output text)
case "$password" in
    ''|*[!a-zA-Z0-9]*) echo 'Invalid SQL password format' >&2; exit 1 ;;
esac
printf 'ConnectionStrings__BookstoreDatabaseConnection="Server=tcp:%s,1433;Database=BookStoreClassic;User ID=bookstore_linux_%s;Password=%s;MultipleActiveResultSets=True;Encrypt=Mandatory;TrustServerCertificate=False;ServerCertificate=/etc/bookstore-net10/sql-server.cer;"\n' \
    "$BOOKSTORE_SQL_IP" "$(printf '%s' "$BOOKSTORE_STACK" | sha256sum | cut -c1-12)" "$password" >/etc/bookstore-net10/database.env
unset password
chgrp bookstore /etc/bookstore-net10 /etc/bookstore-net10/sql-server.cer
chmod 0750 /etc/bookstore-net10
chmod 0640 /etc/bookstore-net10/sql-server.cer

cat >/etc/systemd/system/bookstore-net10.service <<'UNIT'
[Unit]
Description=Bookstore .NET 10
After=network-online.target
Wants=network-online.target

[Service]
User=bookstore
Group=bookstore
WorkingDirectory=/opt/bookstore-net10/current
EnvironmentFile=/etc/bookstore-net10/database.env
Environment=HOME=/var/lib/bookstore-net10
Environment=ASPNETCORE_ENVIRONMENT=Production
Environment=ASPNETCORE_URLS=http://127.0.0.1:8081
Environment=Database__InitializeOnStartup=false
ExecStart=/opt/bookstore-net10/current/Bookstore.Web
Restart=on-failure
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
UNIT

previous=$(readlink "$root/current" || true)
ln -sfn "$root/releases/$hash" "$root/current"
systemctl daemon-reload
systemctl enable bookstore-net10
systemctl restart bookstore-net10
for attempt in $(seq 1 35); do
    if curl --fail --silent --max-time 5 http://127.0.0.1:8081/Search >"$work/catalog" &&
       grep -q '1001 Jokes' "$work/catalog"; then
        echo 'The Linux app served the SQL Server catalog.'
        exit 0
    fi
    sleep 3
done
if [ -n "$previous" ]; then
    ln -sfn "$previous" "$root/current"
    systemctl restart bookstore-net10
else
    systemctl disable --now bookstore-net10
fi
echo 'Linux catalog smoke check failed. Inspect the bookstore-net10 systemd service.' >&2
exit 1
