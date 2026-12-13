from pathlib import Path

folder = Path(__file__).resolve().parent
template = (folder / "bookstore-net10-aurora.yaml").read_text()
for marker, script, indent in (
    ("# EMBED_DATABASE_SETUP", "database-setup.py", 10),
    ("# EMBED_LINUX", "install-app.sh", 18),
):
    prefix = " " * indent
    content = (folder / script).read_text().splitlines()
    template = template.replace(prefix + marker, "\n".join(prefix + line for line in content))
print(template, end="")
