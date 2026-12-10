"""Bundle the SQL selected by the ATX manifest into the CloudFormation custom resource."""

import gzip
from hashlib import sha256
import json
from pathlib import Path
import textwrap


root = Path(__file__).resolve().parent
sql_dir = root.parent.parent / 'db-scripts' / 'aurora-postgres'
manifest = json.loads((sql_dir / 'manifest.json').read_text(encoding='utf-8'))
entries = manifest['execution_order']
if len(entries) != 1 or entries[0]['type'] != 'all':
    raise SystemExit('Expected one complete PostgreSQL schema in the AWS Transform manifest.')
filename = entries[0]['file']
if Path(filename).name != filename or Path(filename).suffix != '.sql':
    raise SystemExit('The schema path must be a SQL filename within db-scripts/aurora-postgres.')

sql = (sql_dir / filename).read_bytes()
if b'$bookstore_bootstrap$' in sql:
    raise SystemExit('The converted schema contains the bootstrap dollar-quote delimiter.')
digest = sha256(sql).hexdigest()
compressed = gzip.compress(sql, mtime=0).hex()
chunks = '\n'.join(f'    "{chunk}"' for chunk in textwrap.wrap(compressed, 100))
artifact = f'SCHEMA_SHA256 = "{digest}"\nSCHEMA_GZIP = (\n{chunks}\n)'
bootstrap = (root / 'schema-bootstrap.py').read_text(encoding='utf-8').replace('# SCHEMA_ARTIFACT', artifact)
template = (root / 'bookstore-aurora.yaml').read_text(encoding='utf-8')
print(template.replace('          # SCHEMA_BOOTSTRAP_CODE', textwrap.indent(bootstrap.rstrip(), ' ' * 10))
      .replace('SCHEMA_SHA256_VALUE', digest), end='')
