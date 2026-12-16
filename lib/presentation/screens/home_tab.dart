import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/game.dart';
import '../../domain/entities/guest_session.dart';
import '../../domain/entities/player.dart';
import '../../domain/entities/player_stat_entry.dart';
import '../../domain/repositories/game_repository.dart';
import '../../domain/repositories/player_repository.dart';
import '../../domain/repositories/stats_repository.dart';
import '../../domain/usecases/monthly_winner.dart';
import '../../domain/usecases/streaks.dart';
import '../controllers/auth_controller.dart';
import '../widgets/add_player_dialog.dart';
import '../widgets/home_hero_header.dart';
import '../widgets/showcase_helper.dart';
import 'active_game_screen.dart';
import 'help_screen.dart';
import 'history_screen.dart';
import 'new_game_screen.dart';
import 'profile_screen.dart';

// Paleta del rediseño (ver HeroPalette en home_hero_header.dart, que usa
// estos mismos tonos). Se dejan aquí como constantes del archivo para no
// tocar la estructura de las tarjetas que ya existían.
const _kPrimaryGreen = Color(0xFF2D681F);
const _kSecondaryGreen = Color(0xFF4E852F);
const _kLightGreen = Color(0xFFEAF2E3);
const _kTextColor = Color(0xFF202420);
const _kMutedText = Color(0xFF757575);

const _kDarkCard = Color(0xFF1E2620);
const _kDarkText = Color(0xFFEDF2ED);
const _kDarkMuted = Color(0xFFA9B4AA);
const _kDarkLightGreen = Color(0xFF203A28);

/// Chiste personal para cuando tu última ganada/perdida registrada fue
/// una perdida — se elige uno al azar cada vez que se abren las
/// notificaciones, para que no se sienta repetitivo. "{name}" se
/// reemplaza por el nombre del jugador.
const _kRoastMessages = [
  '{name}, hoy viniste fue a calentar la silla.',
  'El que pierda hoy invita la próxima Presidente — creo que te tocó a ti.',
  'Hoy las fichas no cooperaron contigo, {name}.',
  'Ni el café te despertó pa\' jugar hoy.',
  'Hasta los buenos jugadores tienen sus días malos.',
  'Respira... y pide revancha.',
  'Hoy tocó aprender humildad. La próxima vienes más preparado.',
  'El dominó da muchas vueltas — hoy no fue tu día, ya vendrá otro.',
];

/// Colores que cambian según el tema, para que las tarjetas de Inicio se
/// vean bien tanto en modo claro como oscuro (antes eran fijos y en modo
/// oscuro las tarjetas blancas quedaban chocando contra el fondo oscuro).
extension _HomeColors on BuildContext {
  bool get _isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardColor => _isDark ? _kDarkCard : Colors.white;
  Color get homeTextColor => _isDark ? _kDarkText : _kTextColor;
  Color get homeMutedColor => _isDark ? _kDarkMuted : _kMutedText;
  Color get lightGreenBg => _isDark ? _kDarkLightGreen : _kLightGreen;
}

/// Decoración compartida por las tarjetas de Inicio: mismo radio, misma
/// sombra muy suave y el mismo borde apenas visible, para que la
/// pantalla se lea como un solo sistema y no como piezas sueltas.
BoxDecoration _homeCardDecoration(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: context.cardColor,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFFECEFE9),
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
    ],
  );
}

class HomeTab extends StatefulWidget {
  final void Function(int index) onNavigateTab;

  // Llaves del tour de bienvenida (dueño: MainShell, que también señala
  // la barra de navegación de abajo en el mismo recorrido). Nulas cuando
  // no hay tour en curso.
  final GlobalKey? tourNotifKey;
  final GlobalKey? tourSettingsKey;
  final GlobalKey? tourNewGameKey;
  final GlobalKey? tourAddPlayerKey;
  final GlobalKey? tourHistoryKey;
  final GlobalKey? tourPlayersKey;

