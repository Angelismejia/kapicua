"""Comprueba que nada pueda publicar Kapicua sin aprobacion manual.

Esto no mira el codigo de la aplicacion: mira los propios flujos de
GitHub Actions, que son lo unico que puede publicar.

La regla que impone, y es la importante:

    TODO trabajo que tenga credenciales tiene que estar detras de un
    "environment", es decir, detras de la aprobacion manual.

Si alguien añade mañana un trabajo nuevo que use
secrets.FIREBASE_SERVICE_ACCOUNT y se olvida del environment, esta
comprobacion falla y el cambio no entra. Por eso existe: para que el
candado no se pueda quitar sin querer.

Se ejecuta sola en CI. A mano:  python herramientas/comprobar_candados.py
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

# Los trabajos que corren pruebas no deben tener ninguna credencial.
SIN_CREDENCIALES = {
    ("seguridad.yml", "reglas"),
    ("seguridad.yml", "candados"),
    ("ci.yml", "analyze-and-test"),
    ("ci.yml", "reglas"),
    ("ci.yml", "candados"),
    # La prueba del candado tiene entorno pero NO debe tener credenciales:
    # su gracia es comprobar la aprobacion sin tocar nada de produccion.
    ("probar-aprobacion.yml", "esperar-aprobacion"),
}

fallos = []
resumen = []


def secretos_de(bloque) -> set:
    """Devuelve los nombres de secretos que menciona un trozo de YAML."""
    texto = yaml.safe_dump(bloque, default_flow_style=False, allow_unicode=True)
    return set(re.findall(r"secrets\.([A-Za-z_][A-Za-z0-9_]*)", texto))


archivos = sorted(FLUJOS.glob("*.yml")) + sorted(FLUJOS.glob("*.yaml"))
if not archivos:
    fallos.append("No se encontro ningun flujo en .github/workflows")

for ruta in archivos:
    datos = yaml.safe_load(ruta.read_text(encoding="utf-8"))
    for nombre, trabajo in (datos.get("jobs") or {}).items():
        secretos = secretos_de(trabajo)
        entorno = trabajo.get("environment")
        resumen.append((ruta.name, nombre, sorted(secretos), entorno))

        # Regla 1: credenciales solo detras de la aprobacion manual.
        if secretos and not entorno:
            fallos.append(
                f"{ruta.name} / trabajo '{nombre}': usa secretos "
                f"({', '.join(sorted(secretos))}) pero NO tiene "
                f"'environment'. Podria publicar sin aprobacion."
            )

        # Regla 2: los trabajos de pruebas, sin credenciales nunca.
        if (ruta.name, nombre) in SIN_CREDENCIALES and secretos:
            fallos.append(
                f"{ruta.name} / trabajo '{nombre}': es un trabajo de "
                f"pruebas y no debe tener credenciales, pero menciona "
                f"{', '.join(sorted(secretos))}."
            )

# Regla 3: el deploy sigue exigiendo que pasen las pruebas.
ci = FLUJOS / "ci.yml"
if ci.exists():
    datos = yaml.safe_load(ci.read_text(encoding="utf-8"))
    deploy = (datos.get("jobs") or {}).get("deploy")
    if deploy is None:
        fallos.append("ci.yml ya no tiene trabajo 'deploy'; revisa esta comprobacion.")
    else:
        necesita = deploy.get("needs") or []
        if isinstance(necesita, str):
            necesita = [necesita]
        for exigido in ("analyze-and-test", "reglas", "candados"):
            if exigido not in necesita:
                fallos.append(
                    f"ci.yml / 'deploy': ya no depende de '{exigido}'. "
                    f"Podria publicar sin que esas pruebas pasen."
                )
        if not deploy.get("environment"):
            fallos.append("ci.yml / 'deploy': le falta 'environment'. No hay aprobacion manual.")

print("Trabajos encontrados")
print("-" * 72)
for archivo, nombre, secretos, entorno in resumen:
    cred = ", ".join(secretos) if secretos else "ninguna"
    ent = entorno if entorno else "(sin aprobacion manual)"
    print(f"  {archivo:16} {nombre:18} credenciales: {cred}")
    print(f"  {'':16} {'':18} entorno:      {ent}")
print("-" * 72)

if fallos:
    print(f"\nFALLA: {len(fallos)} problema(s)\n")
    for f in fallos:
        print(f"  - {f}")
    sys.exit(1)

print("\nBIEN: ningun trabajo con credenciales puede correr sin aprobacion manual.")
