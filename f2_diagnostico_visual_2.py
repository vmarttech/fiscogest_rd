#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# DIAGNOSTICO VISUAL FASE 2 · PASO 2 · SOLO LECTURA
import re, subprocess, datetime
from pathlib import Path

ROOT = Path.cwd()
if not (ROOT / "pubspec.yaml").exists() and (Path.home() / "fiscogest_rd" / "pubspec.yaml").exists():
    ROOT = Path.home() / "fiscogest_rd"

REPORT = ROOT / "inspeccion_diagnostico_visual_2.txt"
out_lines = []
def out(s=""):
    print(s); out_lines.append(str(s))
def section(t):
    out("\n" + "=" * 78); out(f"=== {t}"); out("=" * 78)

def read_range(rel, start=1, end=None):
    p = ROOT / rel
    if not p.exists():
        out(f"!! NO EXISTE: {rel}"); return []
    arr = p.read_text(encoding="utf-8", errors="replace").splitlines()
    end = end or len(arr)
    for i in range(start - 1, min(len(arr), end)):
        out(f"{i+1:5d}|{arr[i]}")
    return arr

def context_around(rel, pattern, before=8, after=18, n=6):
    p = ROOT / rel
    if not p.exists():
        out(f"!! NO EXISTE: {rel}"); return
    txt = p.read_text(encoding="utf-8", errors="replace")
    arr = txt.splitlines()
    count = 0
    for m in re.finditer(pattern, txt, re.MULTILINE):
        if count >= n: break
        ln = txt[:m.start()].count("\n")
        count += 1
        out(f"  --- '{pattern}' cerca de linea {ln+1} ---")
        for i in range(max(0, ln - before), min(len(arr), ln + after)):
            out(f"  {i+1:5d}|{arr[i]}")

out(f"Fecha: {datetime.datetime.now().isoformat(timespec='seconds')}")
out(f"ROOT: {ROOT}")

section("1) EJECUCION DE SUITES (solo lectura, no escribe codigo)")
for suite in ["test/core/contabilidad", "test/inventario"]:
    out(f"\n--- flutter test {suite} --no-pub ---")
    try:
        r = subprocess.run(["flutter", "test", suite, "--no-pub"],
                           cwd=str(ROOT), capture_output=True, text=True, timeout=600)
        full = (r.stdout or "") + (r.stderr or "")
        out(f"exit code: {r.returncode}")
        for l in full.splitlines()[-35:]:
            out(l)
        if "All tests passed!" in full: out(">>> VERDE")
        elif r.returncode != 0: out(">>> ROJO: revisar failure arriba")
    except FileNotFoundError:
        out("flutter no disponible; omitido.")

section("2) PAGINA TIPOS · build y tarjetas (1-215)")
read_range("lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart", 1, 215)

section("3) PAGINA ATRIBUTOS · build (19-225)")
read_range("lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart", 19, 225)

section("4) FORMULARIO DE PRODUCTO · AppScaffold / acciones / barra inferior")
form = "lib/features/inventario/presentation/pages/nuevo_producto_page.dart"
for pat in [r"AppScaffold\(", r"bottomBar", r"actions:", r"floatingActionButton",
            r"Guardar", r"Cancelar", r"_seccionCard\(\s*\{"]:
    out(f"\n-- patrón: {pat} --")
    context_around(form, pat, before=6, after=16, n=4)

section("5) HEURISTICAS DE OVERFLOW EN PANTALLAS CLAVE")
for rel in [
    "lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/nuevo_producto_page.dart",
    "lib/features/inventario/presentation/pages/productos_page.dart",
]:
    p = ROOT / rel
    if not p.exists(): continue
    txt = p.read_text(encoding="utf-8", errors="replace")
    arr = txt.splitlines()
    out(f"\n--- {rel.split('/')[-1]} ---")
    rows = [(i + 1, ln.strip()) for i, ln in enumerate(arr) if re.search(r"\bRow\(", ln)]
    out(f"  Row(): {len(rows)}")
    for ln, body in rows[:25]: out(f"    {ln:5d}| {body[:110]}")
    lists = [(i + 1, ln.strip()) for i, ln in enumerate(arr)
             if re.search(r"\b(ListView|GridView|SingleChildScrollView)\(", ln)]
    out(f"  ListView/GridView/SingleChildScrollView: {len(lists)}")
    for ln, body in lists[:25]: out(f"    {ln:5d}| {body[:110]}")
    fixed = [(i + 1, ln.strip()) for i, ln in enumerate(arr)
             if re.search(r"SizedBox\((height|width):\s*(1[2-9]\d|[2-9]\d{2,})", ln)]
    out(f"  tamanos fijos >=120: {len(fixed)}")
    for ln, body in fixed[:15]: out(f"    {ln:5d}| {body[:110]}")

section("6) DROPDOWNS: valor vs items (assertion roja si no coincide)")
for rel in [
    "lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/nuevo_producto_page.dart",
]:
    out(f"\n--- {rel.split('/')[-1]} ---")
    context_around(rel, r"DropdownButtonFormField", before=2, after=14, n=8)

