import 'package:flutter_test/flutter_test.dart';
import 'package:kapicua/domain/entities/player_stat_entry.dart';
import 'package:kapicua/domain/usecases/streaks.dart';

PlayerStatEntry _entry(String playerId, bool isWin, int daysAgo) {
  return PlayerStatEntry(
    id: '$playerId-$isWin-$daysAgo',
    playerId: playerId,
    isWin: isWin,
    createdAt: DateTime(2026, 1, 20).subtract(Duration(days: daysAgo)),
  );
}

void main() {
  group('StatEntryIndex', () {
    test('agrupa por jugador y no mezcla el historial de otros', () {
      final index = StatEntryIndex([
        _entry('a', true, 1),
        _entry('b', false, 1),
        _entry('a', false, 2),
      ]);

      expect(index.forPlayer('a').length, 2);
      expect(index.forPlayer('b').length, 1);
      expect(index.forPlayer('nadie'), isEmpty);
    });

    test('ordena de más nueva a más vieja sin importar el orden de entrada', () {
      final index = StatEntryIndex([
        _entry('a', true, 5),
        _entry('a', false, 0),
        _entry('a', true, 2),
      ]);

      final dates = index.forPlayer('a').map((e) => e.createdAt).toList();
      expect(dates[0].isAfter(dates[1]), isTrue);
      expect(dates[1].isAfter(dates[2]), isTrue);
      expect(index.mostRecent('a')!.createdAt, dates.first);
    });

    test('mostRecent es null si el jugador no tiene nada registrado', () {
      expect(StatEntryIndex([]).mostRecent('a'), isNull);
    });

    test('currentWinStreak cuenta las ganadas seguidas más recientes', () {
      final index = StatEntryIndex([
        _entry('a', true, 0),
        _entry('a', true, 1),
        _entry('a', false, 2),
        _entry('a', true, 3),
      ]);

      expect(index.currentWinStreak('a'), 2);
    });

    test('currentWinStreak es 0 si lo último fue una perdida', () {
      final index = StatEntryIndex([
        _entry('a', false, 0),
        _entry('a', true, 1),
      ]);

      expect(index.currentWinStreak('a'), 0);
    });

    test('currentLossStreak cuenta las perdidas seguidas más recientes', () {
      final index = StatEntryIndex([
        _entry('a', false, 0),
        _entry('a', false, 1),
        _entry('a', false, 2),
        _entry('a', true, 3),
      ]);

      expect(index.currentLossStreak('a'), 3);
    });

    test('currentLossStreak es 0 si lo último fue una ganada', () {
      final index = StatEntryIndex([
        _entry('a', true, 0),
        _entry('a', false, 1),
      ]);

      expect(index.currentLossStreak('a'), 0);
    });

    test('las rachas de un jugador no cuentan partidas de otro', () {
      final index = StatEntryIndex([
        _entry('a', false, 0),
        _entry('b', true, 0),
        _entry('a', false, 1),
      ]);

      expect(index.currentLossStreak('a'), 2);
      expect(index.currentLossStreak('b'), 0);
      expect(index.currentWinStreak('b'), 1);
    });

    test('totalWins cuenta toda la historia, no solo la racha', () {
      final index = StatEntryIndex([
        _entry('a', true, 0),
        _entry('a', false, 1),
        _entry('a', true, 2),
        _entry('a', true, 3),
        _entry('b', true, 0),
      ]);

      expect(index.totalWins('a'), 3);
      expect(index.totalWins('b'), 1);
      expect(index.totalWins('nadie'), 0);
    });

    test('un jugador sin historial no rompe ningún cálculo', () {
      final index = StatEntryIndex([]);

      expect(index.currentWinStreak('a'), 0);
      expect(index.currentLossStreak('a'), 0);
      expect(index.totalWins('a'), 0);
    });
  });
}
