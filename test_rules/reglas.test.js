// Pruebas de firestore.rules contra el emulador.
//
//   cd test_rules && npm install && npm test
//
// Nunca tocan produccion: el emulador arranca vacio, con el id de
// proyecto "kapicua-pruebas", y todo lo que se escribe se borra al
// terminar. Hace falta Java instalado (el emulador de Firestore corre
// sobre la JVM).

import { test, before, after, beforeEach, describe } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  deleteDoc,
  updateDoc,
  collection,
  getDocs,
} from 'firebase/firestore';

// Dos juegos de reglas: el que esta en produccion (mas el arreglo de
// players) y el paso 2, que todavia no se despliega. Cada uno en su
// propio proyecto del emulador para que no se pisen.
let entorno;      // firestore.rules
let entornoPaso2; // firestore.rules.paso2

// --- quienes juegan en estas pruebas -------------------------------

const ADMIN = 'uid-admin';
const ADMIN_CORREO = 'angelismejia06@gmail.com';
const FAMILIA = 'uid-familia';
const FAMILIA_CORREO = 'tio@example.com';
const OTRO_FAMILIA = 'uid-otro';
const INVITADO = 'uid-invitado';
const OTRO_INVITADO = 'uid-otro-invitado';

/// Sesion anonima: es la que tiene el invitado y tambien, desde el
/// arreglo, quien esta a mitad del registro familiar.
const anonima = (uid) =>
  entorno.authenticatedContext(uid, {
    firebase: { sign_in_provider: 'anonymous' },
  });

/// Cuenta de verdad, con correo y contrasena.
const conCorreo = (uid, email) =>
  entorno.authenticatedContext(uid, {
    email,
    email_verified: true,
    firebase: { sign_in_provider: 'password' },
  });

const sinCuenta = () => entorno.unauthenticatedContext();

before(async () => {
  entorno = await initializeTestEnvironment({
    projectId: 'kapicua-pruebas',
    firestore: {
      rules: readFileSync('../firestore.rules', 'utf8'),
      host: '127.0.0.1',
      port: 8099,
    },
  });
  entornoPaso2 = await initializeTestEnvironment({
    projectId: 'kapicua-pruebas-paso2',
    firestore: {
      rules: readFileSync('../firestore.rules.paso2', 'utf8'),
      host: '127.0.0.1',
      port: 8099,
    },
  });
});

after(async () => {
  await entorno?.cleanup();
  await entornoPaso2?.cleanup();
});

async function sembrar(donde) {
  await donde.clearFirestore();
  // Datos de partida, escritos saltandose las reglas.
  await donde.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'players/p-vinculado'), {
      fullName: 'Angel Andy Mejia',
      shortName: 'Andy',
      active: true,
      authUid: FAMILIA,
      photoBase64: 'xxx',
    });
    await setDoc(doc(db, 'players/p-libre'), {
      fullName: 'Napoleon Mejia',
      shortName: 'Napo',
      active: true,
      authUid: null,
    });
    // Vinculado a alguien que todavia no figura en /members: es el
    // caso de quien abre la app por primera vez despues del cambio.
    await setDoc(doc(db, 'players/p-vinculado-sin-apuntar'), {
      fullName: 'Maria de los Angeles Fernandez',
      shortName: 'Maria',
      active: true,
      authUid: OTRO_FAMILIA,
    });
    // Jugador viejo, de antes de que existiera el campo authUid.
    await setDoc(doc(db, 'players/p-viejo'), {
      fullName: 'Bladimir Melo Santana',
      shortName: 'Bladimir',
      active: true,
    });
    await setDoc(doc(db, 'games/g1'), { fecha: 'hoy' });
    await setDoc(doc(db, 'rules/r1'), { texto: 'Se juega a 200 puntos.' });
    await setDoc(doc(db, 'admins/' + ADMIN), { email: ADMIN_CORREO });
    await setDoc(doc(db, 'members/' + FAMILIA), { nota: 'tio' });
    await setDoc(doc(db, 'monthlyOverrides/2026-01'), { winner: 'p-libre' });
    await setDoc(doc(db, 'players/p-vinculado/statEntries/e1'), { won: 1 });
    await setDoc(doc(db, 'guestSpaces/' + INVITADO), { creado: 'hoy' });
    await setDoc(doc(db, 'guestSpaces/' + INVITADO + '/players/x'), {
      fullName: 'Jugador del invitado',
    });
  });
}

