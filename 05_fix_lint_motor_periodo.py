#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
05_fix_lint_motor_periodo.py · FiscoGest RD · F2-1 cierre de lint
Corrige el info `sort_constructors_first` en motor_periodo_fiscal.dart:
el constructor de PeriodoNoOperativoException debe ir antes de los campos.
"""
import os, sys, shutil, subprocess, datetime, pathlib


def find_root():
    for c in [pathlib.Path(os.environ.get("FISCOGEST_ROOT", "")),
              pathlib.Path.cwd(), pathlib.Path.home() / "fiscogest_rd"]:
        if c and (c / "pubspec.yaml").exists():
            return c.resolve()
    sys.exit("ERROR: pubspec.yaml no encontrado; ejecuta dentro de ~/fiscogest_rd")


ROOT = find_root()
TS = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
BACKUP = ROOT / "backups" / f"fix_lint_{TS}"

REL = "lib/core/contabilidad/domain/services/motor_periodo_fiscal.dart"

ANCLA_VIEJA = """class PeriodoNoOperativoException implements Exception {
  final String codigoPeriodo;
  final String mensajeClave;

  PeriodoNoOperativoException(this.codigoPeriodo, this.mensajeClave);"""

ANCLA_NUEVA = """class PeriodoNoOperativoException implements Exception {
  PeriodoNoOperativoException(this.codigoPeriodo, this.mensajeClave);

  final String codigoPeriodo;
  final String mensajeClave;"""

ruta = ROOT / REL
if not ruta.exists():
    sys.exit(f"FALTA ARCHIVO: {REL}")

txt = ruta.read_text(encoding="utf-8")

if ANCLA_NUEVA in txt and ANCLA_VIEJA not in txt:
    print("Ya aplicado (orden nuevo presente); no se escribe nada.")
elif ANCLA_VIEJA not in txt:
    sys.exit("ANCLA NO ENCONTRADA en el orden esperado; no se escribe nada. Revisar manualmente.")
elif txt.count(ANCLA_VIEJA) != 1:
    sys.exit(f"ANCLA AMBIGUA: count={txt.count(ANCLA_VIEJA)}; no se escribe nada.")
else:
    BACKUP.mkdir(parents=True, exist_ok=True)
    destino = BACKUP / REL
    destino.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ruta, destino)
    print(f"Backup en: {BACKUP}")
    nuevo = txt.replace(ANCLA_VIEJA, ANCLA_NUEVA, 1)
    ruta.write_text(nuevo, encoding="utf-8")
    print("Escrito:", REL)

print("\n=== flutter analyze lib/core/contabilidad ===")
herramienta = shutil.which("flutter") or shutil.which("dart")
if herramienta:
    cmd = [herramienta, "analyze", "lib/core/contabilidad"]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=300)
    print("exit code:", r.returncode)
    print((r.stdout + r.stderr)[-4000:])
else:
    print("No hay flutter/dart en PATH. Corre manualmente:")
    print("   flutter analyze lib/core/contabilidad")

print("\n=== VERIFICACIÓN POR GREP ===")
final = ruta.read_text(encoding="utf-8")
lineas = final.splitlines()
for i, ln in enumerate(lineas, 1):
    if "PeriodoNoOperativoException(" in ln or "final String codigoPeriodo" in ln:
        print(f"{i:4d}| {ln}")
print("\nEsperado: constructor antes de los 'final String'.")
