// Pruebas de firestore.rules.fase2 — el registro /autorizados, los
// administradores por UID y las invitaciones individuales.
//
//   cd test_rules && npm ci && npm test
//
// Nunca tocan produccion: emulador vacio, proyecto "kapicua-fase2",
// nombres inventados, y todo se borra al terminar.

import { test, before, after, beforeEach, describe } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment, assertSucceeds, assertFails,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, setDoc, deleteDoc, updateDoc, addDoc,
  collection, collectionGroup, getDocs, Timestamp, writeBatch,
} from 'firebase/firestore';

let e;

// --- quienes juegan ------------------------------------------------

const DUENA      = 'uid-duena';        // superadministradora (la consola la creo)
const ADMIN      = 'uid-admin';        // admin nombrado por la dueña
const FAMILIA    = 'uid-familia';      // familiar de siempre, correo SIN verificar
const OTRA       = 'uid-otra';         // otra familiar
const REVOCADO   = 'uid-revocado';     // estaba dentro, se le quito el acceso
const DESCONOCIDO= 'uid-desconocido';  // se registro con un correo cualquiera
const EXADMIN    = 'uid-exadmin';      // tiene el correo de la vieja lista
const INVITADO   = 'uid-invitado';     // anonimo
const OTRO_INV   = 'uid-otro-invitado';
const NUEVA      = 'uid-nueva';        // la que va a entrar por invitacion

const anonima = (uid) =>
  e.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } });

const conCorreo = (uid, email, verificado = true) =>
  e.authenticatedContext(uid, {
    email, email_verified: verificado,
    firebase: { sign_in_provider: 'password' },
  });

const sinCuenta = () => e.unauthenticatedContext();

const enUnaHora = () => Timestamp.fromDate(new Date(Date.now() + 3600e3));
const haceUnaHora = () => Timestamp.fromDate(new Date(Date.now() - 3600e3));

before(async () => {
  e = await initializeTestEnvironment({
    projectId: 'kapicua-fase2',
    firestore: {
      // La ruta se puede cambiar con REGLAS_FASE2 para comprobar que
      // estas pruebas de verdad fallan si las reglas se debilitan.
      rules: readFileSync(
        process.env.REGLAS_FASE2 || '../firestore.rules.fase2', 'utf8'),
      host: '127.0.0.1', port: 8099,
    },
  });
});

after(async () => { await e?.cleanup(); });

beforeEach(async () => {
  await e.clearFirestore();
  await e.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    // Raiz de confianza, puesta a mano desde la consola.
    await setDoc(doc(db, `superadmins/${DUENA}`), { desde: Timestamp.now() });
    await setDoc(doc(db, `admins/${ADMIN}`), { desde: Timestamp.now() });

    // La liga de siempre.
    await setDoc(doc(db, 'players/p-ana'), {
      fullName: 'Ana Perez', shortName: 'Ana', active: true,
      authUid: FAMILIA, photoBase64: 'foto',
    });
    await setDoc(doc(db, 'players/p-nestor'), {
      fullName: 'Nestor Perez', shortName: 'Nestor', active: true,
      authUid: OTRA,
    });
    await setDoc(doc(db, 'players/p-libre'), {
      fullName: 'Marta Ruiz', shortName: 'Marta', active: true,
    });
    await setDoc(doc(db, 'players/p-libre2'), {
      fullName: 'Bruno Lopez', shortName: 'Bruno', active: true,
    });
    await setDoc(doc(db, 'players/p-ana/statEntries/e1'),
      { won: true, createdAt: Timestamp.now() });
    await setDoc(doc(db, 'games/g1'), { fecha: Timestamp.now() });
    await setDoc(doc(db, 'games/g1/rounds/r1'), { puntos: 100 });
    await setDoc(doc(db, 'rules/regla1'), { texto: 'Se juega a 200' });
    await setDoc(doc(db, 'monthlyOverrides/2026-11'), { playerId: 'p-ana' });
    await setDoc(doc(db, 'members/' + FAMILIA), { desde: Timestamp.now() });

    // Quien esta autorizado.
    await setDoc(doc(db, `autorizados/${FAMILIA}`), { ficha: 'p-ana' });
    await setDoc(doc(db, `autorizados/${OTRA}`), { ficha: 'p-nestor' });
    await setDoc(doc(db, `autorizados/${REVOCADO}`), { ficha: 'p-ex' });
    await setDoc(doc(db, `revocations/${REVOCADO}`), { cuando: Timestamp.now() });

    // El espacio propio de dos invitados.
    await setDoc(doc(db, `guestSpaces/${INVITADO}/players/gp1`),
      { fullName: 'Primo Luis', active: true });
    await setDoc(doc(db, `guestSpaces/${INVITADO}/players/gp1/statEntries/ge1`),
      { won: false, createdAt: Timestamp.now() });
    await setDoc(doc(db, `guestSpaces/${OTRO_INV}/players/gp9`),
      { fullName: 'Otro', active: true });
  });
});

