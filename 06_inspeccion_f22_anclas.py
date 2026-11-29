#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
06_inspeccion_f22_anclas.py · FiscoGest RD · F2-2 · LECTURA SOLAMENTE
Anclas exactas para reportes fiscales: repo Drift, router, datos del negocio,
compras (607) y patrón PDF/Share. No modifica nada.
"""
import os, re, sys, shutil, subprocess, pathlib


def find_root():
    for c in [pathlib.Path(os.environ.get("FISCOGEST_ROOT", "")),
              pathlib.Path.cwd(), pathlib.Path.home() / "fiscogest_rd"]:
        if c and (c / "pubspec.yaml").exists():
            return c.resolve()
    sys.exit("ERROR: pubspec.yaml no encontrado; ejecuta dentro de ~/fiscogest_rd")


ROOT = find_root()


def banner(t):
    print("\n" + "=" * 78)
    print("=" * 20 + " " + t.upper() + " " * max(0, 20 - len(t)) + "=")
    print("=" * 78)


def read(rel):
    ruta = ROOT / rel
    if not ruta.exists():
        return None
    try:
        return ruta.read_text(encoding="utf-8", errors="replace")
    except Exception as e:
        return f"<<ERROR LEYENDO {rel}: {e}>>"


def dump(rel, start=None, end=None, max_lines=1000):
    txt = read(rel)
    print(f"\n----- {rel} -----")
    if txt is None:
        print("  [NO EXISTE]")
        return
    lineas = txt.splitlines()
    s = (start or 1) - 1
    e = end or len(lineas)
    if len(lineas) > max_lines and start is None and end is None:
        print(f"  [grande: {len(lineas)} líneas; índice]")
        index_symbols(rel)
        return
    for i in range(s, min(e, len(lineas))):
        print(f"{i+1:5d}| {lineas[i]}")


def index_symbols(rel):
    txt = read(rel)
    print(f"\n----- ÍNDICE: {rel} -----")
    if txt is None:
        print("  [NO EXISTE]")
        return
    patrones = [
        r"^\s*(abstract\s+|mixin\s+|class\s+|enum\s+|extension\s+)\w+",
        r"^\s*(static\s+const\s+\w+\s*=\s*)",
        r"^\s*(Future<[^>]*>\s+|Stream<[^>]*>\s+|void\s+|Widget\s+|String\s+|int\s+|double\s+|bool\s+|List<[^>]*>\s+)\w+\s*\(",
    ]
    rx = re.compile("|".join(f"(?:{p})" for p in patrones))
    for i, ln in enumerate(txt.splitlines(), 1):
        if rx.search(ln):
            print(f"{i:5d}| {ln.strip()[:120]}")


def tree(rel):
    base = ROOT / rel
    print(f"\n----- ÁRBOL: {rel} -----")
    if not base.exists():
        print("  [NO EXISTE]")
        return
    for p in sorted(base.rglob("*.dart")):
        n = len(p.read_text(encoding="utf-8", errors="replace").splitlines())
        print(f"  {n:5d}  {p.relative_to(ROOT)}")


def grep(patron, dirs, ctx=1, etiqueta="", max_hits=60):
    rx = re.compile(patron, re.IGNORECASE)
    hits = []
    for d in dirs:
        base = ROOT / d
        if not base.exists():
            continue
        for ruta in sorted(base.rglob("*.dart")):
            try:
                lineas = ruta.read_text(encoding="utf-8", errors="replace").splitlines()
            except Exception:
                continue
            for n, ln in enumerate(lineas):
                if rx.search(ln):
                    bloque = "\n".join(
                        f"{ruta.relative_to(ROOT)}:{j+1}| {lineas[j]}"
                        for j in range(max(0, n - ctx), min(len(lineas), n + ctx + 1))
                    )
                    hits.append(bloque)
    print(f"\n----- GREP: {etiqueta or patron} ({len(hits)}) -----")
    for h in hits[:max_hits]:
        print(h)
        print("  " + "-" * 56)
    if len(hits) > max_hits:
        print(f"  ... {len(hits) - max_hits} más")


def glob_dump(pattern, max_lines=420):
    hits = sorted(ROOT.glob(pattern))
    print(f"\n----- GLOB {pattern} ({len(hits)} archivos) -----")
    for h in hits:
        rel = str(h.relative_to(ROOT))
        txt = h.read_text(encoding="utf-8", errors="replace")
        if len(txt.splitlines()) <= max_lines:
            dump(rel)
        else:
            index_symbols(rel)


def dump_enum(pattern, nombre):
    for ruta in sorted(ROOT.glob(pattern)):
        txt = ruta.read_text(encoding="utf-8", errors="replace")
        lineas = txt.splitlines()
        start = next((i for i, l in enumerate(lineas) if re.search(r"enum\s+" + nombre + r"\b", l)), None)
        if start is None:
            continue
        brace = 0
        begun = False
        end = start
        for j in range(start, len(lineas)):
            brace += lineas[j].count("{") - lineas[j].count("}")
            if "{" in lineas[j]:
                begun = True
            if begun and brace <= 0 and j > start:
                end = j
                break
        print(f"\n----- enum {nombre} en {ruta.relative_to(ROOT)} -----")
        for i in range(start, end + 1):
            print(f"{i+1:5d}| {lineas[i]}")
        return
    print(f"\n[enum {nombre} no encontrado en {pattern}]")


banner("1 · Repositorio Drift de reportes")
dump("lib/features/reportes/data/reportes_repository.dart", max_lines=1200)

banner("2 · Páginas de reportes")
dump("lib/features/reportes/presentation/pages/detalle_reporte_page.dart", max_lines=900)
index_symbols("lib/features/reportes/presentation/pages/dashboard_economico_page.dart")
grep(r"context\.push|context\.go|GoRoute|routePath|IconButton|ElevatedButton|TextButton|Share\.",
     ("lib/features/reportes/presentation/pages",), ctx=2,
     etiqueta="navegación y acciones en páginas de reportes", max_hits=50)

banner("3 · Router (rutas reportes / impuestos)")
grep(r"reportes|Reportes|impuestos|Impuestos|dashboard_economico|detalle_reporte",
     ("lib/core/navigation",), ctx=3, etiqueta="entradas de ruta", max_hits=90)
dump("lib/core/navigation/app_router.dart", max_lines=1100)

banner("4 · Configuración del negocio (nombre, RNC, teléfono, dirección, ITBIS)")
tree("lib/features/configuracion")
dump("lib/features/configuracion/data/dao/configuracion_table.dart")
grep(r"nombreNegocio|nombreComercial|nombreEmpresa|rnc|telefono|direccion|impuestoPorcentaje|nit|cedula",
     ("lib/features/configuracion",), ctx=2, etiqueta="campos de identidad del negocio", max_hits=70)
glob_dump("lib/features/configuracion/**/*repository*.dart")
glob_dump("lib/features/configuracion/**/entities/*.dart")

banner("5 · Compras: repositorio, entidades y estado")
dump("lib/features/comercial/domain/repositories/i_compra_repository.dart")
glob_dump("lib/features/comercial/domain/entities/compra*.dart")
glob_dump("lib/features/comercial/domain/entities/detalle_compra*.dart")
dump_enum("lib/features/comercial/**/*.dart", "EstadoCompra")
grep(r"Future<List<Compra|listarCompras|obtenerCompras|filtrarCompras|totalCompra|montoImpuesto",
     ("lib/features/comercial/data", "lib/features/comercial/domain"), ctx=1,
     etiqueta="métodos de consulta de compras", max_hits=60)

banner("6 · Patrón PDF y Share existente")
dump("lib/features/creditos/data/services/credito_documento_service_impl.dart", start=685, end=780)
grep(r"class PrintFormats|static .*ticket80|estimarAltoTicketMm", ("lib",), ctx=3,
     etiqueta="helper PrintFormats", max_hits=40)
grep(r"Printing\.sharePdf|Share\.shareXFiles|Share\.share\(|XFile\(",
     ("lib/features/creditos", "lib/features/caja", "lib/features/facturacion"), ctx=2,
     etiqueta="llamadas de compartir PDF", max_hits=40)

banner("7 · Módulo impuestos")
tree("lib/features/impuestos")
glob_dump("lib/features/impuestos/**/*.dart")

banner("8 · Servicios ITBIS / ISR existentes")
dump("lib/core/contabilidad/domain/services/calculadora_itbis.dart")
dump("lib/core/contabilidad/domain/services/calculadora_isr_retenciones.dart")

banner("9 · Tablas NCF / e-CF")
index_symbols("lib/features/e_cf/data/dao/ecfe_tables.dart")
grep(r"ncf|numeroComprobante|secuencia|tipoEmisor|tipoNCF",
     ("lib/features/e_cf", "lib/features/facturacion"), ctx=1,
     etiqueta="campos de número de comprobante fiscal", max_hits=40)

banner("10 · ANALYZE BASE F2-2 (anclas)")
existentes = [d for d in ("lib/features/reportes", "lib/core/contabilidad", "lib/features/impuestos")
              if (ROOT / d).exists()]
herramienta = shutil.which("flutter") or shutil.which("dart")
if herramienta and existentes:
    cmd = [herramienta, "analyze", *existentes]
    print("$", " ".join(cmd))
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=300)
    print("exit code:", r.returncode)
    print((r.stdout + r.stderr)[-5000:])
else:
    print("Sin binario o sin directorios. Corre: flutter analyze " + " ".join(existentes))

banner("FIN INSPECCIÓN ANCLAS · pega este bloque al chat")