beforeEach(async () => {
  await sembrar(entorno);
  await sembrar(entornoPaso2);
});

// --- el agujero que se cierra --------------------------------------

describe('players: lectura', () => {
  test('sin cuenta no se puede leer un jugador', async () => {
    const db = sinCuenta().firestore();
    await assertFails(getDoc(doc(db, 'players/p-vinculado')));
  });

  test('sin cuenta no se puede listar la coleccion entera', async () => {
    const db = sinCuenta().firestore();
    await assertFails(getDocs(collection(db, 'players')));
  });

  test('a mitad del registro (sesion anonima) si se puede listar', async () => {
    const db = anonima('uid-registrandose').firestore();
    const lista = await assertSucceeds(getDocs(collection(db, 'players')));
    assert.equal(lista.size, 4, 'el que se registra tiene que ver a todos, '
      + 'incluidos los viejos sin campo authUid');
  });

  test('la familia la lee', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertSucceeds(getDocs(collection(db, 'players')));
  });

  test('el admin la lee', async () => {
    const db = conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(getDocs(collection(db, 'players')));
  });
});

// --- que nada de lo que ya funcionaba se haya roto ------------------

describe('players: escritura (no cambia nada)', () => {
  test('la familia se vincula a un jugador libre', async () => {
    const db = conCorreo(OTRO_FAMILIA, 'primo@example.com').firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'players/p-libre'), { authUid: OTRO_FAMILIA }),
    );
  });

  test('la familia se vincula a un jugador viejo sin el campo', async () => {
    const db = conCorreo(OTRO_FAMILIA, 'primo@example.com').firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'players/p-viejo'), { authUid: OTRO_FAMILIA }),
    );
  });

  test('nadie se roba el jugador de otro', async () => {
    const db = conCorreo(OTRO_FAMILIA, 'primo@example.com').firestore();
    await assertFails(
      updateDoc(doc(db, 'players/p-vinculado'), { authUid: OTRO_FAMILIA }),
    );
  });

  test('cada quien cambia su propia foto y su nombre', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertSucceeds(
      updateDoc(doc(db, 'players/p-vinculado'), { shortName: 'Andycito' }),
    );
  });

  test('una sesion anonima no crea jugadores en la liga familiar', async () => {
    const db = anonima(INVITADO).firestore();
    await assertFails(
      setDoc(doc(db, 'players/nuevo'), { fullName: 'Colado', authUid: INVITADO }),
    );
  });

  test('solo el admin borra', async () => {
    const familia = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(deleteDoc(doc(familia, 'players/p-libre')));
    const admin = conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(deleteDoc(doc(admin, 'players/p-libre')));
  });
});

describe('el resto de las colecciones sigue cerrado', () => {
  for (const ruta of ['games/g1', 'rules/r1', 'admins/' + ADMIN,
    'members/' + FAMILIA, 'monthlyOverrides/2026-01']) {
    test('sin cuenta no se lee ' + ruta, async () => {
      const db = sinCuenta().firestore();
      await assertFails(getDoc(doc(db, ruta)));
    });
  }

  test('la familia lee partidas y reglas', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertSucceeds(getDoc(doc(db, 'games/g1')));
    await assertSucceeds(getDoc(doc(db, 'rules/r1')));
  });

  test('la familia escribe partidas', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertSucceeds(setDoc(doc(db, 'games/g2'), { fecha: 'manana' }));
  });

  test('un anonimo no ve las partidas ni las reglas de la familia', async () => {
    const db = anonima(INVITADO).firestore();
    await assertFails(getDoc(doc(db, 'games/g1')));
    await assertFails(getDoc(doc(db, 'rules/r1')));
  });

  test('solo el admin escribe las reglas', async () => {
    const familia = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(setDoc(doc(familia, 'rules/r2'), { texto: 'nueva' }));
    const admin = conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(setDoc(doc(admin, 'rules/r2'), { texto: 'nueva' }));
  });
});

