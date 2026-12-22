"""Plug private clients into the studio: python3 build.py -> dist/studio.html
Each file in clients/ is one mk(...) call. With no clients, the samples stay."""
import pathlib, re
here = pathlib.Path(__file__).parent
page = (here / "index.html").read_text()
clients = [p.read_text().strip() for p in sorted((here / "clients").glob("*.js"))]
if clients:
    page, n = re.subn(r"/\*CLIENTS\*/.*?/\*END\*/", lambda _: ",\n".join(clients), page, flags=re.S)
    assert n == 1, "client slot not found"
(here / "dist").mkdir(exist_ok=True)
(here / "dist" / "studio.html").write_text(page)
print(f"built dist/studio.html with {len(clients)} client(s)")
