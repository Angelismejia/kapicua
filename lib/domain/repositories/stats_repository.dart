import '../entities/player_stat_entry.dart';

abstract class StatsRepository {
  Stream<List<PlayerStatEntry>> watchPlayerStatEntries(String playerId);

  Stream<List<PlayerStatEntry>> watchAllStatEntries();

  /// Solo lo registrado a partir de [desde]. Lo usa Inicio, que con el
  /// mes corriente y el anterior tiene de sobra: traerse la historia
  /// entera son miles de lecturas en cada entrada, y el plan gratis de
  /// Firestore da 50.000 al día entre todos.
  Stream<List<PlayerStatEntry>> watchRecentStatEntries(DateTime desde);

  /// Cuántas ganadas lleva un jugador en toda su historia. Se pregunta
  /// el número en vez de traerse los documentos y contarlos: una sola
  /// consulta en vez de miles de lecturas. Hace falta porque hay un
  /// aviso que habla de las ganadas de toda la vida, y con una ventana
  /// de dos meses ese número saldría mal.
  Future<int> countPlayerWins(String playerId);

  Future<void> addPlayerStatEntry(String playerId, bool isWin);

  /// Agrega varias ganadas/perdidas de una vez. Si se pasa [date], se
  /// guardan con esa fecha en vez de la fecha de hoy.
  Future<void> addPlayerStatEntries(
    String playerId,
    bool isWin,
    int count, {
    DateTime? date,
  });

  Future<void> deletePlayerStatEntry(String playerId, String entryId);

  /// Borra varias ganadas/perdidas de una vez (seleccionadas a mano).
  Future<void> deletePlayerStatEntries(String playerId, List<String> entryIds);

  /// Corrige la fecha de una ganada/perdida ya registrada.
  Future<void> updatePlayerStatEntryDate(
    String playerId,
    String entryId,
    DateTime newDate,
  );
}
