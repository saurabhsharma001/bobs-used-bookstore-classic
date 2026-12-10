#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 ]]; then
  printf 'Usage: %s <output-zip>\n' "$0" >&2
  exit 2
fi

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

dotnet publish "$repo/app-net10/Bookstore.Web/Bookstore.Web.csproj" \
  --configuration Release --framework net10.0 --runtime win-x64 \
  --self-contained false -p:UseAppHost=false -p:NuGetAuditMode=all \
  -p:WarningsAsErrors=NU1903%3BNU1904 --output "$work/publish"

python3 - "$work/publish" "$1" <<'PY'
from hashlib import sha256
from pathlib import Path
import sys
from zipfile import ZIP_DEFLATED, ZipFile

published = Path(sys.argv[1])
output = Path(sys.argv[2])
web_config = '''<configuration>
  <location path="." inheritInChildApplications="false">
    <system.webServer>
      <handlers>
        <add name="aspNetCore" path="*" verb="*" modules="AspNetCoreModuleV2" resourceType="Unspecified" />
      </handlers>
      <aspNetCore processPath="dotnet" arguments=".\\Bookstore.Web.dll" hostingModel="inprocess" />
    </system.webServer>
  </location>
</configuration>
'''
with ZipFile(output, 'w', compression=ZIP_DEFLATED) as archive:
    for path in sorted(published.rglob('*')):
        relative = path.relative_to(published)
        if not path.is_file() or path.suffix.lower() == '.pdb':
            continue
        if len(relative.parts) == 1 and path.name.lower() in {'web.config', 'web.debug.config', 'web.release.config'}:
            continue
        archive.write(path, relative.as_posix())
    archive.writestr('web.config', web_config)
with output.open('rb') as stream:
    print(f'Artifact SHA-256: {sha256(stream.read()).hexdigest()}')
PY
