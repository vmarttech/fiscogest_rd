#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# DIAGNOSTICO VISUAL FASE 2 · SOLO LECTURA · NO MODIFICA NINGUN .dart
import re, subprocess, datetime
from pathlib import Path

ROOT = Path.cwd()
if not (ROOT / "pubspec.yaml").exists() and (Path.home() / "fiscogest_rd" / "pubspec.yaml").exists():
    ROOT = Path.home() / "fiscogest_rd"

REPORT = ROOT / "inspeccion_diagnostico_visual.txt"
lines_out = []
def out(s=""):
    print(s); lines_out.append(str(s))
def section(t):
    out("\n" + "=" * 78); out(f"=== {t}"); out("=" * 78)
def read(rel, max_lines=None):
    p = ROOT / rel
    if not p.exists():
        out(f"!! NO EXISTE: {rel}"); return None
    txt = p.read_text(encoding="utf-8", errors="replace")
    arr = txt.splitlines()
    if max_lines and len(arr) > max_lines:
        out(f"!! TRUNCADO {len(arr)} -> primeras {max_lines}"); arr = arr[:max_lines]
    for i, ln in enumerate(arr, 1): out(f"{i:5d}|{ln}")
    return txt
def grep(rel, pattern, n=40):
    p = ROOT / rel
    if not p.exists():
        out(f"!! NO EXISTE: {rel}"); return []
    txt = p.read_text(encoding="utf-8", errors="replace")
    hits = []
    for m in re.finditer(pattern, txt, re.MULTILINE):
        ln = txt[:m.start()].count("\n") + 1
        hits.append((ln, txt.splitlines()[ln-1].rstrip()))
    for ln, body in hits[:n]: out(f"  {ln:5d}| {body}")
    if not hits: out("  (sin coincidencias)")
    return hits

out(f"Fecha: {datetime.datetime.now().isoformat(timespec='seconds')}")
out(f"ROOT: {ROOT}")

section("1) flutter analyze --no-pub")
try:
    r = subprocess.run(["flutter", "analyze", "--no-pub"], cwd=str(ROOT),
                       capture_output=True, text=True, timeout=300)
    full = (r.stdout or "") + (r.stderr or "")
    out(f"exit code: {r.returncode}")
    err = [l for l in full.splitlines() if "error •" in l or "Error" in l]
    warn = [l for l in full.splitlines() if "warning •" in l]
    out(f"errores: {len(err)}   avisos: {len(warn)}")
    for l in err[:40]: out("  " + l)
    if "No issues found!" in full: out(">>> RESULTADO: No issues found!")
    out("--- cola del analyze ---")
    for l in full.splitlines()[-25:]: out(l)
except FileNotFoundError:
    out("flutter no esta en PATH; analyze omitido.")

section("2) DIALOGOS DE TIPO Y ATRIBUTO (candidatos a pantalla roja)")
for rel in [
    "lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart",
]:
    out(f"\n--- {rel} ---")
    p = ROOT / rel
    if not p.exists(): out("  NO EXISTE"); continue
    txt = p.read_text(encoding="utf-8", errors="replace"); arr = txt.splitlines()
    has_scroll = "SingleChildScrollView" in txt
    n_dialogos = len(re.findall(r"showDialog", txt))
    n_column = len(re.findall(r"Column\(", txt))
    n_exp = len(re.findall(r"Expanded\(|Flexible\(", txt))
    n_main_max = len(re.findall(r"mainAxisSize:\s*MainAxisSize\.max", txt))
    out(f"  showDialog={n_dialogos} Column={n_column} Expanded/Flexible={n_exp} MainAxisSize.max={n_main_max}")
    out(f"  SingleChildScrollView presente: {has_scroll}")
    if n_dialogos and not has_scroll:
        out("  ⚠️ DIALOGO SIN SCROLL: en pantalla angosta el Column puede desbordarse (RenderFlex overflowed = rojo en debug).")
    for m in re.finditer(r"showDialog", txt):
        ln = txt[:m.start()].count("\n") + 1
        inicio, fin = max(0, ln - 2), min(len(arr), ln + 180)
        out(f"  ---- showDialog cerca de linea {ln} ({inicio+1}-{fin}) ----")
        for i in range(inicio, fin): out(f"  {i+1:5d}|{arr[i]}")