// Atajos de sesion
const dbDuena   = () => conCorreo(DUENA, 'duena@example.com').firestore();
const dbAdmin   = () => conCorreo(ADMIN, 'admin@example.com').firestore();
// Correo SIN verificar a proposito: asi esta la familia de siempre.
const dbFamilia = () => conCorreo(FAMILIA, 'ana@example.com', false).firestore();
const dbOtra    = () => conCorreo(OTRA, 'nestor@example.com', false).firestore();
const dbRevocado= () => conCorreo(REVOCADO, 'ex@example.com').firestore();
const dbDescono = () => conCorreo(DESCONOCIDO, 'cualquiera@example.com').firestore();
const dbExAdmin = () => conCorreo(EXADMIN, 'angelismejia06@gmail.com').firestore();
const dbNueva   = () => conCorreo(NUEVA, 'nueva@example.com').firestore();
const dbNuevaSinVerificar = () => conCorreo(NUEVA, 'nueva@example.com', false).firestore();
const dbInvitado= () => anonima(INVITADO).firestore();

async function crearInvitacion(codigo, ficha, opciones = {}) {
  await e.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `invitations/${codigo}`), {
      ficha, nombre: 'Marta Ruiz', expira: enUnaHora(),
      usos: 0, usosMax: 1, revocada: false,
      reclamadaPor: null, creadaPor: ADMIN, ...opciones,
    });
  });
}

// ====================================================================
describe('1. La raiz de confianza no se puede tocar', () => {
  test('nadie crea un superadmin, ni siquiera un admin', async () => {
    await assertFails(setDoc(doc(dbAdmin(), 'superadmins/uid-colado'), { x: 1 }));
    await assertFails(setDoc(doc(dbDescono(), 'superadmins/' + DESCONOCIDO), { x: 1 }));
  });

  test('ni la propia superadministradora puede crear otra', async () => {
    await assertFails(setDoc(doc(dbDuena(), 'superadmins/uid-otra'), { x: 1 }));
  });

  test('tampoco se puede borrar la que hay', async () => {
    await assertFails(deleteDoc(doc(dbAdmin(), `superadmins/${DUENA}`)));
    await assertFails(deleteDoc(doc(dbDuena(), `superadmins/${DUENA}`)));
  });

  test('nadie puede listar quienes son superadministradores', async () => {
    await assertFails(getDocs(collection(dbAdmin(), 'superadmins')));
    await assertFails(getDocs(collection(dbDuena(), 'superadmins')));
  });

  test('cada quien si puede comprobar si lo es', async () => {
    await assertSucceeds(getDoc(doc(dbDuena(), `superadmins/${DUENA}`)));
    await assertSucceeds(getDoc(doc(dbDescono(), `superadmins/${DESCONOCIDO}`)));
  });
});

// ====================================================================
describe('2. Administradores por UID, no por correo', () => {
  test('el correo de la lista vieja ya no da ningun permiso', async () => {
    await assertFails(setDoc(doc(dbExAdmin(), 'players/p-nuevo'), { fullName: 'X' }));
    await assertFails(setDoc(doc(dbExAdmin(), 'admins/uid-colado'), { x: 1 }));
    await assertFails(getDocs(collection(dbExAdmin(), 'players')));
  });

  test('solo la superadministradora nombra administradores', async () => {
    await assertSucceeds(setDoc(doc(dbDuena(), 'admins/uid-nuevo-admin'), { desde: Timestamp.now() }));
  });

  test('un admin no puede nombrar a otro admin', async () => {
    await assertFails(setDoc(doc(dbAdmin(), 'admins/uid-colado'), { desde: Timestamp.now() }));
  });

  test('un admin no puede quitarse la revocacion a si mismo', async () => {
    await assertFails(deleteDoc(doc(dbRevocado(), `revocations/${REVOCADO}`)));
  });

  test('un admin revocado pierde los permisos', async () => {
    await e.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), `admins/${REVOCADO}`), { desde: Timestamp.now() });
    });
    await assertFails(setDoc(doc(dbRevocado(), 'players/p-nuevo'), { fullName: 'X' }));
  });

  test('la superadministradora manda sin necesitar documento en admins', async () => {
    await assertSucceeds(setDoc(doc(dbDuena(), 'players/p-nuevo'), { fullName: 'X', active: true }));
  });
});

