"""Comprueba que comprobar_candados.py detecta lo que tiene que detectar.

Un guardian que siempre dice que todo esta bien no sirve de nada. Esto
rompe los flujos a proposito, en copias temporales, y exige que el
guardian se queje. Si alguna rotura pasa desapercibida, esto falla.

Nunca toca los archivos de verdad: trabaja sobre copias.

A mano:  python herramientas/probar_guardian.py
"""

import pathlib
import shutil
import subprocess
import sys
import tempfile

RAIZ = pathlib.Path(__file__).resolve().parent.parent
FLUJOS = RAIZ / ".github" / "workflows"
GUARDIAN = RAIZ / "herramientas" / "comprobar_candados.py"

# (nombre, archivo a tocar, texto viejo, texto nuevo)
ROTURAS = [
    (
        "volver a habilitar el despliegue automatico",
        "publicar.yml",
        "on:\n  workflow_dispatch:",
        "on:\n  push:\n    branches: [main]\n  workflow_dispatch:",
    ),
    (
        "mover el deploy a un flujo que corre solo",
        "ci.yml",
        "      - run: flutter test",
        "      - run: flutter test\n        env:\n          X: ${{ secrets.FIREBASE_SERVICE_ACCOUNT }}",
    ),
    (
        "quitar la aprobacion manual del deploy",
        "publicar.yml",
        "    environment: produccion",
        "",
    ),
    (
        "dejar que publique desde cualquier rama",
        "publicar.yml",
        "    if: github.ref == 'refs/heads/main'",
        "    if: always()",
    ),
    (
        "publicar sin esperar a las pruebas",
        "publicar.yml",
        "    needs: [analyze-and-test, reglas, candados]",
        "    needs: [candados]",
    ),
    (
        "dar credenciales a un trabajo de pruebas",
        "publicar.yml",
        "      - run: npm ci\n        working-directory: test_rules",
        "      - run: echo ${{ secrets.FAMILY_PIN }}\n      - run: npm ci\n        working-directory: test_rules",
    ),
]


def preparar(destino: pathlib.Path) -> None:
    (destino / "herramientas").mkdir(parents=True)
    (destino / ".github" / "workflows").mkdir(parents=True)
    shutil.copy2(GUARDIAN, destino / "herramientas" / GUARDIAN.name)
    for f in FLUJOS.glob("*.yml"):
        shutil.copy2(f, destino / ".github" / "workflows" / f.name)


def correr(destino: pathlib.Path):
    return subprocess.run(
        [sys.executable, str(destino / "herramientas" / GUARDIAN.name)],
        capture_output=True, text=True,
    )


fallos = []

with tempfile.TemporaryDirectory() as tmp:
    base = pathlib.Path(tmp) / "intacto"
    preparar(base)
    r = correr(base)
    if r.returncode != 0:
        fallos.append("Sin tocar nada el guardian ya se queja:\n" + r.stdout[-600:])
        print("  [x] sin tocar nada -> deberia pasar, pero FALLA")
    else:
        print("  [ok] sin tocar nada -> pasa")

for i, (titulo, archivo, viejo, nuevo) in enumerate(ROTURAS):
    with tempfile.TemporaryDirectory() as tmp:
        destino = pathlib.Path(tmp) / f"rotura{i}"
        preparar(destino)
        ruta = destino / ".github" / "workflows" / archivo
        texto = ruta.read_text(encoding="utf-8")
        if texto.count(viejo) != 1:
            fallos.append(
                f"'{titulo}': el texto a sustituir aparece "
                f"{texto.count(viejo)} veces en {archivo}, se esperaba 1. "
                f"Actualiza esta prueba."
            )
            print(f"  [x] {titulo} -> no se pudo aplicar")
            continue
        ruta.write_text(texto.replace(viejo, nuevo, 1), encoding="utf-8")
        r = correr(destino)
        if r.returncode == 0:
            fallos.append(f"'{titulo}': el guardian NO lo detecto.")
            print(f"  [x] {titulo} -> NO detectado")
        else:
            print(f"  [ok] {titulo} -> detectado")

if fallos:
    print(f"\nFALLA: {len(fallos)} problema(s)\n")
    for f in fallos:
        print(f"  - {f}")
    sys.exit(1)

print(f"\nBIEN: el guardian detecta las {len(ROTURAS)} roturas probadas.")
