"""Rodada 10: manifesto para sincronizar o repositório com o Studio sem o plugin do Rojo.

Uso (na pasta do projeto):
    python tools/studio_manifest.py           # gera .studio_manifest.json
    python -m http.server 8765 --bind 127.0.0.1
e no Studio (barra de comando ou MCP) rodar tools/studio_sync.luau.

Segue as regras do Rojo: init.server.luau / init.client.luau / init.luau viram o
script da pasta; X.server.luau = Script, X.client.luau = LocalScript, resto = ModuleScript.
"""

import hashlib
import json
import os

ROOTS = [
    ("src/shared", ["ReplicatedStorage", "Shared"]),
    ("src/server", ["ServerScriptService", "Server"]),
    ("src/client", ["StarterPlayer", "StarterPlayerScripts", "Client"]),
    ("src/first", ["ReplicatedFirst", "Carregando"]),
]


def classify(name):
    if name.endswith(".server.luau"):
        return name[: -len(".server.luau")], "Script"
    if name.endswith(".client.luau"):
        return name[: -len(".client.luau")], "LocalScript"
    return name[: -len(".luau")], "ModuleScript"


def main():
    entries = []
    for root, base in ROOTS:
        for folder, _dirs, files in os.walk(root):
            rel = os.path.relpath(folder, root).replace("\\", "/")
            parts = [] if rel == "." else rel.split("/")
            folder_class = "Folder"
            for name in files:
                if name.startswith("init.") and name.endswith(".luau"):
                    folder_class = classify(name)[1]
            # A pasta em si (Folder ou script com init).
            entries.append(
                {
                    "path": base + parts,
                    "className": folder_class,
                    "file": None,
                }
            )
            for name in sorted(files):
                if not name.endswith(".luau"):
                    continue
                full = os.path.join(folder, name).replace("\\", "/")
                with open(full, "rb") as handle:
                    digest = hashlib.sha1(handle.read()).hexdigest()
                if name.startswith("init."):
                    entries.append(
                        {
                            "path": base + parts,
                            "className": classify(name)[1],
                            "file": full,
                            "sha": digest,
                        }
                    )
                else:
                    stem, class_name = classify(name)
                    entries.append(
                        {
                            "path": base + parts + [stem],
                            "className": class_name,
                            "file": full,
                            "sha": digest,
                        }
                    )
    with open(".studio_manifest.json", "w", encoding="utf-8") as handle:
        json.dump(entries, handle, ensure_ascii=False)
    print(f"{len(entries)} entradas")


if __name__ == "__main__":
    main()