// ====================================================================
describe('3. Nadie se autoriza solo', () => {
  test('un desconocido no puede meterse en la lista', async () => {
    await assertFails(setDoc(doc(dbDescono(), `autorizados/${DESCONOCIDO}`),
      { ficha: 'p-libre', invitacion: 'inventada', desde: Timestamp.now() }));
  });

  test('un desconocido no ve nada de la liga', async () => {
    await assertFails(getDocs(collection(dbDescono(), 'players')));
    await assertFails(getDoc(doc(dbDescono(), 'players/p-ana')));
    await assertFails(getDoc(doc(dbDescono(), 'games/g1')));
    await assertFails(getDoc(doc(dbDescono(), 'rules/regla1')));
    await assertFails(getDocs(collectionGroup(dbDescono(), 'statEntries')));
  });

  test('un desconocido tampoco puede escribir', async () => {
    await assertFails(setDoc(doc(dbDescono(), 'games/g2'), { fecha: Timestamp.now() }));
    await assertFails(updateDoc(doc(dbDescono(), 'players/p-ana'), { fullName: 'Robado' }));
  });

  test('un admin si puede autorizar a quien quiera', async () => {
    await assertSucceeds(setDoc(doc(dbAdmin(), `autorizados/${NUEVA}`),
      { ficha: 'p-libre', desde: Timestamp.now() }));
  });

  test('nadie puede listar la lista de autorizados salvo un admin', async () => {
    await assertFails(getDocs(collection(dbFamilia(), 'autorizados')));
    await assertSucceeds(getDocs(collection(dbAdmin(), 'autorizados')));
  });

  test('una cuenta revocada queda fuera aunque siga en la lista', async () => {
    await assertFails(getDocs(collection(dbRevocado(), 'players')));
    await assertFails(getDoc(doc(dbRevocado(), 'games/g1')));
  });
});

// ====================================================================
describe('4. Invitaciones individuales', () => {
  test('solo un admin crea invitaciones', async () => {
    const buena = {
      ficha: 'p-libre', nombre: 'Marta Ruiz', expira: enUnaHora(),
      usos: 0, usosMax: 1, revocada: false, reclamadaPor: null, creadaPor: ADMIN,
    };
    await assertSucceeds(setDoc(doc(dbAdmin(), 'invitations/codigo-largo-aleatorio-1'), buena));
    await assertFails(setDoc(doc(dbFamilia(), 'invitations/codigo-x'),
      { ...buena, creadaPor: FAMILIA }));
    await assertFails(setDoc(doc(dbDescono(), 'invitations/codigo-y'),
      { ...buena, creadaPor: DESCONOCIDO }));
  });

  test('no se puede crear una invitacion de varios usos', async () => {
    await assertFails(setDoc(doc(dbAdmin(), 'invitations/codigo-multi'), {
      ficha: 'p-libre', nombre: 'Marta', expira: enUnaHora(),
      usos: 0, usosMax: 5, revocada: false, reclamadaPor: null, creadaPor: ADMIN,
    }));
  });

  test('no se puede crear una invitacion ya caducada', async () => {
    await assertFails(setDoc(doc(dbAdmin(), 'invitations/codigo-vieja'), {
      ficha: 'p-libre', nombre: 'Marta', expira: haceUnaHora(),
      usos: 0, usosMax: 1, revocada: false, reclamadaPor: null, creadaPor: ADMIN,
    }));
  });

  test('NADIE puede listar las invitaciones (hay que acertar el codigo)', async () => {
    await crearInvitacion('codigo-secreto-largo', 'p-libre');
    await assertFails(getDocs(collection(dbDescono(), 'invitations')));
    await assertFails(getDocs(collection(dbFamilia(), 'invitations')));
    await assertFails(getDocs(collection(sinCuenta().firestore(), 'invitations')));
    await assertSucceeds(getDocs(collection(dbAdmin(), 'invitations')));
  });

  test('con el codigo exacto si se puede leer', async () => {
    await crearInvitacion('codigo-secreto-largo', 'p-libre');
    await assertSucceeds(getDoc(doc(dbNueva(), 'invitations/codigo-secreto-largo')));
  });

  test('sin cuenta no se lee ni con el codigo', async () => {
    await crearInvitacion('codigo-secreto-largo', 'p-libre');
    await assertFails(getDoc(doc(sinCuenta().firestore(), 'invitations/codigo-secreto-largo')));
  });

  test('gastarla funciona una vez', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertSucceeds(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA }));
  });

  test('gastarla dos veces no', async () => {
    await crearInvitacion('codigo-1', 'p-libre', { usos: 1, reclamadaPor: NUEVA });
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 2, reclamadaPor: NUEVA }));
  });

  test('una caducada no se puede gastar', async () => {
    await crearInvitacion('codigo-1', 'p-libre', { expira: haceUnaHora() });
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA }));
  });

  test('una revocada no se puede gastar', async () => {
    await crearInvitacion('codigo-1', 'p-libre', { revocada: true });
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA }));
  });

  test('al gastarla no se puede cambiar a que ficha apunta', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA, ficha: 'p-ana' }));
  });

  test('ni alargarle la caducidad', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA, expira: enUnaHora() }));
  });

  test('no se puede poner el uid de otra persona', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: DESCONOCIDO }));
  });

  test('con el correo sin verificar no se puede gastar', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(updateDoc(doc(dbNuevaSinVerificar(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA }));
  });

  test('un admin puede revocarla', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertSucceeds(updateDoc(doc(dbAdmin(), 'invitations/codigo-1'), { revocada: true }));
  });

  test('quien la recibe no puede des-revocarla', async () => {
    await crearInvitacion('codigo-1', 'p-libre', { revocada: true });
    await assertFails(updateDoc(doc(dbNueva(), 'invitations/codigo-1'), { revocada: false }));
  });
});

