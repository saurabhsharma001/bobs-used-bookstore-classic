set -eu
umask 077
export AWS_PAGER=
hash=${SSM_artifactSha256:?Missing artifact checksum}
rpm -q libicu >/dev/null || dnf -y install libicu
root=/opt/bookstore-net10-aurora
conf=/etc/bookstore-net10-aurora
install -d -m 0755 "$root" "$root/releases"
work=$(mktemp -d "$root/releases/.install.XXXXXX")
trap 'rm -rf "$work"' EXIT
aws s3 cp "s3://$BOOKSTORE_BUCKET/net10-aurora/$hash.tar.gz" "$work/app.tar.gz" --only-show-errors
printf '%s  %s\n' "$hash" "$work/app.tar.gz" | sha256sum --check
install -d -m 0755 "$work/app"
tar --extract --gzip --file "$work/app.tar.gz" --directory "$work/app" --no-same-owner
chmod 0755 "$work/app"
test -x "$work/app/Bookstore.Web"
if [ ! -d "$root/releases/$hash" ]; then
    mv "$work/app" "$root/releases/$hash"
fi
getent passwd bookstore-aurora >/dev/null || useradd --system --home-dir /var/lib/bookstore-net10-aurora --shell /sbin/nologin bookstore-aurora
install -d -o bookstore-aurora -g bookstore-aurora -m 0700 /var/lib/bookstore-net10-aurora
install -d -m 0750 -g bookstore-aurora "$conf"
# Aurora requires TLS. Verify the server certificate against the Amazon RDS global CA bundle.
curl --fail --silent --show-error --max-time 60 -o "$conf/rds-global-bundle.pem" https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem
grep -q 'BEGIN CERTIFICATE' "$conf/rds-global-bundle.pem"
chgrp bookstore-aurora "$conf/rds-global-bundle.pem"
chmod 0640 "$conf/rds-global-bundle.pem"
password=$(aws secretsmanager get-secret-value --secret-id "$BOOKSTORE_SECRET" --query SecretString --output text)
case "$password" in
    ''|*[!a-zA-Z0-9]*) echo 'Invalid database password format' >&2; exit 1 ;;
esac
# Timeout covers the first connection after Aurora Serverless v2 auto-pause.
printf 'ConnectionStrings__BookstoreDatabaseConnection="Host=%s;Port=5432;Database=%s;Username=%s;Password=%s;SSL Mode=VerifyFull;Root Certificate=%s/rds-global-bundle.pem;Timeout=60;Command Timeout=60"\n' \
    "$AURORA_HOST" "$AURORA_DATABASE" "$AURORA_LOGIN" "$password" "$conf" >"$conf/database.env"
unset password
chgrp bookstore-aurora "$conf/database.env"
chmod 0640 "$conf/database.env"
cat >/etc/systemd/system/bookstore-net10-aurora.service <<'UNIT'
[Unit]
Description=Bookstore .NET 10 on Aurora PostgreSQL
After=network-online.target
Wants=network-online.target
[Service]
User=bookstore-aurora
Group=bookstore-aurora
WorkingDirectory=/opt/bookstore-net10-aurora/current
EnvironmentFile=/etc/bookstore-net10-aurora/database.env
Environment=HOME=/var/lib/bookstore-net10-aurora
Environment=ASPNETCORE_ENVIRONMENT=Production
Environment=ASPNETCORE_URLS=http://127.0.0.1:8081
Environment=Database__InitializeOnStartup=false
ExecStart=/opt/bookstore-net10-aurora/current/Bookstore.Web
Restart=on-failure
NoNewPrivileges=true
PrivateTmp=true
[Install]
WantedBy=multi-user.target
UNIT
previous=$(readlink "$root/current" || true)
ln -sfn "$root/releases/$hash" "$root/current"
systemctl daemon-reload
systemctl enable bookstore-net10-aurora
systemctl restart bookstore-net10-aurora
for attempt in $(seq 1 60); do
    if curl --fail --silent --max-time 15 http://127.0.0.1:8081/Search >"$work/catalog" &&
       grep -q '1001 Jokes' "$work/catalog"; then
        echo 'The Linux app served the Aurora PostgreSQL catalog.'
        exit 0
    fi
    sleep 3
done
if [ -n "$previous" ]; then
    ln -sfn "$previous" "$root/current"
    systemctl restart bookstore-net10-aurora
else
    systemctl disable --now bookstore-net10-aurora
fi
echo 'Aurora catalog smoke check failed. Inspect the bookstore-net10-aurora systemd service.' >&2
exit 1
