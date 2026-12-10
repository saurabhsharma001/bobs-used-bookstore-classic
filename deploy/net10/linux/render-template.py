from pathlib import Path

folder = Path(__file__).resolve().parent
template = (folder / "bookstore-net10-linux.yaml").read_text()
for marker, script in (
    ("# EMBED_WINDOWS", "configure-sql.ps1"),
    ("# EMBED_LINUX", "install-app.sh"),
):
    prefix = " " * 18
    content = (folder / script).read_text().splitlines()
    template = template.replace(prefix + marker, "\n".join(prefix + line for line in content))
print(template, end="")