// ====================================================================
describe('5. Vincular una ficha: invitacion individual, todo en un envio', () => {
  // Los tres pasos en un unico lote atomico, como hara la app:
  // gastar la invitacion, autorizar la cuenta y vincular la ficha.
  function loteEntrada(db, uid, codigo, ficha, cambios = {}) {
    const b = writeBatch(db);
    b.update(doc(db, `invitations/${codigo}`), { usos: 1, reclamadaPor: uid });
    b.set(doc(db, `autorizados/${uid}`), {
      ficha: cambios.autoriza || ficha, invitacion: codigo, desde: Timestamp.now(),
    });
    b.update(doc(db, `players/${cambios.vincula || ficha}`), { authUid: uid });
    return b.commit();
  }

  test('el camino completo, en un solo envio, funciona', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertSucceeds(loteEntrada(dbNueva(), NUEVA, 'codigo-1', 'p-libre'));
  });

  test('ATOMICO: hacerlo en dos pasos separados queda rechazado', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    // Paso 1 suelto: gastar la invitacion.
    await assertSucceeds(updateDoc(doc(dbNueva(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: NUEVA }));
    // Paso 2 suelto: ya no vale, porque la invitacion ya marca 1 uso.
    // Asi no puede quedar una invitacion gastada sin cuenta autorizada.
    await assertFails(setDoc(doc(dbNueva(), `autorizados/${NUEVA}`),
      { ficha: 'p-libre', invitacion: 'codigo-1', desde: Timestamp.now() }));
  });

  test('sin gastar la invitacion no se puede autorizar', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(setDoc(doc(dbNueva(), `autorizados/${NUEVA}`),
      { ficha: 'p-libre', invitacion: 'codigo-1', desde: Timestamp.now() }));
  });

  test('no se puede autorizar para una ficha distinta de la invitada', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(loteEntrada(dbNueva(), NUEVA, 'codigo-1', 'p-libre',
      { autoriza: 'p-libre2', vincula: 'p-libre2' }));
  });

  test('no se puede vincular una ficha distinta de la autorizada', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(loteEntrada(dbNueva(), NUEVA, 'codigo-1', 'p-libre',
      { vincula: 'p-libre2' }));
  });

  test('una invitacion para una ficha YA vinculada no sirve', async () => {
    await crearInvitacion('codigo-1', 'p-ana');
    await assertFails(loteEntrada(dbNueva(), NUEVA, 'codigo-1', 'p-ana'));
  });

  test('sin invitacion ninguna no se puede vincular', async () => {
    await assertFails(updateDoc(doc(dbNueva(), 'players/p-libre'), { authUid: NUEVA }));
  });

  test('REVOCADO: no vuelve a entrar con otra invitacion', async () => {
    // Un admin le quito el documento de autorizados y lo dejo revocado.
    await e.withSecurityRulesDisabled(async (ctx) => {
      await deleteDoc(doc(ctx.firestore(), `autorizados/${REVOCADO}`));
    });
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(loteEntrada(dbRevocado(), REVOCADO, 'codigo-1', 'p-libre'));
    // Ni siquiera puede gastar la invitacion por su cuenta.
    await assertFails(updateDoc(doc(dbRevocado(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: REVOCADO }));
  });

  test('DOS A LA VEZ: la segunda persona no se queda con la misma ficha', async () => {
    await crearInvitacion('codigo-a', 'p-libre');
    await crearInvitacion('codigo-b', 'p-libre');
    await assertSucceeds(loteEntrada(dbNueva(), NUEVA, 'codigo-a', 'p-libre'));
    await assertFails(loteEntrada(dbDescono(), DESCONOCIDO, 'codigo-b', 'p-libre'));
  });

  test('SIN DUPLICADOS: quien ya esta autorizado no se autoriza otra vez', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(loteEntrada(dbFamilia(), FAMILIA, 'codigo-1', 'p-libre'));
  });

  test('no se puede robar una ficha que ya tiene dueño', async () => {
    await assertFails(updateDoc(doc(dbNueva(), 'players/p-ana'), { authUid: NUEVA }));
    await assertFails(updateDoc(doc(dbOtra(), 'players/p-ana'), { authUid: OTRA }));
  });

  test('un miembro no puede cambiarse el authUid de su propia ficha', async () => {
    await assertFails(updateDoc(doc(dbFamilia(), 'players/p-ana'), { authUid: 'otro-uid' }));
  });

  test('un miembro no puede editar la ficha de otro', async () => {
    await assertFails(updateDoc(doc(dbFamilia(), 'players/p-nestor'), { fullName: 'Cambiado' }));
  });

  test('crear fichas es cosa del admin', async () => {
    await assertFails(setDoc(doc(dbFamilia(), 'players/p-x'), { fullName: 'X', active: true }));
    await assertSucceeds(setDoc(doc(dbAdmin(), 'players/p-x'), { fullName: 'X', active: true }));
  });

  test('borrar fichas tambien', async () => {
    await assertFails(deleteDoc(doc(dbFamilia(), 'players/p-libre')));
    await assertSucceeds(deleteDoc(doc(dbAdmin(), 'players/p-libre')));
  });
});

