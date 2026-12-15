#!/usr/bin/env python3
"""Regenerate docs/api-v2-fe-be-contract.md from FE src/v2 + rails routes dump.

Usage (from Chatbot monorepo root, or with paths adjusted):
  docker exec -w /myapp instagram_chatbot_api bundle exec rails routes -g api/v2 \\
    > /tmp/be_v2_routes.txt
  python3 EC-ChatBot-Backend/scripts/generate_api_v2_fe_be_contract.py
"""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FE = ROOT / "EC-ChatBot-Frontend/Instagram_Chatbot/src/v2"
BE_DOCS = ROOT / "EC-ChatBot-Backend/docs"
ROUTES_DUMP = Path("/tmp/be_v2_routes.txt")
PATH_RE = re.compile(r"""['"`](/api/v2[^'"`\s]*)['"`]""")
PATH_RE2 = re.compile(r"""['"`](api/v2[^'"`\s]*)['"`]""")
METHOD_NEAR = re.compile(r"\b(get|post|put|patch|delete|GET|POST|PUT|PATCH|DELETE)\b")
CONST_RE = re.compile(
    r"""(?:const|export\s+const)\s+(\w*(?:PATH|API|URL)\w*)\s*=\s*['"`]([^'"`]+)['"`]"""
)


def soft_norm(path: str) -> str:
    parts = []
    for seg in path.replace("(.:format)", "").split("/"):
        if seg.startswith(":") or seg == ":param":
            parts.append(":x")
        else:
            parts.append(seg)
    return "/".join(parts)


def scan_fe() -> list[dict]:
    hits: dict[tuple[str, str], set[str]] = {}
    constants = []
    for dirpath, _, files in os_walk(FE):
        for name in files:
            if not name.endswith((".js", ".jsx", ".ts", ".tsx")):
                continue
            fp = Path(dirpath) / name
            text = fp.read_text(encoding="utf-8", errors="ignore")
            rel = str(fp)
            for rx in (PATH_RE, PATH_RE2):
                for m in rx.finditer(text):
                    raw = m.group(1)
                    path = raw if raw.startswith("/") else f"/{raw}"
                    path = re.sub(r"\$\{[^}]+\}", ":param", path).split("?")[0]
                    ctx = text[max(0, m.start() - 80) : m.start()]
                    meths = METHOD_NEAR.findall(ctx)
                    meth = meths[-1].upper() if meths else "?"
                    hits.setdefault((meth, soft_norm(path)), set()).add(rel)
            for m in CONST_RE.finditer(text):
                val = m.group(2)
                if "api/v2" in val or val.startswith("/api/"):
                    p = val if val.startswith("/") else f"/{val}"
                    constants.append((m.group(1), p, rel))
    rows = []
    for (meth, path), sources in sorted(hits.items()):
        rows.append(
            {
                "method": meth,
                "path": path.replace("/:x/", "/:param/").replace("/:x", "/:param"),
                "sources": sorted(sources),
            }
        )
    return rows, constants


def os_walk(root: Path):
    import os

    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d != "graphify-out" and d != "node_modules"]
        yield dirpath, dirnames, filenames


def parse_be_routes() -> list[tuple[str, str, str]]:
    if not ROUTES_DUMP.exists():
        return []
    out = []
    for line in ROUTES_DUMP.read_text(encoding="utf-8", errors="ignore").splitlines():
        m = re.search(r"\s(GET|POST|PUT|PATCH|DELETE)\s+(/api/v2\S+)\s+(\S+#\S+)", line)
        if not m:
            m = re.search(r"^(GET|POST|PUT|PATCH|DELETE)\s+(/api/v2\S+)\s+(\S+#\S+)", line.strip())
        if m:
            out.append((m.group(1), m.group(2).replace("(.:format)", ""), m.group(3)))
    return out


