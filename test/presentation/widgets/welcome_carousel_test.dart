import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kapicua/presentation/widgets/welcome_carousel.dart';

Future<void> _montar(
  WidgetTester tester, {
  SlideBienvenida? campeon,
  bool invitado = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        // Sin animaciones el carrusel no arma su temporizador de 7s, así
        // que la prueba no queda con relojes colgando.
        data: const MediaQueryData(
          disableAnimations: true,
          size: Size(390, 800),
        ),
        child: Scaffold(
          body: SizedBox(
            width: 390,
            child: WelcomeCarousel(
              extras: [?campeon],
              esInvitado: invitado,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pasarCuadro(WidgetTester tester) async {
  await tester.drag(find.byType(PageView), const Offset(-390, 0));
  await tester.pumpAndSettle();
}

void main() {
  group('WelcomeCarousel', () {
    testWidgets('sin campeón se queda con los cuatro mensajes fijos', (
      tester,
    ) async {
      await _montar(tester);

      expect(find.text(kSlidesFijos.first.titulo), findsOneWidget);
      for (var i = 1; i < kSlidesFijos.length; i++) {
        await _pasarCuadro(tester);
        expect(find.text(kSlidesFijos[i].titulo), findsOneWidget);
      }
      // Da la vuelta: después del cuarto no hay un quinto.
      await _pasarCuadro(tester);
      expect(find.text(kSlidesFijos.last.titulo), findsOneWidget);
    });

    testWidgets('al invitado no se le habla de la liga familiar', (
      tester,
    ) async {
      final familiares = kSlidesFijos.where((s) => s.soloFamilia).toList();
      expect(familiares, isNotEmpty, reason: 'la prueba perdería sentido');

      await _montar(tester, invitado: true);
      for (var i = 0; i < kSlidesFijos.length + 1; i++) {
        for (final s in familiares) {
          expect(find.text(s.titulo), findsNothing);
        }
        await _pasarCuadro(tester);
      }
    });

    testWidgets('con cuenta sí se ven los cuadros de la liga familiar', (
      tester,
    ) async {
      await _montar(tester);
      final familiar = kSlidesFijos.firstWhere((s) => s.soloFamilia);
      var visto = false;
      for (var i = 0; i < kSlidesFijos.length; i++) {
        if (find.text(familiar.titulo).evaluate().isNotEmpty) visto = true;
        await _pasarCuadro(tester);
      }
      expect(visto, isTrue);
    });

    testWidgets('con campeón aparece un cuadro más, al final', (tester) async {
      await _montar(
        tester,
        campeon: const SlideBienvenida(
          titulo: 'Jugador 1 va de primero',
          descripcion: 'Tú también puedes serlo: sigue jugando.',
          esCampeon: true,
          textoAccion: 'Ver estadísticas',
        ),
      );

      for (var i = 0; i < kSlidesFijos.length; i++) {
        await _pasarCuadro(tester);
      }
      expect(find.text('Jugador 1 va de primero'), findsOneWidget);
      expect(find.text('Ver estadísticas'), findsOneWidget);
    });

    testWidgets('tocar el cuadro del campeón dispara su acción', (
      tester,
    ) async {
      var toques = 0;
      await _montar(
        tester,
        campeon: SlideBienvenida(
          titulo: 'Jugador 1 va de primero',
          descripcion: 'Tú también puedes serlo: sigue jugando.',
          esCampeon: true,
          textoAccion: 'Ver estadísticas',
          alTocar: () => toques++,
        ),
      );

      for (var i = 0; i < kSlidesFijos.length; i++) {
        await _pasarCuadro(tester);
      }

      await tester.tap(find.text('Jugador 1 va de primero'));
      await tester.pump();
      expect(toques, 1);
    });

    testWidgets('los cuadros fijos no llevan a ningún sitio', (tester) async {
      var toques = 0;
      await _montar(
        tester,
        campeon: SlideBienvenida(
          titulo: 'Jugador 1 va de primero',
          descripcion: 'Tú también puedes serlo: sigue jugando.',
          esCampeon: true,
          alTocar: () => toques++,
        ),
      );

      await tester.tap(find.text(kSlidesFijos.first.titulo));
      await tester.pump();
      expect(toques, 0);
    });

    testWidgets('ningún mensaje se recorta con puntos suspensivos', (
      tester,
    ) async {
      await _montar(tester);

      for (var i = 0; i < kSlidesFijos.length; i++) {
        if (i > 0) await _pasarCuadro(tester);
        for (final texto in [
          kSlidesFijos[i].titulo,
          kSlidesFijos[i].descripcion,
        ]) {
          final widget = tester.widget<Text>(find.text(texto));
          expect(widget.overflow, isNot(TextOverflow.ellipsis));
          expect(widget.maxLines, isNull);

          final render = tester.renderObject<RenderParagraph>(find.text(texto));
          expect(
            render.didExceedMaxLines,
            isFalse,
            reason: 'se está recortando: $texto',
          );
        }
      }
    });
  });
}