section("3) AppScaffold: encabezado vs botones (movil)")
scaffold = "lib/core/ui/app_scaffold.dart"; p = ROOT / scaffold
if p.exists():
    txt = p.read_text(encoding="utf-8", errors="replace"); arr = txt.splitlines()
    out(f"lineas totales: {len(arr)}")
    for i, ln in enumerate(arr[:320], 1): out(f"{i:5d}|{ln}")
    out("--- patrones del header ---")
    grep(scaffold, r"AppBar|title|subtitle|actions|Row\(|OverflowBar|FloatingActionButton|Wrap\(|IconButton|isMobile|maxWidth")
else:
    out("No existe app_scaffold.dart")

section("4) CONTRATOS: entidades / repos / providers")
ent = {}
for k, rel in {
    "tipo": "lib/features/inventario/domain/entities/tipo_producto_dinamico.dart",
    "atrib": "lib/features/inventario/domain/entities/atributo_producto_dinamico.dart",
}.items():
    out(f"\n--- {rel} ---"); ent[k] = read(rel) or ""
out("\n-- Constantes que usa el repo de valores --")
for c in ["texto", "numero", "fecha", "booleano", "opcionesTipo", "tiposDato"]:
    ok = re.search(r"static\s+const\s+\w+\s+" + re.escape(c) + r"\b", ent["atrib"])
    out(f"  {'OK ' if ok else 'FALTA'} AtributoProductoDinamico.{c}")
def metodos(rel):
    p = ROOT / rel
    if not p.exists(): out(f"  !! falta {rel}"); return set()
    return set(re.findall(r"(?:Future<[^>{}]*>|\w+)\s+(\w+)\s*\(",
                           p.read_text(encoding="utf-8", errors="replace")))
for iface, impl in [
    ("lib/features/inventario/domain/repositories/tipo_producto_dinamico_repository.dart",
     "lib/features/inventario/data/repositories/tipo_producto_dinamico_repository_impl.dart"),
    ("lib/features/inventario/domain/repositories/atributo_producto_dinamico_repository.dart",
     "lib/features/inventario/data/repositories/atributo_producto_dinamico_repository_impl.dart"),
]:
    out(f"\n-- {Path(iface).name} vs impl --")
    a, b = metodos(iface), metodos(impl)
    if a - b: out(f"  ⚠️ SIN @override: {sorted(a - b)}")
    else: out("  OK todos los metodos abstractos estan implementados")

section("4b) LLAMADAS DE PAGINA A PROVIDERS")
prov = read("lib/features/inventario/presentation/providers/inventario_dinamico_providers.dart", 400) or ""
mp = set(re.findall(r"Future<[^>{}]*>\s+(\w+)\s*\(", prov))
for page in [
    "lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart",
    "lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart",
]:
    out(f"\n-- {Path(page).name} --")
    p = ROOT / page
    if not p.exists(): continue
    pt = p.read_text(encoding="utf-8", errors="replace")
    for llam in sorted(set(re.findall(r"\.(guardar|actualizar|alternarActivo|eliminar)\s*\(", pt))):
        out(f"  {'OK ' if llam in mp else 'FALTA EN PROVIDER'} .{llam}()")

section("5) FLUJO DE GUARDADO (formulario de producto)")
page = "lib/features/inventario/presentation/pages/nuevo_producto_page.dart"; p = ROOT / page
if p.exists():
    txt = p.read_text(encoding="utf-8", errors="replace"); arr = txt.splitlines()
    for t in ["guardarTipoYValores", "idGuardado", "_tipoDinamicoSel", "leerTipoProducto", "conservarTipoInactivo"]:
        out(f"\n-- '{t}' --"); grep(page, t, 25)
    m = re.search(r"guardarTipoYValores", txt)
    if m:
        ln = txt[:m.start()].count("\n") + 1
        out("\n-- ventana guardarTipoYValores --")
        for i in range(max(0, ln-22), min(len(arr), ln+22)): out(f"{i+1:5d}|{arr[i]}")

section("6) SUPABASE (estado real de sincronizacion remota)")
pub = ROOT / "pubspec.yaml"
if pub.exists():
    ptxt = pub.read_text(encoding="utf-8", errors="replace")
    for dep in ["supabase_flutter", "supabase", "drift", "flutter_riverpod", "go_router"]:
        h = re.search(r"^\s*" + re.escape(dep) + r":.*$", ptxt, re.MULTILINE)
        out(f"  {dep:20s}: {h.group(0).strip() if h else 'NO declara'}")
sh = [(str(d.relative_to(ROOT)), len(re.findall(r"supabase", d.read_text(encoding='utf-8', errors='replace'), re.I)))
      for d in (ROOT/"lib").rglob("*.dart") if "supabase" in d.read_text(encoding='utf-8', errors='replace').lower()]
