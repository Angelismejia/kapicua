"""Comprueba que nada pueda publicar Kapicua sin que alguien lo decida.

Esto no mira el codigo de la aplicacion: mira los propios flujos de
GitHub Actions, que son lo unico capaz de publicar.

Desde el 27 de diciembre hay dos acciones separadas a proposito:
integrar cambios y publicar. Este guardian impone esa separacion, mas
las reglas que la sostienen:

  1. Todo trabajo que tenga credenciales tiene que estar detras de un
     "environment", es decir, detras de la aprobacion manual.

  2. Un flujo que tenga credenciales SOLO puede dispararse a mano. Si
     alguien le añade 'push', 'pull_request' o 'schedule', vuelve el
     despliegue automatico y esto falla.

  3. El trabajo que publica tiene que limitarse a main.

  4. El trabajo que publica tiene que depender de que pasen las pruebas
     en esa misma ejecucion.

  5. Los trabajos de pruebas no pueden tener credenciales.

Se ejecuta solo en CI. A mano:  python herramientas/comprobar_candados.py
"""

import sys
import pathlib
import re

try:
    import yaml
except ImportError:
    print("Falta PyYAML.  Instalalo con:  pip install pyyaml")
    sys.exit(2)

RAIZ = pathlib.Path(__file__).resolve().parent.parent
FLUJOS = RAIZ / ".github" / "workflows"

# Disparadores que hacen que un flujo corra sin que nadie lo pida.
AUTOMATICOS = {"push", "pull_request", "pull_request_target", "schedule",
               "repository_dispatch", "release", "issues", "watch"}

# Trabajos de pruebas: nunca deben recibir credenciales.
SIN_CREDENCIALES = {
    ("ci.yml", "analyze-and-test"),
    ("ci.yml", "reglas"),
    ("ci.yml", "candados"),
    ("publicar.yml", "analyze-and-test"),
    ("publicar.yml", "reglas"),
    ("publicar.yml", "candados"),
    ("probar-aprobacion.yml", "esperar-aprobacion"),
}

# El unico trabajo autorizado a publicar.
PUBLICA = ("publicar.yml", "deploy")

fallos = []
resumen = []


def secretos_de(bloque) -> set:
    """Nombres de secretos que menciona un trozo de YAML."""
    texto = yaml.safe_dump(bloque, default_flow_style=False, allow_unicode=True)
    nombres = set(re.findall(r"secrets\.([A-Za-z_][A-Za-z0-9_]*)", texto))
    # Un trabajo que llama a otro flujo puede heredarle los secretos.
    if isinstance(bloque, dict) and bloque.get("secrets"):
        nombres.add(f"(heredados: {bloque['secrets']})")
    return nombres


archivos = sorted(FLUJOS.glob("*.yml")) + sorted(FLUJOS.glob("*.yaml"))
if not archivos:
    fallos.append("No se encontro ningun flujo en .github/workflows")

for ruta in archivos:
    datos = yaml.safe_load(ruta.read_text(encoding="utf-8"))
    # PyYAML convierte la clave 'on' en True.
    disparadores = datos.get(True) or datos.get("on") or {}
    if isinstance(disparadores, str):
        disparadores = {disparadores: None}
    if isinstance(disparadores, list):
        disparadores = {d: None for d in disparadores}
    automaticos = sorted(set(disparadores) & AUTOMATICOS)

    con_credenciales = []
    for nombre, trabajo in (datos.get("jobs") or {}).items():
        secretos = secretos_de(trabajo)
        entorno = trabajo.get("environment")
        resumen.append((ruta.name, nombre, sorted(secretos), entorno))
        if secretos:
            con_credenciales.append(nombre)

        # Regla 1
        if secretos and not entorno:
            fallos.append(
                f"{ruta.name} / '{nombre}': usa credenciales "
                f"({', '.join(sorted(secretos))}) pero NO tiene "
                f"'environment'. Podria publicar sin aprobacion."
            )

        # Regla 5
        if (ruta.name, nombre) in SIN_CREDENCIALES and secretos:
            fallos.append(
                f"{ruta.name} / '{nombre}': es un trabajo de pruebas y no "
                f"debe tener credenciales, pero menciona "
                f"{', '.join(sorted(secretos))}."
            )

    # Regla 2: credenciales => solo a mano.
    if con_credenciales and automaticos:
        fallos.append(
            f"{ruta.name}: tiene credenciales (en {', '.join(con_credenciales)}) "
            f"y ademas se dispara solo con {', '.join(automaticos)}. "
            f"Eso es despliegue automatico: quita esos disparadores y deja "
            f"solo 'workflow_dispatch'."
        )

# Reglas 3 y 4, sobre el trabajo que publica.
archivo_pub, nombre_pub = PUBLICA
ruta_pub = FLUJOS / archivo_pub
if not ruta_pub.exists():
    fallos.append(f"Falta {archivo_pub}: es el unico flujo que puede publicar.")
else:
    datos = yaml.safe_load(ruta_pub.read_text(encoding="utf-8"))
    pub = (datos.get("jobs") or {}).get(nombre_pub)
    if pub is None:
        fallos.append(f"{archivo_pub} ya no tiene trabajo '{nombre_pub}'.")
    else:
        if not pub.get("environment"):
            fallos.append(
                f"{archivo_pub} / '{nombre_pub}': le falta 'environment'. "
                f"No hay aprobacion manual."
            )
        condicion = str(pub.get("if", ""))
        if "refs/heads/main" not in condicion:
            fallos.append(
                f"{archivo_pub} / '{nombre_pub}': su 'if' ya no lo limita a "
                f"main. Podria publicar desde cualquier rama."
            )
        necesita = pub.get("needs") or []
        if isinstance(necesita, str):
            necesita = [necesita]
        for exigido in ("analyze-and-test", "reglas", "candados"):
            if exigido not in necesita:
                fallos.append(
                    f"{archivo_pub} / '{nombre_pub}': ya no depende de "
                    f"'{exigido}'. Podria publicar sin que esas pruebas pasen."
                )

print("Trabajos encontrados")
print("-" * 74)
for archivo, nombre, secretos, entorno in resumen:
    cred = ", ".join(secretos) if secretos else "ninguna"
    ent = entorno if entorno else "(sin aprobacion manual)"
    print(f"  {archivo:22} {nombre:18} credenciales: {cred}")
    print(f"  {'':22} {'':18} entorno:      {ent}")
print("-" * 74)

if fallos:
    print(f"\nFALLA: {len(fallos)} problema(s)\n")
    for f in fallos:
        print(f"  - {f}")
    sys.exit(1)

print("\nBIEN: publicar exige mano humana, rama main, pruebas en verde")
print("      y aprobacion en el entorno. Ningun flujo publica solo.")
