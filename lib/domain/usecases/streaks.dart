import '../entities/player_stat_entry.dart';

/// Las ganadas/perdidas de cada jugador, ordenadas de más nueva a más
/// vieja. Se arma una sola vez y se consulta muchas (una por jugador),
/// en vez de recorrer y ordenar la historia completa de la liga para
/// cada jugador por separado: con ~2.900 entradas y 16 jugadores eso
/// eran ~46.000 recorridos más 16 ordenamientos cada vez que se
/// redibujaba Inicio.
///
/// Mantiene exactamente el mismo criterio de antes: más reciente
/// primero, mirando solo `createdAt`.
class StatEntryIndex {
  final Map<String, List<PlayerStatEntry>> _byPlayer;

  StatEntryIndex._(this._byPlayer);

  factory StatEntryIndex(List<PlayerStatEntry> entries) {
    final byPlayer = <String, List<PlayerStatEntry>>{};
    for (final e in entries) {
      (byPlayer[e.playerId] ??= <PlayerStatEntry>[]).add(e);
    }
    for (final list in byPlayer.values) {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return StatEntryIndex._(byPlayer);
  }

  /// De más nueva a más vieja. Lista vacía si el jugador no tiene nada
  /// registrado todavía.
  List<PlayerStatEntry> forPlayer(String playerId) =>
      _byPlayer[playerId] ?? const <PlayerStatEntry>[];

  /// La más reciente de todas, o null si no tiene ninguna.
  PlayerStatEntry? mostRecent(String playerId) {
    final list = forPlayer(playerId);
    return list.isEmpty ? null : list.first;
  }

  /// Racha de victorias seguidas: cuenta las ganadas más recientes hasta
  /// la primera perdida.
  int currentWinStreak(String playerId) {
    var streak = 0;
    for (final e in forPlayer(playerId)) {
      if (!e.isWin) break;
      streak++;
    }
    return streak;
  }

  /// Racha de perdidas seguidas (lo que en las mesas de dominó
  /// dominicanas se conoce como "una lisa"): igual que la racha de
  /// ganadas, pero al revés.
  int currentLossStreak(String playerId) {
    var streak = 0;
    for (final e in forPlayer(playerId)) {
      if (e.isWin) break;
      streak++;
    }
    return streak;
  }

  /// Total de ganadas de toda la historia de ese jugador.
  int totalWins(String playerId) {
    var wins = 0;
    for (final e in forPlayer(playerId)) {
      if (e.isWin) wins++;
    }
    return wins;
  }
}
