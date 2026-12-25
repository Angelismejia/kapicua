# Plan: cambiar el PIN familiar por códigos de invitación

Propuesta para revisión. **Nada de esto está implementado todavía.**

## 1. Cómo está hoy

El PIN es una constante de compilación:

```dart
// lib/presentation/screens/family_gate_screen.dart
const String kFamilyPin = String.fromEnvironment('FAMILY_PIN', ...);
```

Se inyecta en CI (`--dart-define=FAMILY_PIN=${{ secrets.FAMILY_PIN }}`), así que
no está en el código fuente — pero sí queda escrito tal cual dentro de
`main.dart.js`, que cualquiera descarga. En el bundle de producción se lee:

```
if(B.p.c1(r.d.a.a)!=="NNNN")   // el PIN real, en claro
```

Lo comprueban dos pantallas, las dos **en el teléfono, no en el servidor**:

- `SignupPinScreen` — primer paso para registrarse.
- `FamilyGateScreen` — alguien que ya entró pero todavía no tiene jugador.

### Lo importante: el PIN hoy no protege nada

Quien decide de verdad quién es de la familia son las reglas, y dicen:

```
function isFamilyMember() {
  return request.auth != null &&
    request.auth.token.firebase.sign_in_provider != 'anonymous';
}
```

O sea: **cualquier cuenta de correo**, venga de donde venga. Alguien que se
registre por su cuenta contra Firebase Auth, sin pasar nunca por la pantalla del
PIN, queda dentro: lee y escribe `/games`, lee `/rules` y todas las estadísticas.

Por eso el PIN y la lista de miembros son el mismo trabajo, no dos. Cambiar el
PIN por códigos sin cerrar `isFamilyMember()` no arregla nada; cerrar
`isFamilyMember()` sin códigos deja sin forma de entrar a quien venga nuevo.

## 2. A dónde queremos llegar

1. Ningún secreto en el bundle.
2. El código se valida en el servidor, no en el teléfono.
3. Caducan y se pueden revocar.
4. Quien ya está dentro no se entera de nada: mismas cuentas, mismos uid,
   mismos jugadores vinculados, mismos permisos.

## 3. Dos caminos

### Opción A — sólo reglas de Firestore (recomendada)

Las reglas de seguridad **son** servidor: corren en Google, el cliente no las
puede saltar. No hace falta Cloud Functions ni pasar el proyecto a Blaze.

**Colección nueva `inviteCodes/{codigo}`** — el id del documento es el código:

| campo | para qué |
|---|---|
| `creadoPor` | uid del admin que lo generó |
| `creado` | cuándo |
| `expira` | timestamp; pasada esa fecha no sirve |
| `revocado` | `true` lo mata al instante |
| `maxUsos` / `usos` | uno por persona, o varios si se quiere |
| `nota` | "para el primo Luis" |

```
match /inviteCodes/{codigo} {
  // Nadie puede leer ni listar: el código no sale nunca del servidor.
  allow read: if isAdmin();
  allow write: if isAdmin();
}
```

**Canje.** Quien se registra escribe `inviteRedemptions/{suUid}` con el código
que tecleó. La regla lo valida contra la colección que él no puede leer:

```
match /inviteRedemptions/{uid} {
  allow read: if request.auth != null && request.auth.uid == uid;
  allow create: if request.auth != null
    && request.auth.uid == uid
    && exists(/databases/$(database)/documents/inviteCodes/$(request.resource.data.codigo))
    && get(/databases/$(database)/documents/inviteCodes/$(request.resource.data.codigo))
         .data.get('revocado', false) == false
    && get(/databases/$(database)/documents/inviteCodes/$(request.resource.data.codigo))
         .data.expira > request.time;
  allow update, delete: if isAdmin();
}
```

**Y entonces, y sólo entonces:**

```
function isFamilyMember() {
  return request.auth != null
    && request.auth.token.firebase.sign_in_provider != 'anonymous'
    && (exists(/databases/$(database)/documents/members/$(request.auth.uid))
        || exists(/databases/$(database)/documents/inviteRedemptions/$(request.auth.uid)));
}
```

Un código de 10 caracteres al azar son ~50 bits: adivinarlo a ciegas no es
viable, y cada intento fallido es una escritura rechazada que no deja rastro
útil al que prueba.