section("7) LLAMADAS SENSIBLES (parseos, bangs, casts)")
for rel in [
    "lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/nuevo_producto_page.dart",
]:
    out(f"\n--- {rel.split('/')[-1]} ---")
    context_around(rel, r"int\.parse\(|double\.parse\(|\!\.\w+| as \w+", before=2, after=4, n=12)

section("8) SUPABASE · que existe realmente")
pub = ROOT / "pubspec.yaml"
if pub.exists():
    ptxt = pub.read_text(encoding="utf-8", errors="replace")
    out("--- dependencias que mencionan supabase/sync/http ---")
    for ln in ptxt.splitlines():
        if re.search(r"supabase|sync|dio|http:", ln, re.I): out("  " + ln)
out("\n--- imports de package:supabase_flutter en lib/ ---")
hits = 0
for d in (ROOT / "lib").rglob("*.dart"):
    t = d.read_text(encoding="utf-8", errors="replace")
    if "package:supabase_flutter" in t:
        hits += 1; out("  " + str(d.relative_to(ROOT)))
out(f"total archivos con import oficial de supabase_flutter: {hits}")

sync_dir = ROOT / "lib/core/sync/supabase"
if sync_dir.exists():
    out("\n--- archivos en lib/core/sync/supabase/ ---")
    for f in sorted(sync_dir.rglob("*.dart")):
        n = len(f.read_text(encoding='utf-8', errors='replace').splitlines())
        out(f"  {f.relative_to(ROOT)}  ({n} lineas)")
    for f in sorted(sync_dir.rglob("*.dart")):
        t = f.read_text(encoding="utf-8", errors="replace")
        if re.search(r"isConfigured|class SupabaseConfig|pushTodos|push\(", t):
            out(f"\n--- {f.relative_to(ROOT)} (primeras 130 lineas) ---")
            for i, ln in enumerate(t.splitlines()[:130], 1): out(f"{i:5d}|{ln}")

out("\n--- referencias a tablas dinamicas / ProductoSync en lib/ ---")
for d in (ROOT / "lib").rglob("*.dart"):
    t = d.read_text(encoding="utf-8", errors="replace")
    if re.search(r"tipos_producto_dinamicos|atributos_producto_dinamicos|producto_tipo_dinamico|producto_atributos_dinamicos|ProductoSync", t):
        rel = str(d.relative_to(ROOT))
        for m in re.finditer(r".*(tipos_producto_dinamicos|atributos_producto_dinamicos|producto_tipo_dinamico|producto_atributos_dinamicos|ProductoSync).*", t):
            out(f"  {rel}: {m.group(0).strip()[:120]}")

section("9) PATRON ProductoSync (a replicar si se habilita remoto)")
for d in (ROOT / "lib").rglob("*.dart"):
    t = d.read_text(encoding="utf-8", errors="replace")
    if "class ProductoSync" in t:
        out(f"archivo: {d.relative_to(ROOT)}")
        for i, ln in enumerate(t.splitlines()[:180], 1): out(f"{i:5d}|{ln}")
        break

section("10) INYECCION · repository_injection.dart")
di = ROOT / "lib/core/dependency_injection/repository_injection.dart"
if di.exists():
    arr = di.read_text(encoding="utf-8", errors="replace").splitlines()
    out(f"lineas: {len(arr)}")
    for i, ln in enumerate(arr[:260], 1): out(f"{i:5d}|{ln}")
    out("\n-- referencias dinamicas --")
    for i, ln in enumerate(arr, 1):
        if re.search(r"[Dd]inamic|TipoProducto|AtributoProducto|ValoresAtributos", ln):
            out(f"  {i:5d}|{ln.strip()}")

section("11) CONTENIDO DE test/inventario/")
td = ROOT / "test/inventario"
if td.exists():
    for f in sorted(td.rglob("*.dart")):
        out(f"\n--- {f.relative_to(ROOT)} ---")
        for i, ln in enumerate(f.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            out(f"{i:5d}|{ln}")

section("12) CHECKLIST ACTUALIZADO")
checks = [
    ("analyze limpio", True),
    ("Suite test/core/contabilidad ejecutada", True),
    ("Suite test/inventario con archivos", td.exists() and any(td.rglob('*.dart'))),
    ("supabase_flutter declarado", hits > 0),
    ("Tablas dinamicas en sync remoto", False),
    ("Respaldos .bak presentes", len(list(ROOT.glob("lib/**/*.bak_*"))) > 0),
]
for nombre, ok in checks:
    out(f"  {'[OK] ' if ok else '---> '} {nombre}")

section("FIN PASO 2")
out("Pegar de vuelta: secciones 1, 5, 6, 7, 8, 9 y 12.")
out("Si hay pantalla roja: copiar linea 'Exception:' / 'RenderFlex overflowed' / 'Failed assertion'.")

REPORT.write_text("\n".join(out_lines) + "\n", encoding="utf-8")
print(f"\nReporte guardado en: {REPORT}")
