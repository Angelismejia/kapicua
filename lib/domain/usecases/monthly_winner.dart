import '../entities/player.dart';
import '../entities/player_stat_entry.dart';

/// Para ser declarado ganador de un mes ya cerrado hace falta haber
/// jugado al menos esta cantidad de manos (ganadas + perdidas) ese mes
/// — si nadie llega, el título se lo lleva igual quien tenga mejor
/// porcentaje, como antes. Solo aplica a partir de que se agregó esta
/// regla, no a certificados de meses viejos puestos a mano.
const kMinGamesToWinMonth = 40;

bool _monthHasEnded(DateTime month) {
  final now = DateTime.now();
  if (now.year != month.year || now.month != month.month) return true;
  final lastDay = DateTime(now.year, now.month + 1, 0).day;
  return now.day >= lastDay;
}

/// A partir de qué día del mes empieza a exigirse lo de las 40 manos para
/// poder estar arriba en el orden (no solo al cerrar el mes) — así alguien
/// con muy pocas manos jugadas y una racha alta no aparenta ir ganando toda
/// la primera quincena sin haber jugado casi nada.
const kQualifyingCheckpointDay = 25;

bool _qualifyingCheckpointReached(DateTime month) {
  final now = DateTime.now();
  if (now.year != month.year || now.month != month.month) return true;
  return now.day >= kQualifyingCheckpointDay;
}

/// Quiénes sí pueden estar arriba en el orden dado lo que llevan jugado
/// este mes: a partir del día [kQualifyingCheckpointDay] (o si el mes ya
/// terminó), si alguien ya llegó a [kMinGamesToWinMonth] manos, los que no
/// llegaron quedan fuera de la posición de arriba aunque su porcentaje sea
/// mejor. Devuelve null si no hay que filtrar a nadie todavía (no ha
/// llegado el día 25, o nadie ha llegado a 40 manos todavía).
Set<String>? qualifiedIdsForRanking(
  Map<String, int> winsCount,
  Map<String, int> lossesCount,
  DateTime month,
) {
  if (!_qualifyingCheckpointReached(month)) return null;
  final ids = {...winsCount.keys, ...lossesCount.keys};
  final qualified = <String>{
    for (final id in ids)
      if ((winsCount[id] ?? 0) + (lossesCount[id] ?? 0) >= kMinGamesToWinMonth)
        id,
  };
  return qualified.isEmpty ? null : qualified;
}

class MonthlyWinnerResult {
  final Player player;
  final DateTime month;
  final int wins;
  final int losses;

  MonthlyWinnerResult({
    required this.player,
    required this.month,
    required this.wins,
    required this.losses,
  });

  bool get isMonthOver => _monthHasEnded(month);

  /// Puntaje para el certificado: el porcentaje de victorias del mes
  /// llevado a una escala de 0 a 1000 (ej. 66.7% -> 667 puntos), para que
  /// el certificado muestre un número entero llamativo en vez de un
  /// porcentaje con decimales.
  int get certificateScore {
    final total = wins + losses;
    if (total == 0) return 0;
    return ((wins / total) * 1000).round();
  }

  int get totalGames => wins + losses;

  double get winPercentage {
    if (totalGames == 0) return 0;
    return (wins / totalGames) * 100;
  }
}

MonthlyWinnerResult? computeMonthlyWinner(
  List<PlayerStatEntry> entries,
  List<Player> players,
  DateTime month,
) {
  final winsCount = <String, int>{};
  final lossesCount = <String, int>{};
  for (final e in entries) {
    if (e.createdAt.year != month.year || e.createdAt.month != month.month) {
      continue;
    }
    if (e.isWin) {
      winsCount[e.playerId] = (winsCount[e.playerId] ?? 0) + 1;
    } else {
      lossesCount[e.playerId] = (lossesCount[e.playerId] ?? 0) + 1;
    }
  }
  if (winsCount.isEmpty) return null;

  // Para ganar el título hay que haber jugado al menos
  // kMinGamesToWinMonth manos (ganadas + perdidas) ese mes — si nadie
  // llega, gana igual el de mejor porcentaje, como antes.
  bool qualifies(String id) =>
      (winsCount[id] ?? 0) + (lossesCount[id] ?? 0) >= kMinGamesToWinMonth;
  final anyoneQualifies = winsCount.keys.any(qualifies);

  // El "ganador" es quien tiene mejor porcentaje de victorias ese mes
  // (no simplemente quien tiene más ganadas), igual que en Estadísticas.
  String bestId = winsCount.keys.first;
  double bestPct = -1;
  for (final id in winsCount.keys) {
    if (anyoneQualifies && !qualifies(id)) continue;
    final w = winsCount[id]!;
    final l = lossesCount[id] ?? 0;
    final pct = w / (w + l);
    if (pct > bestPct) {
      bestPct = pct;
      bestId = id;
    }
  }

  final player = players
      .where((p) => p.id == bestId)
      .cast<Player?>()
      .firstWhere((_) => true, orElse: () => null);
  if (player == null) return null;

  return MonthlyWinnerResult(
    player: player,
    month: month,
    wins: winsCount[bestId]!,
    losses: lossesCount[bestId] ?? 0,
  );
}