- **A favor:** cero costo, cero infraestructura nueva, se prueba entero en el
  emulador, el secreto nunca viaja al cliente.
- **En contra:** no hay límite de intentos por minuto (sí lo habría con
  Functions); el conteo de usos hay que hacerlo con una transacción del cliente
  validada por la regla, que es algo más enredado.

### Opción B — Cloud Function (requiere plan Blaze)

Una función `canjearInvitacion(codigo)` valida, cuenta usos, limita intentos y
pone un *custom claim* `familia: true` en la cuenta. Las reglas quedan de una
línea: `request.auth.token.familia == true`.

- **A favor:** límite de intentos de verdad, claims en el token (sin `exists()`
  en cada lectura, que se cobran), auditoría central.
- **En contra:** hay que habilitar facturación, mantener un despliegue más, y
  los claims tardan hasta una hora en refrescarse salvo que se fuerce.

**Recomiendo A** por el tamaño de esto: es una liga familiar de 15 personas, no
un producto. Si algún día hay varias ligas, B se justifica.

## 4. Orden de la migración (sin romper a nadie)

Cada paso es reversible y ninguno deja a la familia fuera.

0. **(Hecho, sin desplegar)** Cerrar el agujero de `isFamilyMember()`, que es
   independiente de los códigos y más urgente. Ver
   `firestore.rules.paso2` y la sección 6 de este documento.
1. **Llenar `members`.** Ya no hace falta que un admin se acuerde: la app
   apunta sola a cada persona en cuanto abre sesión con su jugador vinculado
   (`_asegurarMiembro` en `auth_gate.dart`). La pantalla de Configuración ›
   Miembros sirve para comprobar que estén todos.
2. **Crear `inviteCodes` y `inviteRedemptions`** con sus reglas, y una pantalla
   de admin para generar, ver y revocar códigos. En este punto nada cambia para
   nadie: el PIN sigue funcionando igual.
3. **Cambiar las dos pantallas** para que pidan "código de invitación" en vez de
   PIN, y canjeen contra Firestore. Dejar el PIN aceptado también, como red,
   durante una o dos semanas.
4. **Probar con una cuenta nueva de verdad**, de principio a fin, en un teléfono
   que no sea el tuyo.
5. **Cerrar `isFamilyMember()`** con la lista de miembros + canjes. Éste es el
   paso delicado: si falta alguien en el paso 1, ese alguien deja de ver las
   partidas hasta que lo agregues.
6. **Quitar `kFamilyPin`**, el `--dart-define` y el secreto de GitHub.

## 5. Lo que hay que vigilar

- **El paso 5 puede dejar gente fuera.** Se arregla en segundos agregándola a
  `members`, pero hay que estar mirando cuando se haga, no de noche.
- **`exists()` y `get()` en reglas cuestan lecturas.** Con 15 personas es nada.
- **Quien ya está dentro no canjea nada**: entra por `members`, por eso el paso
  1 va primero.
- **Códigos por WhatsApp**: que caduquen en días, no en meses.


## 6. Lo que ya está hecho (pendiente de desplegar)

### `firestore.rules` — se puede desplegar ya, no niega nada nuevo

- `players` deja de ser de lectura pública: `allow read: if request.auth != null`.
- `members` deja que cada quien se apunte a sí mismo, pero sólo si ya existe un
  jugador que apunta a su cuenta. La regla lo comprueba con un `get()`.

### `firestore.rules.paso2` — espera a que la lista esté completa

- `isFamilyMember()` exige documento en `/members`.
- Crear un jugador nuevo pasa a ser cosa de un admin.
- Vincularse a un jugador libre sigue abierto a cualquier cuenta real: es la
  puerta de entrada, y la protege el que un admin tuvo que crear el nombre.

### App

- El registro abre sesión anónima antes de leer la lista de jugadores y la
  convierte en cuenta de correo al terminar.
- Al entrar, quien tenga jugador vinculado se apunta solo en `/members`
  (con una marca en el teléfono para no gastar una lectura en cada arranque).
- "Soy nuevo en la liga" avisa, cuando llegue el paso 2, de que hay que pedirle
  a un admin que lo agregue.

### Pruebas

`test_rules/reglas.test.js` — 35 pruebas contra el emulador, de los dos juegos
de reglas a la vez. **No se han podido ejecutar todavía: el emulador de
Firestore necesita Java y esta máquina no lo tiene.**