// ====================================================================
describe('6. La familia de siempre conserva TODO', () => {
  test('aunque su correo no este verificado', async () => {
    await assertSucceeds(getDocs(collection(dbFamilia(), 'players')));
    await assertSucceeds(getDoc(doc(dbFamilia(), 'players/p-ana')));
  });

  test('ve partidas y rondas, y puede apuntarlas', async () => {
    await assertSucceeds(getDoc(doc(dbFamilia(), 'games/g1')));
    await assertSucceeds(setDoc(doc(dbFamilia(), 'games/g2'), { fecha: Timestamp.now() }));
    await assertSucceeds(setDoc(doc(dbFamilia(), 'games/g1/rounds/r2'), { puntos: 50 }));
  });

  test('ve las reglas de la liga', async () => {
    await assertSucceeds(getDoc(doc(dbFamilia(), 'rules/regla1')));
  });

  test('ve el ganador declarado a mano', async () => {
    await assertSucceeds(getDoc(doc(dbFamilia(), 'monthlyOverrides/2026-11')));
  });

  test('la consulta de estadisticas de toda la liga sigue funcionando', async () => {
    await assertSucceeds(getDocs(collectionGroup(dbFamilia(), 'statEntries')));
    await assertSucceeds(getDocs(collection(dbFamilia(), 'players/p-ana/statEntries')));
  });

  test('puede cambiar su propia foto, nombre y apodo', async () => {
    await assertSucceeds(updateDoc(doc(dbFamilia(), 'players/p-ana'),
      { photoBase64: 'nueva', fullName: 'Ana Maria Perez', shortName: 'Anita' }));
  });

  test('ve la lista de miembros', async () => {
    await assertSucceeds(getDoc(doc(dbFamilia(), 'members/' + FAMILIA)));
  });

  test('el admin conserva todo lo suyo', async () => {
    await assertSucceeds(setDoc(doc(dbAdmin(), 'rules/regla2'), { texto: 'Nueva' }));
    await assertSucceeds(setDoc(doc(dbAdmin(), 'monthlyOverrides/2026-12'), { playerId: 'p-ana' }));
    await assertSucceeds(setDoc(doc(dbAdmin(), 'players/p-ana/statEntries/e2'),
      { won: false, createdAt: Timestamp.now() }));
  });
});

