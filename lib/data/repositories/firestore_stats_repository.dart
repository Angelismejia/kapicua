import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/utils/shared_latest_stream.dart';
import '../../domain/entities/guest_session.dart';
import '../../domain/entities/player_stat_entry.dart';
import '../../domain/repositories/stats_repository.dart';
import '../models/player_stat_entry_dto.dart';
import 'firestore_collections.dart';

class FirestoreStatsRepository implements StatsRepository {
  final FirebaseFirestore _db;
  final FirestoreCollections _collections;

  FirestoreStatsRepository(FirebaseFirestore db, GuestSession session)
    : _db = db,
      _collections = FirestoreCollections(db, session);

  @override
  Stream<List<PlayerStatEntry>> watchPlayerStatEntries(String playerId) {
    return _collections
        .statEntries(playerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => PlayerStatEntryDto.fromMap(d.id, playerId, d.data()))
              .toList(),
        );
  }

  /// Qué espacio se está leyendo. Si cambia (el invitado se registra, o
  /// se cierra sesión), lo que hubiera en caché es de otra persona y no
  /// se puede reutilizar: se arranca de cero.
  String get _scopeKey {
    final session = _collections.session;
    return session.isGuest ? 'guest:${session.guestUid}' : 'family';
  }

  SharedLatestStream<List<PlayerStatEntry>>? _allEntries;
  String? _allEntriesScope;

  /// La historia completa de la liga. La piden Inicio, Estadísticas y
  /// Certificados, y las tres recibían su propia copia; ahora comparten
  /// una sola lectura y un solo recorrido. Las tres necesitan la
  /// historia entera de verdad: Certificados saca de aquí la lista de
  /// meses con certificado y Estadísticas el selector de meses, así que
  /// esto no se puede recortar por fecha.
  @override
  Stream<List<PlayerStatEntry>> watchAllStatEntries() {
    final scope = _scopeKey;
    if (_allEntries == null || _allEntriesScope != scope) {
      _allEntriesScope = scope;
      _allEntries = SharedLatestStream(_createAllStatEntries);
    }
    return _allEntries!.subscribe();
  }

  SharedLatestStream<List<PlayerStatEntry>>? _recentEntries;
  String? _recentScope;
  DateTime? _recentSince;

  @override
  Stream<List<PlayerStatEntry>> watchRecentStatEntries(DateTime desde) {
    final scope = _scopeKey;
    if (_recentEntries == null ||
        _recentScope != scope ||
        _recentSince != desde) {
      _recentScope = scope;
      _recentSince = desde;
      _recentEntries = SharedLatestStream(
        () => _createRecentStatEntries(desde),
      );
    }
    return _recentEntries!.subscribe();
  }

  Stream<List<PlayerStatEntry>> _createRecentStatEntries(
    DateTime desde,
  ) async* {
    // El invitado tiene cuatro cosas contadas: no vale la pena
    // recortarle nada, y así se reusa un camino ya probado.
    if (_collections.session.isGuest) {
      yield* _watchGuestStatEntries();
      return;
    }
    try {
      yield* _db
          .collectionGroup('statEntries')
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(desde))
          .snapshots()
          .map(_mapearEntradas);
    } catch (_) {
      // Red de seguridad: esta consulta necesita el índice de grupo
      // sobre createdAt. Si faltara, se vuelve a la historia completa
      // en vez de dejar Inicio sin datos.
      yield* _createAllStatEntries();
    }
  }

  List<PlayerStatEntry> _mapearEntradas(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    return snap.docs
        // La consulta "collection group" busca en TODA la base, así que
        // también trae lo de los espacios de invitados — eso no es
        // parte de la liga de la familia.
        .where((d) => !d.reference.path.startsWith('guestSpaces/'))
        .map((d) {
          final playerId = d.reference.parent.parent!.id;
          return PlayerStatEntryDto.fromMap(d.id, playerId, d.data());
        })
        .toList();
  }

  @override
  Future<int> countPlayerWins(String playerId) async {
    final snap = await _collections
        .statEntries(playerId)
        .where('isWin', isEqualTo: true)
        .count()
        .get();
    return snap.count ?? 0;
  }

  Stream<List<PlayerStatEntry>> _createAllStatEntries() {
    if (_collections.session.isGuest) return _watchGuestStatEntries();
    return _db.collectionGroup('statEntries').snapshots().map(_mapearEntradas);
  }

  /// Un invitado no puede usar la consulta "collection group" (esa trae
  /// las ganadas/perdidas de toda la familia y de todos los demás
  /// invitados: lento, y además son datos que no le tocan ver). En su
  /// lugar escucha la subcolección de cada uno de sus propios jugadores
  /// y las junta en una sola lista. Siempre entrega algo (aunque sea una
  /// lista vacía) apenas carga, para que Inicio no se quede esperando
  /// cuando el invitado todavía no tiene jugadores.
  Stream<List<PlayerStatEntry>> _watchGuestStatEntries() {
    final entriesByPlayer = <String, List<PlayerStatEntry>>{};
    final entrySubs = <String, StreamSubscription<List<PlayerStatEntry>>>{};
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? playersSub;
    late final StreamController<List<PlayerStatEntry>> controller;

    void emit() {
      // Solo cuando ya respondieron todos los jugadores, para no mostrar
      // por un instante estadísticas a medias.
      if (entriesByPlayer.length != entrySubs.length) return;
      controller.add([for (final list in entriesByPlayer.values) ...list]);
    }

    controller = StreamController<List<PlayerStatEntry>>(
      onListen: () {
        playersSub = _collections.players.snapshots().listen((snap) {
          final ids = snap.docs.map((d) => d.id).toSet();
          for (final id in entrySubs.keys.toList()) {
            if (ids.contains(id)) continue;
            entrySubs.remove(id)!.cancel();
            entriesByPlayer.remove(id);
          }
          for (final id in ids) {
            entrySubs.putIfAbsent(
              id,
              () => watchPlayerStatEntries(id).listen((entries) {
                entriesByPlayer[id] = entries;
                emit();
              }, onError: controller.addError),
            );
          }
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await playersSub?.cancel();
        for (final sub in entrySubs.values) {
          await sub.cancel();
        }
        entrySubs.clear();
        entriesByPlayer.clear();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> addPlayerStatEntry(String playerId, bool isWin) async {
    await _collections
        .statEntries(playerId)
        .add({'isWin': isWin, 'createdAt': Timestamp.fromDate(DateTime.now())});
  }

  @override
  Future<void> addPlayerStatEntries(
    String playerId,
    bool isWin,
    int count, {
    DateTime? date,
  }) async {
    final batch = _db.batch();
    final timestamp = Timestamp.fromDate(date ?? DateTime.now());
    final collection = _collections.statEntries(playerId);
    for (var i = 0; i < count; i++) {
      batch.set(collection.doc(), {'isWin': isWin, 'createdAt': timestamp});
    }
    await batch.commit();
  }

  @override
  Future<void> deletePlayerStatEntry(String playerId, String entryId) async {
    await _collections.statEntries(playerId).doc(entryId).delete();
  }

  @override
  Future<void> deletePlayerStatEntries(
    String playerId,
    List<String> entryIds,
  ) async {
    final batch = _db.batch();
    final collection = _collections.statEntries(playerId);
    for (final id in entryIds) {
      batch.delete(collection.doc(id));
    }
    await batch.commit();
  }

  @override
  Future<void> updatePlayerStatEntryDate(
    String playerId,
    String entryId,
    DateTime newDate,
  ) async {
    await _collections
        .statEntries(playerId)
        .doc(entryId)
        .update({'createdAt': Timestamp.fromDate(newDate)});
  }
}
