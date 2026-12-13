#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 ]] || { printf 'Usage: %s <output.tar.gz>\n' "$0" >&2; exit 2; }
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"${DOTNET:-dotnet}" publish "$here/../../../app-net10-aurora/Bookstore.Web/Bookstore.Web.csproj" \
  -c Release -r linux-x64 --self-contained true -p:NuGetAuditMode=all \
  -p:WarningsAsErrors=NU1903%3BNU1904 -o "$work"
COPYFILE_DISABLE=1 tar --format ustar -czf "$1" -C "$work" .
