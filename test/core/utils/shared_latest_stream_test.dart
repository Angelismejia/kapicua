import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kapicua/core/utils/shared_latest_stream.dart';

void main() {
  group('SharedLatestStream', () {
    test('muchos oyentes comparten una sola lectura de la fuente', () async {
      var vecesQueSeCreoLaFuente = 0;
      final fuente = StreamController<int>.broadcast();
      final shared = SharedLatestStream<int>(() {
        vecesQueSeCreoLaFuente++;
        return fuente.stream;
      });

      final a = <int>[];
      final b = <int>[];
      final c = <int>[];
      final subs = [
        shared.subscribe().listen(a.add),
        shared.subscribe().listen(b.add),
        shared.subscribe().listen(c.add),
      ];
      await Future<void>.delayed(Duration.zero);

      fuente.add(7);
      await Future<void>.delayed(Duration.zero);

      expect(vecesQueSeCreoLaFuente, 1);
      expect(a, [7]);
      expect(b, [7]);
      expect(c, [7]);

      for (final s in subs) {
        await s.cancel();
      }
      await fuente.close();
    });

    test('el que llega tarde recibe de entrada el último valor', () async {
      final fuente = StreamController<int>.broadcast();
      final shared = SharedLatestStream<int>(() => fuente.stream);

      final primero = <int>[];
      final sub1 = shared.subscribe().listen(primero.add);
      await Future<void>.delayed(Duration.zero);
      fuente.add(42);
      await Future<void>.delayed(Duration.zero);

      // Llega después de que el valor ya pasó: no debe quedarse en
      // blanco esperando a que la fuente vuelva a emitir.
      final tarde = <int>[];
      final sub2 = shared.subscribe().listen(tarde.add);
      await Future<void>.delayed(Duration.zero);

      expect(tarde, [42]);
      expect(primero, [42]);

      await sub1.cancel();
      await sub2.cancel();
      await fuente.close();
    });

    test('al irse el último se corta la fuente y se olvida lo guardado', () async {
      var creaciones = 0;
      final shared = SharedLatestStream<int>(() {
        creaciones++;
        return Stream<int>.periodic(
          const Duration(milliseconds: 5),
          (i) => i,
        );
      });

      final sub = shared.subscribe().listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(shared.isConnected, isTrue);

      await sub.cancel();
      expect(shared.isConnected, isFalse, reason: 'nadie mira: no se sostiene');

      // Y el siguiente que llegue no puede recibir el valor viejo.
      final despues = <int>[];
      final sub2 = shared.subscribe().listen(despues.add);
      await Future<void>.delayed(Duration.zero);
      expect(despues, isEmpty);
      expect(creaciones, 2, reason: 'se vuelve a leer desde cero');

      await sub2.cancel();
    });

    test('un error de la fuente le llega a todos los que escuchan', () async {
      final fuente = StreamController<int>.broadcast();
      final shared = SharedLatestStream<int>(() => fuente.stream);

      final erroresA = <Object>[];
      final erroresB = <Object>[];
      final sub1 = shared.subscribe().listen((_) {}, onError: erroresA.add);
      final sub2 = shared.subscribe().listen((_) {}, onError: erroresB.add);
      await Future<void>.delayed(Duration.zero);

      fuente.addError(StateError('sin permiso'));
      await Future<void>.delayed(Duration.zero);

      expect(erroresA, hasLength(1));
      expect(erroresB, hasLength(1));

      await sub1.cancel();
      await sub2.cancel();
      await fuente.close();
    });
  });
}