def main() -> None:
    literals, constants = scan_fe()
    be = parse_be_routes()
    be_index: dict[str, list] = {}
    for verb, uri, action in be:
        be_index.setdefault(soft_norm(uri), []).append((verb, uri, action))

    spec_root = ROOT / "EC-ChatBot-Backend/spec/requests/api/v2"
    spec_text = ""
    for fp in spec_root.rglob("*_spec.rb"):
        if fp.name == "every_route_spec.rb":
            continue
        spec_text += fp.read_text(encoding="utf-8", errors="ignore") + "\n"

    rows = []
    seen = {}
    for row in literals:
        seen[(row["method"], soft_norm(row["path"]))] = row
    for _name, path, src in constants:
        path = re.sub(r"\$\{[^}]+\}", ":param", path).split("?")[0]
        key = ("?", soft_norm(path))
        if not any(soft_norm(r["path"]) == key[1] for r in seen.values()):
            seen[key] = {"method": "?", "path": path, "sources": [src]}

    for (_meth, _spath), row in sorted(seen.items(), key=lambda x: x[0][1]):
        soft = soft_norm(row["path"])
        matches = be_index.get(soft, [])
        be_action = be_path = ""
        if matches:
            if row["method"] != "?":
                hit = next((m for m in matches if m[0] == row["method"]), matches[0])
            else:
                hit = matches[0]
            be_path, be_action = hit[1], hit[2]
        frags = [f for f in row["path"].split("/") if f and f not in ("api", "v2", ":param", ":id")]
        needle = "/" + "/".join(frags[-3:]) if frags else row["path"]
        status = "covered" if needle in spec_text else "missing"
        if not matches and row["method"] != "?":
            status = "missing"
        src = row["sources"][0].replace(str(ROOT / "EC-ChatBot-Frontend/Instagram_Chatbot") + "/", "")
        rows.append(
            {
                "method": row["method"],
                "path": row["path"],
                "fe_source": src,
                "be_route": be_path,
                "be_action": be_action,
                "status": status,
                "be_matched": bool(matches),
            }
        )

    rows.append(
        {
            "method": "PUT/POST",
            "path": "api/v1/managements/chatbots/:id/design_settings",
            "fe_source": "src/v2/views/DesignSetting/api.js",
            "be_route": "",
            "be_action": "",
            "status": "v1-only",
            "be_matched": False,
        }
    )

    BE_DOCS.mkdir(parents=True, exist_ok=True)
    payload = {"generated_from": "src/v2 scan", "count": len(rows), "endpoints": rows}
    (BE_DOCS / "api-v2-fe-be-contract.json").write_text(json.dumps(payload, indent=2) + "\n")

    lines = [
        "# Api::V2 FE → BE contract matrix",
        "",
        "Generated from `EC-ChatBot-Frontend/Instagram_Chatbot/src/v2` joined to `rails routes -g api/v2`.",
        "",
        "**Coverage rule:** FE-called endpoints only. `every_route_spec.rb` is smoke-only.",
        "",
        f"- FE endpoints listed: **{len(rows)}**",
        f"- Matched to BE route: **{sum(1 for r in rows if r['be_matched'])}**",
        f"- Marked covered (focused request specs): **{sum(1 for r in rows if r['status']=='covered')}**",
        f"- Missing focused contract: **{sum(1 for r in rows if r['status']=='missing')}**",
        f"- V1 leftovers: **{sum(1 for r in rows if r['status']=='v1-only')}**",
        "",
        "| METHOD | Path | FE source | BE controller#action | Spec status |",
        "|--------|------|----------|----------------------|-------------|",
    ]
    for r in rows:
        src = r["fe_source"].replace("|", "\\|")
        lines.append(
            f"| {r['method']} | `{r['path']}` | `{src}` | `{r['be_action']}` | {r['status']} |"
        )
    lines += [
        "",
        "## Known gaps",
        "",
        "- Design Setting still uses **v1** design_settings.",
        "- Instagram CRM / message_bags BE routes not called from `src/v2` admin.",
        "",
        "## Refresh",
        "",
        "```bash",
        "docker exec -w /myapp instagram_chatbot_api bundle exec rails routes -g api/v2 > /tmp/be_v2_routes.txt",
        "python3 EC-ChatBot-Backend/scripts/generate_api_v2_fe_be_contract.py",
        "```",
        "",
    ]
    (BE_DOCS / "api-v2-fe-be-contract.md").write_text("\n".join(lines))
    print(f"Wrote {len(rows)} rows to {BE_DOCS}")


if __name__ == "__main__":
    main()
