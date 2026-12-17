import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../domain/entities/guest_session.dart';
import '../services/onboarding_service.dart';
import 'certificados_tab.dart';
import 'home_tab.dart';
import 'players_screen.dart';
import 'rules_screen.dart';
import 'stats_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  // ShowcaseView.register() es un registro global (uno solo para toda
  // la app), y justo al entrar puede haber DOS MainShell vivos a la vez
  // por un instante: el que abre la pantalla de login con
  // pushReplacement y el que arma el StreamBuilder de main.dart cuando
  // authStateChanges() avisa. Si el primero en cerrarse llamaba
  // unregister(), le borraba el registro al que se quedaba, y todos los
  // Showcase de Inicio fallaban al dibujarse ("No ShowcaseView is
  // registered") — en la versión publicada eso se veía como la pantalla
  // en blanco (sobre todo al entrar como invitado). Por eso solo se
  // quita el registro cuando ya no queda ningún MainShell vivo; si
  // queda otro, se vuelve a registrar a nombre de ese, para que el
  // resumen del final del tour lo muestre el que sigue en pantalla y no
  // el que ya se cerró.
  static final _aliveShells = <_MainShellState>[];

  // Cada vez que se sale y se vuelve a entrar a Estadísticas o
  // Certificados, se les da una llave nueva para que empiecen de cero
  // (mes actual) en vez de quedarse pegadas en el mes que se dejó
  // seleccionado la última vez.
  int _statsVisitKey = 0;
  int _certificadosVisitKey = 0;

  // Qué pestañas ya se abrieron alguna vez. IndexedStack construye TODOS
  // sus hijos (solo pinta el seleccionado), así que sin esto, al abrir la
  // app se montaban de una vez Inicio, Estadísticas, Certificados,
  // Reglas y Liga — cada una abriendo sus propios listeners de Firestore
  // (9 en total, medidos) y recorriendo toda la historia de la liga,
  // antes de que se pudiera ver Inicio. Ahora cada pestaña se arma la
  // primera vez que se toca, y de ahí en adelante se queda viva como
  // antes (no se pierde el mes seleccionado ni la posición del scroll).
  final _visitedTabs = <int>{0};

  // Tour de bienvenida (solo la primera vez, por dispositivo): recorre
  // Inicio explicando qué es cada cosa, incluyendo cómo jugar una
  // partida, que es lo más importante. La barra de abajo (Estadísticas,
  // Certificados, Reglas, Liga) NO se señala con Showcase a propósito:
  // NavigationBar de Material 3 duplica internamente el widget del
  // ícono para animar el indicador, y usar la misma GlobalKey en dos
  // lugares a la vez rompe todo el recorrido en silencio. En su lugar,
  // al terminar el recorrido de Inicio se muestra un resumen en texto.
  final _tourNotifKey = GlobalKey();
  final _tourSettingsKey = GlobalKey();
  final _tourNewGameKey = GlobalKey();
  final _tourAddPlayerKey = GlobalKey();
  final _tourHistoryKey = GlobalKey();
  final _tourPlayersQuickActionKey = GlobalKey();
  final _onboardingService = OnboardingService();
  Timer? _tourWaitTimer;

  // Fundido suave al cambiar de pestaña: sin esto, IndexedStack cambia
  // de pantalla de golpe, sin ninguna transición, lo que se siente
  // brusco/extraño en vez de una app normal.
  late final AnimationController _fadeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    _aliveShells.add(this);
    // API vigente de showcaseview 5.x: a diferencia de versiones
    // anteriores, ya no hace falta envolver el árbol en ShowCaseWidget —
    // ShowcaseView.register() es un registro global, y las GlobalKey que
    // se le pasan a Showcase() ya no se pegan al widget real (por eso
    // key.currentContext no sirve para saber si ya está montado).
    _registerShowcase();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final seen = await _onboardingService.hasSeenHomeTour();
      if (seen || !mounted) return;
      _waitForHomeTabAndStartTour();
    });
  }

  /// El paquete NO espera solo a que el objetivo esté montado (eso era
  /// un error de la vez pasada): `startShowCase` con delay cero arranca
  /// de inmediato, y en Inicio los widgets señalados (notificaciones,
  /// "Nueva partida", etc.) ni existen todavía mientras los 3 streams de
  /// Firestore (jugadores, partidas activas, estadísticas) no hayan
  /// entregado su primer dato — hasta entonces Inicio solo muestra un
  /// loader. Por eso el tour nunca aparecía (o aparecía roto) al entrar
  /// recién, que es justo cuando más tarda Firestore en responder.
  //
  // Se resuelve con isTargetRendered (la forma vigente del paquete para
  // esto, documentada junto a startShowCase): se revisa cada 200ms si
  // ya existe el primer objetivo del tour, y solo entonces se arranca.
  // Si Inicio nunca termina de cargar (sin conexión, por ejemplo), se
  // desiste a los 30s en vez de seguir revisando para siempre.
  void _waitForHomeTabAndStartTour() {
    const checkInterval = Duration(milliseconds: 200);
    const maxWait = Duration(seconds: 30);
    var waited = Duration.zero;
    _tourWaitTimer = Timer.periodic(checkInterval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      // Solo si sigue parado en Inicio: si mientras cargaba ya se fue a
      // otra pestaña, el recorrido saldría encima de esa otra pantalla
      // señalando cosas que no se ven. Se sigue esperando a que vuelva.
      if (_index == 0 && ShowcaseView.get().isTargetRendered(_tourNotifKey)) {
        timer.cancel();
        ShowcaseView.get().startShowCase([
          _tourNotifKey,
          _tourSettingsKey,
          _tourNewGameKey,
          _tourAddPlayerKey,
          _tourHistoryKey,
          _tourPlayersQuickActionKey,
        ]);
        _onboardingService.markHomeTourSeen();
        return;
      }
      waited += checkInterval;
      if (waited >= maxWait) timer.cancel();
    });
  }

  @override
  void dispose() {
    _tourWaitTimer?.cancel();
    _fadeController.dispose();
    _aliveShells.remove(this);
    if (_aliveShells.isEmpty) {
      ShowcaseView.get().unregister();
    } else if (!ShowcaseView.get().isShowcaseRunning) {
      // Nunca a mitad de un recorrido: cambiar el registro ahí lo
      // cortaría.
      _aliveShells.last._registerShowcase();
    }
    super.dispose();
  }

  void _registerShowcase() {
    final isGuest = context.read<GuestSession>().isGuest;
    ShowcaseView.register(onFinish: () => _showBottomTabsSummary(isGuest));
  }

  // Tocar el ícono de Estadísticas o Certificados siempre reinicia esa
  // pantalla al mes actual, así ya estuvieras en otra pestaña o ya
  // estuvieras parado justo ahí (para cuando se quiere "volver arriba"
  // sin salir primero a otra pestaña).
  void _selectTab(
    int index, {
    required int statsIndex,
    required int certificadosIndex,
  }) {
    setState(() {
      if (index == statsIndex) _statsVisitKey++;
      if (index == certificadosIndex) _certificadosVisitKey++;
      _visitedTabs.add(index);
      _index = index;
    });
    _fadeController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final guestSession = context.read<GuestSession>();
    final isGuest = guestSession.isGuest;
    const statsIndex = 1;
    // Certificados existe también para el invitado: en su espacio tiene
    // sus propios jugadores y partidas, así que puede tener su campeón
    // del mes, y además puede armarse uno a mano.
    const certificadosIndex = 2;

    void selectTab(int index) => _selectTab(
      index,
      statsIndex: statsIndex,
      certificadosIndex: certificadosIndex,
    );

    final tabs = [
      HomeTab(
        onNavigateTab: selectTab,
        tourNotifKey: _tourNotifKey,
        tourSettingsKey: _tourSettingsKey,
        tourNewGameKey: _tourNewGameKey,
        tourAddPlayerKey: _tourAddPlayerKey,
        tourHistoryKey: _tourHistoryKey,
        tourPlayersKey: _tourPlayersQuickActionKey,
      ),
      StatsScreen(key: ValueKey('stats-$_statsVisitKey')),
      CertificadosTab(key: ValueKey('certificados-$_certificadosVisitKey')),
      if (!isGuest) const RulesScreen(),
      const PlayersScreen(),
    ];
    if (_index >= tabs.length) _index = tabs.length - 1;

    // Con cinco pestañas, "Estadísticas" y "Certificados" miden 64 px
    // a 10,5 y el hueco por pestaña en un teléfono de 320 es de 64:
    // Flutter no recorta, parte la palabra en dos líneas, y la segunda
    // se monta sobre el icono porque la barra solo tiene 66 de alto.
    // A 9 px esas etiquetas bajan a 55 y entran con holgura. De 360
    // para arriba se quedan como están.
    final barraEstrecha = MediaQuery.sizeOf(context).width < 360;
    final temaBarra = NavigationBarTheme.of(context);

    return Scaffold(
      // El fundido que describía el comentario de _fadeController nunca
      // llegó a conectarse a nada: el controlador se creaba, se animaba y
      // se liberaba, pero el IndexedStack iba suelto, así que el cambio de
      // pestaña seguía siendo de golpe. Aquí queda realmente aplicado.
      body: FadeTransition(
        opacity: _fadeController,
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < tabs.length; i++)
              // Un hueco vacío ocupa su lugar hasta la primera visita:
              // IndexedStack necesita que la lista de hijos y el índice
              // sigan coincidiendo, pero el hueco no monta nada ni abre
              // ningún listener. La pestaña que está seleccionada se
              // dibuja siempre, aunque no esté en la lista de visitadas
              // (p. ej. si _index se acaba de ajustar aquí arriba porque
              // cambió la cantidad de pestañas): así nunca puede quedar
              // la pantalla en blanco.
              if (_visitedTabs.contains(i) || i == _index)
                tabs[i]
              else
                const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: temaBarra.copyWith(
          labelTextStyle: barraEstrecha
              ? WidgetStateProperty.resolveWith(
                  (states) =>
                      (temaBarra.labelTextStyle?.resolve(states) ??
                              const TextStyle())
                          .copyWith(fontSize: 9),
                )
              // null deja el del tema tal cual, no lo borra.
              : null,
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: selectTab,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_rounded),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Inicio',
            ),
            const NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events_rounded),
              label: 'Estadísticas',
            ),
            const NavigationDestination(
              icon: Icon(Icons.workspace_premium_outlined),
              selectedIcon: Icon(Icons.workspace_premium_rounded),
              label: 'Certificados',
            ),
            if (!isGuest)
              const NavigationDestination(
                icon: Icon(Icons.rule_outlined),
                selectedIcon: Icon(Icons.rule),
                label: 'Reglas',
              ),
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups_rounded),
              label: 'Liga',
            ),
          ],
        ),
      ),
    );
  }

  /// Resumen en texto de la barra de abajo, mostrado al terminar el
  /// recorrido de Inicio (ver comentario arriba de por qué no se señala
  /// con Showcase directamente).
  void _showBottomTabsSummary(bool isGuest) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Un vistazo rápido más'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Abajo en la barra tienes:'),
            const SizedBox(height: 12),
            _tabSummaryRow(
              Icons.emoji_events_outlined,
              'Estadísticas',
              'El ranking de la liga: quién va ganando este mes, '
                  'porcentajes y récords.',
            ),
            const SizedBox(height: 10),
            _tabSummaryRow(
              Icons.workspace_premium_outlined,
              'Certificados',
              'El campeón (y el subcampeón) de cada mes, con su '
                  'certificado para descargar, imprimir o compartir.',
            ),
            if (!isGuest) ...[
              const SizedBox(height: 10),
              _tabSummaryRow(
                Icons.rule_outlined,
                'Reglas',
                'Las reglas de la liga, siempre a la mano.',
              ),
            ],
            const SizedBox(height: 10),
            _tabSummaryRow(
              Icons.groups_outlined,
              'Liga',
              'Todos los jugadores — agrégalos, edítalos o márcalos '
                  'inactivos desde aquí.',
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  Widget _tabSummaryRow(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(description, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