out(f"\narchivos lib/ con mencion a supabase: {len(sh)}")
for rel, n in sh[:30]: out(f"  {rel} ({n})")
if not sh: out("  ⚠️ No hay codigo remoto: todo sigue local Drift/SQLite.")

section("7) PRUEBAS")
td = ROOT / "test"
if td.exists():
    tests = sorted(td.rglob("*.dart"))
    out(f"total archivos de prueba: {len(tests)}")
    for t in tests: out(f"  {t.relative_to(ROOT)}")
    inv = list((td/"inventario").rglob("*.dart")) if (td/"inventario").exists() else []
    out(f"\npruebas en test/inventario: {len(inv)}")
    if not inv: out("  ⚠️ Faltan pruebas dinamicas (F2-4).")

section("8) RUTAS REGISTRADAS")
grep("lib/core/navigation/app_router.dart",
     r"tipos-dinamicos|atributos-dinamicos|TiposProductoDinamicosPage|AtributosProductoDinamicosPage", 40)

section("9) RESPALDOS .bak Y GIT STATUS")
baks = list(ROOT.glob("lib/**/*.bak_*"))
out(f"archivos .bak_* en lib/: {len(baks)}")
for b in baks[:40]: out(f"  {b.relative_to(ROOT)}")
try:
    r = subprocess.run(["git", "status", "--short"], cwd=str(ROOT), capture_output=True, text=True, timeout=30)
    out("\n-- git status --short --"); out(r.stdout)
except FileNotFoundError: out("git no disponible.")

section("10) CHECKLIST FASE 2")
router_txt = (ROOT/"lib/core/navigation/app_router.dart").read_text(encoding="utf-8", errors="replace")
page_txt = (ROOT/page).read_text(encoding="utf-8", errors="replace") if (ROOT/page).exists() else ""
prodprov = (ROOT/"lib/features/inventario/presentation/providers/producto_providers.dart").read_text(encoding="utf-8", errors="replace")
checks = [
    ("Tablas Drift schema v96", (ROOT/"lib/features/inventario/data/dao/tipos_producto_dinamicos_table.dart").exists()),
    ("Entidad TipoProductoDinamico", (ROOT/"lib/features/inventario/domain/entities/tipo_producto_dinamico.dart").exists()),
    ("Entidad AtributoProductoDinamico", (ROOT/"lib/features/inventario/domain/entities/atributo_producto_dinamico.dart").exists()),
    ("Repo impl Tipo", (ROOT/"lib/features/inventario/data/repositories/tipo_producto_dinamico_repository_impl.dart").exists()),
    ("Repo impl Atributo", (ROOT/"lib/features/inventario/data/repositories/atributo_producto_dinamico_repository_impl.dart").exists()),
    ("Repo valores transaccional", (ROOT/"lib/features/inventario/data/repositories/valores_atributos_repository.dart").exists()),
    ("Providers dinamicos", (ROOT/"lib/features/inventario/presentation/providers/inventario_dinamico_providers.dart").exists()),
    ("Pagina administracion tipos", (ROOT/"lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart").exists()),
    ("Pagina administracion atributos", (ROOT/"lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart").exists()),
    ("Ruta tipos", "tipos-dinamicos" in router_txt),
    ("Ruta atributos", "atributos-dinamicos" in router_txt),
    ("Boton a tipos en lista", "TiposProductoDinamicosPage.routeName" in (ROOT/"lib/features/inventario/presentation/pages/productos_page.dart").read_text(encoding="utf-8", errors="replace")),
    ("Seccion dinamica en formulario", "_seccionAtributosDinamicos" in page_txt),
    ("Guardado tipo+valores transaccional", "guardarTipoYValores" in page_txt),
    ("ProductoController retorna id", "Future<int?> guardar" in prodprov),
    ("Pruebas test/inventario", bool((ROOT/"test/inventario").exists() and list((ROOT/"test/inventario").rglob("*.dart")))),
    ("Supabase en pubspec", bool(re.search(r"supabase", pub.read_text(encoding="utf-8", errors="replace"), re.I)) if pub.exists() else False),
]
for nombre, ok in checks: out(f"  {'[OK] ' if ok else '[--] '} {nombre}")

section("FIN")
out("Si la pantalla roja muestra una excepcion, copia tal cual la linea 'Exception:' o 'RenderFlex overflowed'.")
REPORT.write_text("\n".join(lines_out) + "\n", encoding="utf-8")
print(f"\nReporte guardado en: {REPORT}")