describe('el espacio del invitado sigue siendo suyo', () => {
  test('el dueno entra', async () => {
    const db = anonima(INVITADO).firestore();
    await assertSucceeds(getDoc(doc(db, 'guestSpaces/' + INVITADO)));
    await assertSucceeds(
      getDoc(doc(db, 'guestSpaces/' + INVITADO + '/players/x')),
    );
  });

  test('otro invitado no entra', async () => {
    const db = anonima(OTRO_INVITADO).firestore();
    await assertFails(getDoc(doc(db, 'guestSpaces/' + INVITADO)));
    await assertFails(
      getDoc(doc(db, 'guestSpaces/' + INVITADO + '/players/x')),
    );
  });

  test('sin cuenta tampoco', async () => {
    const db = sinCuenta().firestore();
    await assertFails(getDoc(doc(db, 'guestSpaces/' + INVITADO)));
  });
});

// --- la lista de miembros se llena sola (ya en firestore.rules) ------

describe('members: apuntarse uno mismo', () => {
  test('con un jugador que apunta a tu cuenta, si', async () => {
    const db = conCorreo(OTRO_FAMILIA, 'maria@example.com').firestore();
    await assertSucceeds(
      setDoc(doc(db, 'members/' + OTRO_FAMILIA), {
        desde: new Date(),
        playerId: 'p-vinculado-sin-apuntar',
        nota: 'Maria de los Angeles Fernandez',
      }),
    );
  });

  test('reescribir el propio documento ya existente, no: solo se crea '
    + 'una vez y despues manda el admin', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(
      setDoc(doc(db, 'members/' + FAMILIA), {
        desde: new Date(),
        playerId: 'p-vinculado',
      }),
    );
  });

  test('sin jugador vinculado, no', async () => {
    const db = conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(
      setDoc(doc(db, 'members/uid-colado'), {
        desde: new Date(),
        playerId: 'p-libre',
      }),
    );
  });

  test('senalando el jugador de otro, no', async () => {
    const db = conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(
      setDoc(doc(db, 'members/uid-colado'), {
        desde: new Date(),
        playerId: 'p-vinculado',
      }),
    );
  });

  test('apuntar a otra persona, no', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(
      setDoc(doc(db, 'members/uid-ajeno'), {
        desde: new Date(),
        playerId: 'p-vinculado',
      }),
    );
  });

  test('una sesion anonima no se apunta', async () => {
    const db = anonima(INVITADO).firestore();
    await assertFails(
      setDoc(doc(db, 'members/' + INVITADO), {
        desde: new Date(),
        playerId: 'p-libre',
      }),
    );
  });

  test('sin el campo playerId, no', async () => {
    const db = conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(
      setDoc(doc(db, 'members/' + FAMILIA), { desde: new Date() }),
    );
  });

  test('el admin sigue mandando sobre la lista entera', async () => {
    const db = conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(
      setDoc(doc(db, 'members/uid-quien-sea'), { desde: new Date() }),
    );
    await assertSucceeds(deleteDoc(doc(db, 'members/' + FAMILIA)));
  });
});

// --- PASO 2: cuando la lista mande (todavia sin desplegar) ----------

