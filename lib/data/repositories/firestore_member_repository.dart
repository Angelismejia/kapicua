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
}
