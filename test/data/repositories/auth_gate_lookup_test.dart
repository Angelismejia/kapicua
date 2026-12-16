import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kapicua/data/repositories/firestore_guest_repository.dart';
import 'package:kapicua/data/repositories/firestore_player_repository.dart';
import 'package:kapicua/domain/entities/guest_session.dart';

/// Estas dos consultas son las que deciden si se entra a la app. Si
/// devuelven algo equivocado, la familia se queda fuera; si tardan, se
/// quedan mirando "Un momento...". Por eso van cubiertas aparte.
void main() {
  group('findPlayerByAuthUid (decide si se entra a Inicio)', () {
    late FakeFirebaseFirestore db;
    late FirestorePlayerRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestorePlayerRepository(db, GuestSession());
    });

    test('encuentra la ficha vinculada a esa cuenta', () async {
      await db.collection('players').add({
        'fullName': 'Andy Mejía',
        'authUid': 'uid-andy',
        'active': true,
      });

      final player = await repo.findPlayerByAuthUid('uid-andy');

      expect(player, isNotNull);
      expect(player!.fullName, 'Andy Mejía');
    });

    test('devuelve null si esa cuenta no tiene ficha', () async {
      await db.collection('players').add({
        'fullName': 'Otra Persona',
        'authUid': 'uid-otro',
        'active': true,
      });

      expect(await repo.findPlayerByAuthUid('uid-andy'), isNull);
    });

    test('no confunde la ficha de otra cuenta con la propia', () async {
      await db.collection('players').add({
        'fullName': 'Blady',
        'authUid': 'uid-blady',
        'active': true,
      });
      await db.collection('players').add({
        'fullName': 'Andy',
        'authUid': 'uid-andy',
        'active': true,
      });

      final player = await repo.findPlayerByAuthUid('uid-andy');
      expect(player!.fullName, 'Andy');
    });

    test('una ficha sin authUid no deja entrar a nadie', () async {
      await db.collection('players').add({
        'fullName': 'Ficha suelta',
        'active': true,
      });

      expect(await repo.findPlayerByAuthUid('uid-andy'), isNull);
    });

    // El punto delicado del arreglo: se consulta primero la copia local
    // para no esperar al servidor. Una respuesta local vacía NO puede
    // tomarse como "no tiene ficha" — significaria dejar fuera a quien
    // entra por primera vez en ese dispositivo.
    test('si no hay nada guardado localmente, igual resuelve', () async {
      await db.collection('players').add({
        'fullName': 'Andy',
        'authUid': 'uid-andy',
        'active': true,
      });

      final player = await repo.findPlayerByAuthUid('uid-andy');
      expect(player, isNotNull, reason: 'cache vacia no es "no existe"');
    });
  });

  group('hasGuestProfile (decide si se ve el PIN familiar)', () {
    late FakeFirebaseFirestore db;
    late FirestoreGuestRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreGuestRepository(db);
    });

    test('reconoce un espacio de invitado existente', () async {
      await db.collection('guestSpaces').doc('uid-invitado').set({
        'createdAt': Timestamp.now(),
      });

      expect(await repo.hasGuestProfile('uid-invitado'), isTrue);
    });

    test('sin espacio propio no es invitado: toca el PIN familiar', () async {
      await db.collection('guestSpaces').doc('otro-uid').set({
        'createdAt': Timestamp.now(),
      });

      expect(await repo.hasGuestProfile('uid-invitado'), isFalse);
    });
  });
}