// ====================================================================
describe('7. Los invitados anonimos siguen igual', () => {
  test('crean y leen jugadores en su espacio', async () => {
    await assertSucceeds(setDoc(doc(dbInvitado(), `guestSpaces/${INVITADO}/players/gp2`),
      { fullName: 'Vecino', active: true }));
    await assertSucceeds(getDocs(collection(dbInvitado(), `guestSpaces/${INVITADO}/players`)));
  });

  test('apuntan partidas y rondas en su espacio', async () => {
    await assertSucceeds(setDoc(doc(dbInvitado(), `guestSpaces/${INVITADO}/games/gg1`),
      { fecha: Timestamp.now() }));
    await assertSucceeds(setDoc(doc(dbInvitado(), `guestSpaces/${INVITADO}/games/gg1/rounds/r1`),
      { puntos: 10 }));
  });

  test('guardan y leen sus propias ganadas y perdidas', async () => {
    await assertSucceeds(setDoc(
      doc(dbInvitado(), `guestSpaces/${INVITADO}/players/gp1/statEntries/ge2`),
      { won: true, createdAt: Timestamp.now() }));
    await assertSucceeds(getDocs(
      collection(dbInvitado(), `guestSpaces/${INVITADO}/players/gp1/statEntries`)));
  });

  test('borran lo suyo', async () => {
    await assertSucceeds(deleteDoc(doc(dbInvitado(), `guestSpaces/${INVITADO}/players/gp1`)));
  });

  test('no entran en el espacio de otro invitado', async () => {
    await assertFails(getDoc(doc(dbInvitado(), `guestSpaces/${OTRO_INV}/players/gp9`)));
    await assertFails(setDoc(doc(dbInvitado(), `guestSpaces/${OTRO_INV}/players/gpX`), { x: 1 }));
  });

  test('no tocan nada de la familia', async () => {
    await assertFails(getDocs(collection(dbInvitado(), 'players')));
    await assertFails(getDoc(doc(dbInvitado(), 'games/g1')));
    await assertFails(getDoc(doc(dbInvitado(), 'rules/regla1')));
    await assertFails(setDoc(doc(dbInvitado(), 'games/g9'), { x: 1 }));
    await assertFails(getDocs(collectionGroup(dbInvitado(), 'statEntries')));
  });

  test('un anonimo no puede autorizarse ni gastar invitaciones', async () => {
    await crearInvitacion('codigo-1', 'p-libre');
    await assertFails(updateDoc(doc(dbInvitado(), 'invitations/codigo-1'),
      { usos: 1, reclamadaPor: INVITADO }));
    await assertFails(setDoc(doc(dbInvitado(), `autorizados/${INVITADO}`),
      { ficha: 'p-libre', invitacion: 'codigo-1', desde: Timestamp.now() }));
  });
});

// ====================================================================
describe('8. La version de la app que ya tienen instalada', () => {
  test('el autorregistro viejo en /members queda denegado (la app lo recoge)', async () => {
    await assertFails(setDoc(doc(dbFamilia(), 'members/' + FAMILIA),
      { desde: Timestamp.now(), playerId: 'p-ana' }));
  });

  test('pero todo lo demas que hace la app vieja sigue permitido', async () => {
    const db = dbFamilia();
    // Lo que hace AuthGate al abrir: buscar su ficha por authUid.
    await assertSucceeds(getDocs(collection(db, 'players')));
    // Inicio, Estadisticas, Certificados.
    await assertSucceeds(getDocs(collectionGroup(db, 'statEntries')));
    await assertSucceeds(getDoc(doc(db, 'monthlyOverrides/2026-11')));
    // Liga y Reglas.
    await assertSucceeds(getDoc(doc(db, 'rules/regla1')));
    // Apuntar una partida.
    await assertSucceeds(setDoc(doc(db, 'games/g3'), { fecha: Timestamp.now() }));
    // Su perfil.
    await assertSucceeds(updateDoc(doc(db, 'players/p-ana'), { photoBase64: 'otra' }));
  });

  test('sin cuenta no se ve nada, como ya pasa hoy', async () => {
    const db = sinCuenta().firestore();
    await assertFails(getDocs(collection(db, 'players')));
    await assertFails(getDoc(doc(db, 'games/g1')));
    await assertFails(getDocs(collectionGroup(db, 'statEntries')));
  });
});