/// Segundo lugar del mes, para el certificado de subcampeón: mismas reglas
/// de calificación que [computeMonthlyWinner] (las 40 manos, y si nadie
/// llega, se ordena solo por porcentaje), pero devolviendo a quien queda
/// en la posición #2 en vez de la #1. Devuelve null si no hay al menos dos
/// jugadores con alguna ganada registrada ese mes.
MonthlyWinnerResult? computeMonthlySecondPlace(
  List<PlayerStatEntry> entries,
  List<Player> players,
  DateTime month,
) {
  final winsCount = <String, int>{};
  final lossesCount = <String, int>{};
  for (final e in entries) {
    if (e.createdAt.year != month.year || e.createdAt.month != month.month) {
      continue;
    }
    if (e.isWin) {
      winsCount[e.playerId] = (winsCount[e.playerId] ?? 0) + 1;
    } else {
      lossesCount[e.playerId] = (lossesCount[e.playerId] ?? 0) + 1;
    }
  }
  if (winsCount.length < 2) return null;

  bool qualifies(String id) =>
      (winsCount[id] ?? 0) + (lossesCount[id] ?? 0) >= kMinGamesToWinMonth;
  final anyoneQualifies = winsCount.keys.any(qualifies);

  final ranked =
      winsCount.keys.where((id) => !anyoneQualifies || qualifies(id)).toList()
        ..sort((a, b) {
          final pctA = winsCount[a]! / (winsCount[a]! + (lossesCount[a] ?? 0));
          final pctB = winsCount[b]! / (winsCount[b]! + (lossesCount[b] ?? 0));
          return pctB.compareTo(pctA);
        });
  if (ranked.length < 2) return null;

  final secondId = ranked[1];
  final player = players
      .where((p) => p.id == secondId)
      .cast<Player?>()
      .firstWhere((_) => true, orElse: () => null);
  if (player == null) return null;

  return MonthlyWinnerResult(
    player: player,
    month: month,
    wins: winsCount[secondId]!,
    losses: lossesCount[secondId] ?? 0,
  );
}

/// Como siempre hay alguien "arriba" en cualquier tabla, esta variante
/// nunca devuelve null (mientras haya al menos un jugador), incluso si
/// todavía nadie tiene una ganada registrada ese mes. A diferencia de
/// [computeMonthlyWinner] (que exige al menos una ganada), esta ordena a
/// TODOS los jugadores por porcentaje de victorias del mes (empate se
/// rompe por más ganadas) — el mismo cálculo y el mismo orden que la
/// lista de Estadísticas, para que el "líder" mostrado aquí sea siempre
/// el mismo que aparece arriba en Estadísticas.
MonthlyWinnerResult? computeMonthlyLeaderOrFallback(
  List<PlayerStatEntry> entries,
  List<Player> players,
  DateTime month,
) {
  if (players.isEmpty) return null;

  final winsCount = <String, int>{};
  final lossesCount = <String, int>{};
  for (final e in entries) {
    if (e.createdAt.year != month.year || e.createdAt.month != month.month) {
      continue;
    }
    if (e.isWin) {
      winsCount[e.playerId] = (winsCount[e.playerId] ?? 0) + 1;
    } else {
      lossesCount[e.playerId] = (lossesCount[e.playerId] ?? 0) + 1;
    }
  }

  // A partir del día 25 (o si el mes ya terminó), si alguien ya llegó a
  // las kMinGamesToWinMonth manos, los que no llegaron quedan fuera de la
  // posición de arriba aunque su porcentaje sea mejor.
  final qualifiedIds = qualifiedIdsForRanking(winsCount, lossesCount, month);

  var best = players.first;
  var bestPct = -1.0;
  var bestWins = -1;
  for (final p in players) {
    if (qualifiedIds != null && !qualifiedIds.contains(p.id)) continue;
    final w = winsCount[p.id] ?? 0;
    final l = lossesCount[p.id] ?? 0;
    final total = w + l;
    final pct = total == 0 ? 0.0 : w / total;
    if (pct > bestPct || (pct == bestPct && w > bestWins)) {
      bestPct = pct;
      bestWins = w;
      best = p;
    }
  }

  return MonthlyWinnerResult(
    player: best,
    month: month,
    wins: winsCount[best.id] ?? 0,
    losses: lossesCount[best.id] ?? 0,
  );
}

