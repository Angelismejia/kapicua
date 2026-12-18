# Pruebas de las reglas de Firestore

Corren **solo contra el emulador local**, con proyectos falsos
(`kapicua-pruebas`, `kapicua-pruebas-paso2`). No tocan `kapicua-domino`
ni despliegan nada.

Prueban dos archivos a la vez:

- `../firestore.rules` — lo que queremos desplegar ahora.
- `../firestore.rules.paso2` — el cierre de `isFamilyMember()`, que
  espera a que la lista `/members` esté completa.

## Cómo correrlas

Hace falta Java (el emulador de Firestore corre sobre la JVM) y Node.

```sh
cd test_rules
npm install
npm test
```

Si no hay Java en el PATH, vale con uno portátil:

```sh
export JAVA_HOME=/ruta/al/jdk-21-jre
export PATH="$JAVA_HOME/bin:$PATH"
npm test
```

El emulador usa el puerto 8099 (ver `firebase.json` de esta carpeta) para
no chocar con el 8080, que suele estar ocupado.