describe('paso 2: la lista decide quien es de la familia', () => {
  const p2conCorreo = (uid, email) =>
    entornoPaso2.authenticatedContext(uid, {
      email,
      email_verified: true,
      firebase: { sign_in_provider: 'password' },
    });
  const p2anonima = (uid) =>
    entornoPaso2.authenticatedContext(uid, {
      firebase: { sign_in_provider: 'anonymous' },
    });

  test('un correo cualquiera ya NO ve las partidas', async () => {
    const db = p2conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(getDoc(doc(db, 'games/g1')));
    await assertFails(getDoc(doc(db, 'rules/r1')));
  });

  test('un correo cualquiera ya NO escribe partidas', async () => {
    const db = p2conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(setDoc(doc(db, 'games/g9'), { fecha: 'hoy' }));
  });

  test('quien esta en la lista entra igual que siempre', async () => {
    const db = p2conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertSucceeds(getDoc(doc(db, 'games/g1')));
    await assertSucceeds(getDoc(doc(db, 'rules/r1')));
    await assertSucceeds(setDoc(doc(db, 'games/g9'), { fecha: 'hoy' }));
  });

  test('el admin entra aunque no este en la lista', async () => {
    const db = p2conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(setDoc(doc(db, 'rules/r3'), { texto: 'otra' }));
  });

  test('crear un jugador nuevo pasa a ser cosa del admin', async () => {
    const colado = p2conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(
      setDoc(doc(colado, 'players/inventado'), {
        fullName: 'Colado',
        authUid: 'uid-colado',
      }),
    );
    const familia = p2conCorreo(FAMILIA, FAMILIA_CORREO).firestore();
    await assertFails(
      setDoc(doc(familia, 'players/inventado2'), {
        fullName: 'Otro',
        authUid: FAMILIA,
      }),
    );
    const admin = p2conCorreo(ADMIN, ADMIN_CORREO).firestore();
    await assertSucceeds(
      setDoc(doc(admin, 'players/nuevo-primo'), {
        fullName: 'Primo Luis',
        active: true,
        authUid: null,
      }),
    );
  });

  test('la puerta de entrada sigue abierta: vincularse a un nombre que '
    + 'un admin dejo libre', async () => {
    const nuevo = p2conCorreo('uid-nuevo', 'nuevo@example.com');
    const db = nuevo.firestore();
    // Todavia no esta en /members, asi que no es "familia"...
    await assertFails(getDoc(doc(db, 'games/g1')));
    // ...pero puede leer la lista y vincularse a su nombre,
    await assertSucceeds(getDocs(collection(db, 'players')));
    await assertSucceeds(
      updateDoc(doc(db, 'players/p-libre'), { authUid: 'uid-nuevo' }),
    );
    // apuntarse solo,
    await assertSucceeds(
      setDoc(doc(db, 'members/uid-nuevo'), {
        desde: new Date(),
        playerId: 'p-libre',
      }),
    );
    // y a partir de ahi ya es de la familia.
    await assertSucceeds(getDoc(doc(db, 'games/g1')));
  });

  test('un desconocido no puede entrar si no hay nombres libres', async () => {
    await entornoPaso2.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await deleteDoc(doc(db, 'players/p-libre'));
      await deleteDoc(doc(db, 'players/p-viejo'));
    });
    const db = p2conCorreo('uid-colado', 'colado@example.com').firestore();
    await assertFails(
      updateDoc(doc(db, 'players/p-vinculado'), { authUid: 'uid-colado' }),
    );
    await assertFails(
      setDoc(doc(db, 'members/uid-colado'), {
        desde: new Date(),
        playerId: 'p-vinculado',
      }),
    );
    await assertFails(getDoc(doc(db, 'games/g1')));
  });

  test('el invitado sigue en su espacio y fuera de la liga', async () => {
    const db = p2anonima(INVITADO).firestore();
    await assertSucceeds(getDoc(doc(db, 'guestSpaces/' + INVITADO)));
    await assertFails(getDoc(doc(db, 'games/g1')));
  });

  test('sin cuenta, nada', async () => {
    const db = entornoPaso2.unauthenticatedContext().firestore();
    await assertFails(getDocs(collection(db, 'players')));
    await assertFails(getDoc(doc(db, 'games/g1')));
  });
});