/// A diferencia de [computeMonthlyWinner] (que ordena por cantidad de
/// ganadas), esto ordena por porcentaje de victorias del mes — usado en
/// el carrusel de Inicio, igual que el orden de Estadísticas.
class MonthlyPercentageLeader {
  final Player player;
  final int wins;
  final int losses;

  MonthlyPercentageLeader({
    required this.player,
    required this.wins,
    required this.losses,
  });

  int get total => wins + losses;

  double get percentage => total == 0 ? 0 : (wins / total) * 100;
}

MonthlyPercentageLeader? computeMonthlyPercentageLeader(
  List<PlayerStatEntry> entries,
  List<Player> players,
  DateTime month,
) {
  if (players.isEmpty) return null;

  final wins = <String, int>{};
  final losses = <String, int>{};
  for (final e in entries) {
    if (e.createdAt.year != month.year || e.createdAt.month != month.month) {
      continue;
    }
    if (e.isWin) {
      wins[e.playerId] = (wins[e.playerId] ?? 0) + 1;
    } else {
      losses[e.playerId] = (losses[e.playerId] ?? 0) + 1;
    }
  }

  // Mismo criterio que en computeMonthlyLeaderOrFallback: a partir del día
  // 25 (o si el mes ya terminó), quien no llegue a las 40 manos no puede
  // aparecer aquí como el que "va de primero" aunque su porcentaje sea
  // mejor que el de alguien que sí llegó.
  final qualifiedIds = qualifiedIdsForRanking(wins, losses, month);

  var best = players.first;
  var bestPct = -1.0;
  for (final p in players) {
    if (qualifiedIds != null && !qualifiedIds.contains(p.id)) continue;
    final w = wins[p.id] ?? 0;
    final l = losses[p.id] ?? 0;
    final total = w + l;
    final pct = total == 0 ? 0.0 : (w / total) * 100;
    if (pct > bestPct) {
      bestPct = pct;
      best = p;
    }
  }
  return MonthlyPercentageLeader(
    player: best,
    wins: wins[best.id] ?? 0,
    losses: losses[best.id] ?? 0,
  );
}

/// La tabla del mes entera, en orden, con las mismas reglas con las que
/// [computeMonthlyWinner] decide el campeón: manda el porcentaje de
/// victorias, y quien no llegó a [kMinGamesToWinMonth] manos queda por
/// debajo de quienes sí llegaron (si es que alguien llegó).
///
/// No la usan los certificados — esos siguen con sus propias funciones,
/// intactas. Sirve para poder decirle a alguien en qué puesto va de
/// verdad, en vez de deducirlo restando ganadas, que es engañoso:
/// con 12-5 arriba y 11-6 abajo la resta da 1 y parece que estás a una
/// ganada del primer puesto, cuando por porcentaje puedes ir último.
List<MonthlyWinnerResult> computeMonthlyRanking(
  List<PlayerStatEntry> entries,
  List<Player> players,
  DateTime month,
) {
  final winsCount = <String, int>{};
  final lossesCount = <String, int>{};
  for (final e in entries) {
    if (e.createdAt.year != month.year || e.createdAt.month != month.month) {
      continue;
    }
    if (e.isWin) {
      winsCount[e.playerId] = (winsCount[e.playerId] ?? 0) + 1;
    } else {
      lossesCount[e.playerId] = (lossesCount[e.playerId] ?? 0) + 1;
    }
  }

  final ids = {...winsCount.keys, ...lossesCount.keys};
  if (ids.isEmpty) return const [];

  bool qualifies(String id) =>
      (winsCount[id] ?? 0) + (lossesCount[id] ?? 0) >= kMinGamesToWinMonth;
  final anyoneQualifies = ids.any(qualifies);

  final tabla = <MonthlyWinnerResult>[];
  for (final id in ids) {
    final player = players
        .where((p) => p.id == id)
        .cast<Player?>()
        .firstWhere((_) => true, orElse: () => null);
    if (player == null) continue;
    tabla.add(
      MonthlyWinnerResult(
        player: player,
        month: month,
        wins: winsCount[id] ?? 0,
        losses: lossesCount[id] ?? 0,
      ),
    );
  }

  tabla.sort((a, b) {
    if (anyoneQualifies) {
      final califA = qualifies(a.player.id);
      final califB = qualifies(b.player.id);
      if (califA != califB) return califA ? -1 : 1;
    }
    final porPct = b.winPercentage.compareTo(a.winPercentage);
    if (porPct != 0) return porPct;
    // A igual porcentaje, delante quien jugó más manos.
    return b.totalGames.compareTo(a.totalGames);
  });
  return tabla;
}