  const HomeTab({
    super.key,
    required this.onNavigateTab,
    this.tourNotifKey,
    this.tourSettingsKey,
    this.tourNewGameKey,
    this.tourAddPlayerKey,
    this.tourHistoryKey,
    this.tourPlayersKey,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  double _opacity = 0;

  // Guardados una sola vez en vez de llamarse dentro de build(): así, el
  // fade-in inicial, el swipe del carrusel o cualquier otro setState de
  // esta pantalla no desconecta y vuelve a conectar los mismos listeners
  // de Firestore (antes cada rebuild creaba 3 listeners nuevos).
  late final Stream<List<Player>> _playersStream;
  late final Stream<List<Game>> _activeGamesStream;
  late final Stream<List<PlayerStatEntry>> _statEntriesStream;

  // Los mensajes del carrusel y las notificaciones salen de recorrer la
  // historia entera de la liga varias veces. Antes se recalculaban en
  // CADA build de Inicio — y Inicio se redibuja con cada dato que llega
  // de Firestore, con cada deslizada del banner y cada vez que avisa
  // AuthController. Ahora se guarda el resultado y solo se vuelve a
  // calcular cuando cambia algo de lo que depende: los datos (listas
  // nuevas llegadas de Firestore), quién soy, si soy invitado, o el día
  // (varios mensajes dependen de la fecha de hoy).
  _HomeInsights? _insights;
  Object? _insightsEntries;
  Object? _insightsPlayers;
  String? _insightsMeId;
  bool? _insightsIsGuest;
  DateTime? _insightsDay;

  @override
  void initState() {
    super.initState();
    _playersStream = context.read<PlayerRepository>().watchAllPlayers();
    _activeGamesStream = context.read<GameRepository>().watchActiveGames();
    _statEntriesStream = context.read<StatsRepository>().watchAllStatEntries();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1);
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  String get _greetingPrefix {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Buenos días';
    if (hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final players = context.read<PlayerRepository>();
    final auth = context.watch<AuthController>();
    final isGuest = context.read<GuestSession>().isGuest;
    final ligaIndex = isGuest ? 2 : 3;

    return StreamBuilder<List<Player>>(
      stream: _playersStream,
      builder: (context, allPlayersSnap) {
        // Mientras no ha llegado ni un solo dato todavía (justo después
        // de iniciar sesión), se muestra cargando en vez de dibujar la
        // pantalla con todo en cero — si no, por un instante se ve como
        // si se hubiera perdido todo, y da un susto sin necesidad.
        if (!allPlayersSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final allPlayers = allPlayersSnap.data ?? [];
        // En vez de un segundo listener a Firestore solo para los
        // activos, se filtran los mismos jugadores ya cargados arriba
        // (menos listeners = pantalla de Inicio más liviana y rápida).
        final activePlayers = allPlayers.where((p) => p.active).toList();

        Player? me;
        for (final p in allPlayers) {
          if (p.authUid == auth.currentUser?.uid) me = p;
        }

        return StreamBuilder<List<Game>>(
          stream: _activeGamesStream,
          builder: (context, activeGamesSnap) {
            // Mismo motivo que arriba: sin este guardado, apenas entrando
            // se alcanza a dibujar todo como si no hubiera partidas ni
            // ganadas/perdidas (en 0), y un instante después se corrige
            // solo cuando llegan los datos reales — se ve como que "se
            // pone en 0 y luego vuelve".
            if (!activeGamesSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final activeGames = activeGamesSnap.data ?? [];
            final playerNames = {
              for (final p in allPlayers) p.id: p.displayName,
            };

            return StreamBuilder<List<PlayerStatEntry>>(
              stream: _statEntriesStream,
              builder: (context, entriesSnap) {
                if (!entriesSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final statEntries = entriesSnap.data ?? [];
                final insights = _resolveInsights(
                  statEntries,
                  activePlayers,
                  me,
                  auth,
                  isGuest,
                );
                final championMessages = insights.championMessages;
                final hasNotifications = insights.notifications.isNotEmpty;

                return _buildHomeBody(
                  context,
                  me,
                  isGuest,
                  hasNotifications,
                  activePlayers,
                  players,
                  championMessages,
                  activeGames,
                  playerNames,
                  ligaIndex,
                  auth,
                  statEntries,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildHomeBody(
    BuildContext context,
    Player? me,
    bool isGuest,
    bool hasNotifications,
    List<Player> activePlayers,
    PlayerRepository players,
    List<String> championMessages,
    List<Game> activeGames,
    Map<String, String> playerNames,
    int ligaIndex,
    AuthController auth,
    List<PlayerStatEntry> statEntries,
  ) {
    // El encabezado va a sangre (sin margen lateral) para que la onda
    // llegue hasta los bordes; el resto del contenido lleva su propio
    // margen dentro del Padding de abajo. Solo se desactiva el SafeArea
    // de arriba: el hero se mete a propósito debajo de la barra de
    // estado y se separa él mismo lo que haga falta.
    return SafeArea(
      top: false,
      child: AnimatedOpacity(
        opacity: _opacity,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        child: ListView(
          // La barra de abajo mide 66 px más el safe area del
          // teléfono; con este hueco la última fila de acciones nunca
          // queda debajo de ella.
          padding: EdgeInsets.only(
            bottom: 96 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            HomeHeroHeader(
              greeting: _greetingPrefix,
              name: me?.displayName,
              photoBase64: me?.photoBase64,
              hasNotifications: hasNotifications,
              notifKey: widget.tourNotifKey,
              settingsKey: widget.tourSettingsKey,
              onNotificationsTap: () => _showNotifications(
                context,
                me,
                activePlayers,
                statEntries,
                auth,
                isGuest,
              ),
              onProfileTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ProfileScreen(player: me)),
              ),
              onSettingsTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpScreen()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PlayersCard(
                    totalPlayers: activePlayers.length,
                    onAddPlayer: () => showAddPlayerDialog(context, players),
                  ),
                  if (!isGuest) ...[
                    const SizedBox(height: 16),
                    _ChampionCarousel(messages: championMessages),
                  ],
                  for (final game in activeGames) ...[
                    const SizedBox(height: 16),
                    _ActiveGameCard(
                      targetScore: game.targetScore,
                      teamAName: game.teamAPlayerIds.isEmpty
                          ? (game.teamALabel ?? 'Casa')
                          : game.teamAPlayerIds
                                .map((id) => playerNames[id] ?? '...')
                                .join(' y '),
                      teamBName: game.teamBPlayerIds.isEmpty
                          ? (game.teamBLabel ?? 'Visita')
                          : game.teamBPlayerIds
                                .map((id) => playerNames[id] ?? '...')
                                .join(' y '),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ActiveGameScreen(gameId: game.id),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Acciones rápidas',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: context.homeTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _QuickActionsGrid(
                    onAddPlayer: () => showAddPlayerDialog(context, players),
                    onNewGame: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NewGameScreen()),
                    ),
                    onHistory: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HistoryScreen()),
                    ),
                    onPlayers: () => widget.onNavigateTab(ligaIndex),
                    newGameKey: widget.tourNewGameKey,
                    addPlayerKey: widget.tourAddPlayerKey,
                    historyKey: widget.tourHistoryKey,
                    playersKey: widget.tourPlayersKey,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Devuelve los mensajes y notificaciones ya calculados si nada de lo
  /// que dependen cambió desde la última vez; si no, los vuelve a
  /// calcular una sola vez y los guarda. Los streams de Firestore
  /// entregan una lista nueva cada vez que llega un cambio, así que
  /// comparar por identidad alcanza para saber si hay datos nuevos.
  _HomeInsights _resolveInsights(
    List<PlayerStatEntry> statEntries,
    List<Player> activePlayers,
    Player? me,
    AuthController auth,
    bool isGuest,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cached = _insights;
    if (cached != null &&
        identical(statEntries, _insightsEntries) &&
        identical(activePlayers, _insightsPlayers) &&
        me?.id == _insightsMeId &&
        isGuest == _insightsIsGuest &&
        today == _insightsDay) {
      return cached;
    }

    // Un solo recorrido de la historia para todo lo que viene después,
    // en vez de uno por jugador y por mensaje.
    final index = StatEntryIndex(statEntries);
    final fresh = _HomeInsights(
      // Quien entra sin cuenta juega suelto, sin liga ni competencia
      // real con nadie más — no tiene sentido hablarle de "quién va
      // ganando" ni de hitos de la liga.
      championMessages: isGuest
          ? const <String>[]
          : _championMessages(statEntries, index, activePlayers, me, auth),
      notifications: _buildNotifications(
        me,
        activePlayers,
        statEntries,
        index,
        auth,
        isGuest,
      ),
    );

    _insights = fresh;
    _insightsEntries = statEntries;
    _insightsPlayers = activePlayers;
    _insightsMeId = me?.id;
    _insightsIsGuest = isGuest;
    _insightsDay = today;
    return fresh;
  }

  List<_Notification> _buildNotifications(
    Player? me,
    List<Player> allPlayers,
    List<PlayerStatEntry> statEntries,
    StatEntryIndex index,
    AuthController auth,
    bool isGuest,
  ) {
    final notifications = <_Notification>[];
    final now = DateTime.now();

    // Quien entra sin cuenta juega suelto, sin liga ni competencia real
    // con nadie más — todo lo de "quién va ganando" o campeón del mes
    // solo tiene sentido para la familia registrada.
    if (!isGuest) {
      // Campeón del mes anterior: se avisa durante los primeros días del
      // mes nuevo, mientras sigue siendo noticia reciente.
      if (now.day <= 5) {
        final previousMonth = DateTime(now.year, now.month - 1);
        final lastMonthWinner = computeMonthlyWinner(
          statEntries,
          allPlayers,
          previousMonth,
        );
        if (lastMonthWinner != null) {
          final label = DateFormat('MMMM', 'es').format(previousMonth);
          notifications.add(
            _Notification(
              icon: Icons.emoji_events_rounded,
              message:
                  '${lastMonthWinner.player.displayName} se llevó $label '
                  'con ${lastMonthWinner.wins} victorias. ¡A celebrar!',
            ),
          );
        }
      }

      // Competencia reñida: si los dos que más ganan este mes están a lo
      // sumo a 1 victoria de diferencia, se avisa. Solo cuenta a
      // jugadores activos (si alguien quedó inactivo, no debe seguir
      // apareciendo como si todavía estuviera compitiendo).
      final activeIds = allPlayers.map((p) => p.id).toSet();
      final currentMonthWins = <String, int>{};
      for (final e in statEntries) {
        if (!e.isWin) continue;
        if (e.createdAt.year != now.year || e.createdAt.month != now.month) {
          continue;
        }
        if (!activeIds.contains(e.playerId)) continue;
        currentMonthWins[e.playerId] = (currentMonthWins[e.playerId] ?? 0) + 1;
      }
      final ranked = currentMonthWins.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (ranked.length >= 2 &&
          ranked[1].value > 0 &&
          ranked[0].value - ranked[1].value <= 1) {
        final nameA = allPlayers
            .firstWhere((p) => p.id == ranked[0].key)
            .displayName;
        final nameB = allPlayers
            .firstWhere((p) => p.id == ranked[1].key)
            .displayName;
        notifications.add(
          _Notification(
            icon: Icons.bolt_rounded,
            message: '¡Reñida competencia este mes entre $nameA y $nameB!',
          ),
        );
      }
    }

    // Ánimo: si todavía no eres quien más gana este mes, un empujoncito.
    final currentMonthWinner = computeMonthlyWinner(
      statEntries,
      allPlayers,
      DateTime(now.year, now.month),
    );
    if (me != null &&
        (currentMonthWinner == null || currentMonthWinner.player.id != me.id)) {
      notifications.add(
        const _Notification(
          icon: Icons.rocket_launch_rounded,
          message: 'Todavía vas a tiempo de ponerte de primero este mes.',
        ),
      );
    }

    if (me != null) {
      // De más nueva a más vieja, así que la primera ganada que aparezca
      // es la más reciente — mismo criterio que antes, pero sin volver a
      // filtrar y ordenar la historia completa.
      final myHistory = index.forPlayer(me.id);
      final myTotalWins = index.totalWins(me.id);
      PlayerStatEntry? lastWin;
      for (final e in myHistory) {
        if (e.isWin) {
          lastWin = e;
          break;
        }
      }
      if (lastWin != null) {
        final daysSince = DateTime.now().difference(lastWin.createdAt).inDays;
        if (daysSince <= 7) {
          notifications.add(
            const _Notification(
              icon: Icons.emoji_events_rounded,
              message: '¡Ganaste una partida esta semana! Sigue así.',
            ),
          );
        } else {
          notifications.add(
            _Notification(
              icon: Icons.emoji_events_rounded,
              message:
                  'Ya llevas $myTotalWins victoria'
                  '${myTotalWins == 1 ? '' : 's'} en la liga.',
            ),
          );
        }
      }

      // Si lo último que se le registró fue una perdida reciente, un
      // chistecito personal en vez de puro ánimo serio.
      final mostRecent = index.mostRecent(me.id);
      if (mostRecent != null && !mostRecent.isWin) {
        final daysSinceLoss = now.difference(mostRecent.createdAt).inDays;
        if (daysSinceLoss <= 2) {
          final pick =
              _kRoastMessages[now.millisecondsSinceEpoch %
                      _kRoastMessages.length]
                  .replaceAll('{name}', me.displayName);
          notifications.add(
            _Notification(icon: Icons.mood_bad_rounded, message: pick),
          );
        }
      }
    }

    final creationTime = auth.currentUser?.creationTime;
    if (creationTime != null) {
      final daysSince = DateTime.now().difference(creationTime).inDays;
      if (daysSince < 1) {
        notifications.add(
          const _Notification(
            icon: Icons.waving_hand_rounded,
            message: '¡Bienvenido a Kapicua! Que gane el mejor.',
          ),
        );
      } else if (daysSince >= 30) {
        notifications.add(
          _Notification(
            icon: Icons.celebration_rounded,
            message: '¡Llevas $daysSince días jugando en Kapicua!',
          ),
        );
      }
    }

    // Chismes de la liga: le llegan a todos, no solo al jugador vinculado.
    // No aplica a quien entra sin cuenta (no hay "liga" de la que
    // chismear).
    if (!isGuest) {
      for (final player in allPlayers) {
        final streak = index.currentLossStreak(player.id);
        if (streak >= 3) {
          notifications.add(
            _Notification(
              icon: Icons.trending_down_rounded,
              message:
                  '¡${player.displayName} va en una lisa de $streak '
                  'partidas seguidas!',
            ),
          );
        }
      }
    }

    return notifications;
  }

  void _showNotifications(
    BuildContext context,
    Player? me,
    List<Player> allPlayers,
    List<PlayerStatEntry> statEntries,
    AuthController auth,
    bool isGuest,
  ) {
    // Ya calculadas al dibujar Inicio (para saber si mostrar el puntito
    // rojo): esto reusa ese mismo resultado en vez de recorrer toda la
    // historia de la liga otra vez al abrir el panel.
    final notifications = _resolveInsights(
      statEntries,
      allPlayers,
      me,
      auth,
      isGuest,
    ).notifications;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notificaciones',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: context.homeTextColor,
                ),
              ),
              const SizedBox(height: 16),
              if (notifications.isEmpty)
                Text(
                  'No tienes notificaciones nuevas por ahora.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: context.homeMutedColor,
                  ),
                )
              else
                for (final n in notifications)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: _kPrimaryGreen.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(n.icon, size: 18, color: _kPrimaryGreen),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              n.message,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                color: context.homeTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// Arma los mensajes del carrusel de Inicio: el campeón del mes pasado
  /// (solo los primeros 7 días del mes nuevo, para celebrarlo mientras es
  /// noticia reciente), quién tiene el mejor porcentaje este mes, un
  /// mensaje personalizado, la racha de quien ve la app, comparaciones
  /// con el líder, un hito de la liga y el aniversario de la cuenta.
  List<String> _championMessages(
    List<PlayerStatEntry> entries,
    StatEntryIndex index,
    List<Player> players,
    Player? me,
    AuthController auth,
  ) {
    final messages = <String>[];
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);

    if (now.day <= 7) {
      final lastMonth = DateTime(now.year, now.month - 1);
      final lastWinner = computeMonthlyWinner(entries, players, lastMonth);
      if (lastWinner != null) {
        messages.add(
          'El mes pasado se lo llevó ${lastWinner.player.displayName}',
        );
      }
      final lastSecondPlace = computeMonthlySecondPlace(
        entries,
        players,
        lastMonth,
      );
      if (lastSecondPlace != null) {
        messages.add(
          'El subcampeón del mes pasado fue '
          '${lastSecondPlace.player.displayName} 🥈',
        );
      }
    }

    // computeMonthlyPercentageLeader siempre devuelve "alguien" arriba
    // aunque nadie haya jugado todavía este mes (cae en el primero de la
    // lista con 0-0) — sin este chequeo, apenas empieza el mes ya
    // aparecía un "líder" y mensajes de empate/diferencia inventados.
    final hasActivityThisMonth = entries.any(
      (e) => e.createdAt.year == now.year && e.createdAt.month == now.month,
    );
    final leader = hasActivityThisMonth
        ? computeMonthlyPercentageLeader(entries, players, thisMonth)
        : null;
    if (leader != null) {
      final isMeLeading = me != null && leader.player.id == me.id;
      messages.add(
        isMeLeading
            ? '¡Vas de primero este mes! No aflojes'
            : '${leader.player.displayName} va de primero este mes. '
                  'Dale que el próximo puedes ser tú.',
      );
    }

    // Racha personal, comparación directa y diferencia chica con el
    // líder: solo tienen sentido para quien tiene cuenta vinculada.
    if (me != null) {
      final myStreak = index.currentWinStreak(me.id);
      if (myStreak >= 2) {
        messages.add(
          'Llevas $myStreak ganadas seguidas, tu mejor racha del mes.',
        );
      }

      if (leader != null && leader.player.id != me.id) {
        final winsThisMonth = <String, int>{};
        for (final e in entries) {
          if (!e.isWin) continue;
          if (e.createdAt.year != now.year || e.createdAt.month != now.month) {
            continue;
          }
          winsThisMonth[e.playerId] = (winsThisMonth[e.playerId] ?? 0) + 1;
        }
        final myWins = winsThisMonth[me.id] ?? 0;
        final gap = leader.wins - myWins;
        if (gap == 0) {
          messages.add(
            'Vas empatado con ${leader.player.displayName} este mes.',
          );
        } else if (gap >= 1 && gap <= 3) {
          messages.add(
            'Solo te faltan $gap ganada${gap == 1 ? '' : 's'} para '
            'alcanzar a ${leader.player.displayName}.',
          );
        }
      }
    }

    // Hito de la liga: ganadas/perdidas registradas este mes (se reinicia
    // al empezar un mes nuevo).
    final entriesThisMonth = entries
        .where(
          (e) => e.createdAt.year == now.year && e.createdAt.month == now.month,
        )
        .length;
    if (entriesThisMonth >= 10) {
      messages.add('Ya van $entriesThisMonth partidas jugadas este mes.');
    }

    // Aniversario de la cuenta (cada mes cumplido, en el mismo día).
    final creationTime = auth.currentUser?.creationTime;
    if (creationTime != null) {
      var totalMonths =
          (now.year - creationTime.year) * 12 +
          (now.month - creationTime.month);
      if (now.day < creationTime.day) totalMonths--;
      if (totalMonths >= 1 && now.day == creationTime.day) {
        if (totalMonths % 12 == 0) {
          final years = totalMonths ~/ 12;
          messages.add(
            'Hoy se cumplen $years año${years == 1 ? '' : 's'} jugando '
            'en Kapicua.',
          );
        } else {
          messages.add(
            'Hoy se cumplen $totalMonths mes${totalMonths == 1 ? '' : 'es'} '
            'jugando en Kapicua.',
          );
        }
      }
    }

    return messages;
  }
}

/// Lo que Inicio saca de recorrer la historia de la liga: se calcula de
/// una sola vez y se reusa mientras los datos no cambien.
class _HomeInsights {
  final List<String> championMessages;
  final List<_Notification> notifications;

  const _HomeInsights({
    required this.championMessages,
    required this.notifications,
  });
}

/// Recuadro destacado en Inicio que rota solo entre varios mensajes
/// (campeón del mes pasado, quién tiene mejor porcentaje, mensaje
/// personalizado) cada pocos segundos, en vez de mostrar un solo dato
/// fijo.
/// Tarjeta de la liga: cuántos jugadores activos hay y el atajo para
/// agregar uno. Va justo debajo del encabezado.
class _PlayersCard extends StatelessWidget {
  final int totalPlayers;
  final VoidCallback onAddPlayer;

  const _PlayersCard({required this.totalPlayers, required this.onAddPlayer});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: _homeCardDecoration(context),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: context.lightGreenBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.groups_rounded,
              size: 24,
              color: _kPrimaryGreen,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$totalPlayers',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 28,
                    height: 1.05,
                    color: context.homeTextColor,
                  ),
                ),
                // Se encoge sola antes que partirse en dos líneas: a
                // 360 y 390 px "Jugadores registrados" no cabía y
                // desbalanceaba la tarjeta.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Jugadores registrados',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: context.homeMutedColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Aire entre el texto y el botón: sin esto "Jugadores
          // registrados" quedaba pegado al borde de "Agregar".
          const SizedBox(width: 12),
          _ScaleOnTap(
            onTap: onAddPlayer,
            // Se ajusta al contenido (en vez de un ancho fijo) para que
            // no se coma el espacio de la columna de la izquierda en
            // teléfonos angostos.
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: _kPrimaryGreen,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 19),
                    SizedBox(width: 5),
                    Text(
                      'Agregar',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChampionCarousel extends StatefulWidget {
  final List<String> messages;

  const _ChampionCarousel({required this.messages});

  @override
  State<_ChampionCarousel> createState() => _ChampionCarouselState();
}

class _ChampionCarouselState extends State<_ChampionCarousel> {
  int _index = 0;
  Timer? _timer;
  late List<String> _order = _shuffled(widget.messages);

  List<String> _shuffled(List<String> input) => [...input]..shuffle();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Si en el sistema está activado "reducir movimiento", el mensaje
    // deja de rotar solo y se queda quieto en el primero: esa opción
    // existe justo para que nada cambie en pantalla sin que la persona
    // lo pida.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= _newTimer();
    }
  }

  @override
  void didUpdateWidget(covariant _ChampionCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Solo se vuelve a barajar si el contenido realmente cambió (no en
    // cada actualización de Firestore), para no interrumpir la rotación.
    if (widget.messages.join('|') != oldWidget.messages.join('|')) {
      _order = _shuffled(widget.messages);
      _index = 0;
    }
  }

  Timer _newTimer() {
    return Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || _order.isEmpty) return;
      setState(() => _index = (_index + 1) % _order.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _order.isEmpty
        ? 'Aún sin datos este mes'
        : _order[_index % _order.length];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.lightGreenBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              child: Text(
                text,
                key: ValueKey(text),
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  color: context.homeTextColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Icon(
            Icons.emoji_events_rounded,
            size: 52,
            color: _kSecondaryGreen,
          ),
        ],
      ),
    );
  }
}

class _ActiveGameCard extends StatelessWidget {
  final int targetScore;
  final String teamAName;
  final String teamBName;
  final VoidCallback onTap;

  const _ActiveGameCard({
    required this.targetScore,
    required this.teamAName,
    required this.teamBName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _ScaleOnTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        decoration: BoxDecoration(
          color: _kPrimaryGreen,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _kPrimaryGreen.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.play_circle_fill_rounded,
              color: Colors.white,
              size: 26,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    teamAName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: Colors.white,
                    ),
                  ),
                  const Text(
                    'vs',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: Colors.white70,
                    ),
                  ),
                  Text(
                    teamBName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Meta: $targetScore puntos',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsGrid extends StatelessWidget {
  final VoidCallback onAddPlayer;
  final VoidCallback onNewGame;
  final VoidCallback onHistory;
  final VoidCallback onPlayers;
  final GlobalKey? newGameKey;
  final GlobalKey? addPlayerKey;
  final GlobalKey? historyKey;
  final GlobalKey? playersKey;

  const _QuickActionsGrid({
    required this.onAddPlayer,
    required this.onNewGame,
    required this.onHistory,
    required this.onPlayers,
    this.newGameKey,
    this.addPlayerKey,
    this.historyKey,
    this.playersKey,
  });

  @override
  Widget build(BuildContext context) {
    // Alto fijo en vez de proporción: con childAspectRatio la altura
    // dependía del ancho de la pantalla, y en los teléfonos anchos las
    // tarjetas crecían hasta quedar cortadas por la barra de abajo.
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 100,
      ),
      children: [
        _QuickActionButton(
          icon: Icons.add_circle_outline_rounded,
          label: 'Nueva partida',
          onTap: onNewGame,
          showcaseKey: newGameKey,
          showcaseDescription:
              'Así se juega: elige Casa vs Visita (y quiénes juegan en cada '
              'equipo), pon la meta de puntos, y después de cada ronda '
              'anota cuánto sacó cada lado. Puedes editar o borrar una '
              'ronda si te equivocas. Al llegar a la meta, la partida se '
              'guarda sola en el historial y en las estadísticas de cada '
              'jugador.',
        ),
        _QuickActionButton(
          icon: Icons.person_add_alt_1_rounded,
          label: 'Agregar jugador',
          onTap: onAddPlayer,
          showcaseKey: addPlayerKey,
          showcaseDescription: 'Suma jugadores nuevos a la liga.',
        ),
        _QuickActionButton(
          icon: Icons.history_rounded,
          label: 'Historial',
          onTap: onHistory,
          showcaseKey: historyKey,
          showcaseDescription: 'Revisa las partidas que ya se jugaron.',
        ),
        _QuickActionButton(
          icon: Icons.groups_2_rounded,
          label: 'Jugadores',
          onTap: onPlayers,
          showcaseKey: playersKey,
          showcaseDescription: 'Administra a todos los jugadores de la liga.',
        ),
      ],
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final GlobalKey? showcaseKey;
  final String? showcaseDescription;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showcaseKey,
    this.showcaseDescription,
  });

  @override
  Widget build(BuildContext context) {
    return maybeShowcase(
      key: showcaseKey,
      title: label,
      description: showcaseDescription ?? '',
      child: _ScaleOnTap(
        onTap: onTap,
        child: Material(
          // Verde claro, no blanco: en la referencia las acciones
          // rápidas se separan así de las tarjetas de información.
          color: context.lightGreenBg,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 26, color: _kPrimaryGreen),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: context.homeTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Envoltorio reutilizable: reduce ligeramente de tamaño al presionar,
/// para que los botones se sientan táctiles sin exagerar la animación.
class _ScaleOnTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _ScaleOnTap({required this.child, required this.onTap});

  @override
  State<_ScaleOnTap> createState() => _ScaleOnTapState();
}

class _ScaleOnTapState extends State<_ScaleOnTap> {
  double _scale = 1;

  void _setScale(double value) {
    if (widget.onTap == null) return;
    setState(() => _scale = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _setScale(0.96),
      onTapUp: (_) => _setScale(1),
      onTapCancel: () => _setScale(1),
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _Notification {
  final IconData icon;
  final String message;

  const _Notification({required this.icon, required this.message});
}
