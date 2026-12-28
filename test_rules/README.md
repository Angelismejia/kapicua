# Pruebas de las reglas de Firestore

Corren **solo contra el emulador local**, con proyectos falsos
(`kapicua-pruebas`, `kapicua-pruebas-paso2`). No tocan `kapicua-domino`
ni despliegan nada.

Prueban dos archivos a la vez:

- `../firestore.rules` — lo que queremos desplegar ahora.
- `../firestore.rules.paso2` — el cierre de `isFamilyMember()`, que
  espera a que la lista `/members` esté completa.

## Cómo correrlas

Hacen falta tres cosas, y las versiones importan. CI usa exactamente
estas, así que conviene usar las mismas en local: si no, las pruebas de
aquí y las de GitHub no comprueban lo mismo.

| Qué | Versión | Por qué esa |
|---|---|---|
| Java | **25 o superior** | Firebase CLI 16 no arranca el emulador con menos |
| Node | **22 o superior** | Firebase CLI 16 lo exige |
| Firebase CLI | **16.0.1** | la que fijan los flujos de GitHub |

```sh
npm install -g firebase-tools@16.0.1
cd test_rules
npm ci
npm test
```

Se usa `npm ci` y no `npm install` porque respeta `package-lock.json` al
pie de la letra: las pruebas de seguridad corren siempre contra las
mismas dependencias.

Si no hay Java en el PATH, vale con uno portátil:

```sh
export JAVA_HOME=/ruta/al/jdk-25-jre
export PATH="$JAVA_HOME/bin:$PATH"
npm test
```

Con un Java anterior al 25 el emulador no arranca y el mensaje lo dice
claro: *"firebase-tools no longer supports Java version before 25"*.

El emulador usa el puerto 8099 (ver `firebase.json` de esta carpeta) para
no chocar con el 8080, que suele estar ocupado.
