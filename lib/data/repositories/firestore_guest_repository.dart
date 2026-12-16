import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/repositories/guest_repository.dart';

class FirestoreGuestRepository implements GuestRepository {
  final FirebaseFirestore _db;

  FirestoreGuestRepository(this._db);

  @override
  Future<bool> hasGuestProfile(String uid) async {
    final ref = _db.collection('guestSpaces').doc(uid);

    // Igual que la búsqueda de ficha familiar: esto bloquea la entrada
    // a la app, así que primero se mira lo que ya está guardado en el
    // disco. Un "no existe" local no se da por bueno (puede que nunca
    // se haya guardado aquí); solo se aprovecha el acierto.
    try {
      final local = await ref.get(const GetOptions(source: Source.cache));
      if (local.exists) return true;
    } on FirebaseException {
      // Sin copia local todavía.
    }

    final doc = await ref.get();
    return doc.exists;
  }

  @override
  Future<void> createGuestProfile(String uid) async {
    await _db.collection('guestSpaces').doc(uid).set({
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
  }
}
