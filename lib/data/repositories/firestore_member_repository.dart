import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/repositories/member_repository.dart';

class FirestoreMemberRepository implements MemberRepository {
  final FirebaseFirestore _db;

  FirestoreMemberRepository(this._db);

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('members');

  @override
  Stream<Set<String>> watchMemberUids() {
    return _col.snapshots().map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  @override
  Future<Set<String>> fetchMemberUids() async {
    final snap = await _col.get();
    return snap.docs.map((d) => d.id).toSet();
  }

  @override
  Future<void> addMember(String uid, {String? nota}) async {
    // set y no add: el uid es la clave, así dar de alta dos veces a la
    // misma persona no crea dos filas.
    await _col.doc(uid).set({
      'desde': Timestamp.fromDate(DateTime.now()),
      if (nota != null && nota.trim().isNotEmpty) 'nota': nota.trim(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> removeMember(String uid) async {
    await _col.doc(uid).delete();
  }

  @override
  Future<bool> isMember(String uid) async {
    final doc = await _col.doc(uid).get();
    return doc.exists;
  }

  @override
  Future<String?> registerSelf({
    required String uid,
    required String playerId,
    String? nota,
  }) async {
    try {
      // set sin merge y con playerId dentro: las reglas solo dejan
      // crear el documento si ese jugador apunta de vuelta a este uid.
      await _col.doc(uid).set({
        'desde': Timestamp.fromDate(DateTime.now()),
        'playerId': playerId,
        if (nota != null && nota.trim().isNotEmpty) 'nota': nota.trim(),
      });
      return null;
    } on FirebaseException catch (e) {
      return e.code;
    } catch (e) {
      return e.toString();
    }
  }
}
