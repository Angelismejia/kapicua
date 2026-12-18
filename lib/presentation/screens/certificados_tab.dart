import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/guest_session.dart';
import '../../domain/entities/player.dart';
import '../../domain/entities/player_stat_entry.dart';
import '../../domain/repositories/monthly_override_repository.dart';
import '../../domain/repositories/player_repository.dart';
import '../../domain/repositories/stats_repository.dart';
import '../../domain/usecases/monthly_winner.dart';
import '../controllers/auth_controller.dart';
import '../widgets/kapicua_ui.dart';
import '../widgets/manual_certificate_dialog.dart';
import '../widgets/month_selector.dart';
import '../widgets/monthly_winner_card.dart';
import 'certificate_screen.dart';

/// Todos los meses (ya terminados) que este jugador ganó, sin importar
/// cuál mes esté seleccionado en el calendario de arriba — para que su
/// historial de certificados se vea completo siempre, no solo el mes
/// que esté mirando en ese momento. Incluye tanto los meses con ganadas
/// reales como los ganadores viejos puestos a mano por un admin.
List<MonthlyWinnerResult> _myWonMonths(
  List<PlayerStatEntry> entries,
  List<Player> players,
  Player me,
  Map<String, Map<String, dynamic>> overrides,
) {
  final months = <DateTime>{};
  for (final e in entries) {
    months.add(DateTime(e.createdAt.year, e.createdAt.month));
  }
  final won = <MonthlyWinnerResult>[];
  final wonMonthKeys = <String>{};
  for (final month in months) {
    final leader = computeMonthlyLeaderOrFallback(entries, players, month);
    if (leader != null && leader.isMonthOver && leader.player.id == me.id) {
      won.add(leader);
      wonMonthKeys.add(
        '${month.year}-${month.month.toString().padLeft(2, '0')}',
      );
    }
  }

  // Meses viejos sin ninguna ganada/perdida registrada, pero con un
  // ganador declarado a mano por un admin.
  overrides.forEach((monthKey, data) {
    if (wonMonthKeys.contains(monthKey)) return;
    if (data['playerId'] != me.id) return;
    final parts = monthKey.split('-');
    if (parts.length != 2) return;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null) return;
    won.add(
      MonthlyWinnerResult(
        player: me,
        month: DateTime(year, month),
        wins: (data['wins'] as num?)?.toInt() ?? 0,
        losses: (data['losses'] as num?)?.toInt() ?? 0,
      ),
    );
  });

  won.sort((a, b) => b.month.compareTo(a.month));
  return won;
}

/// Igual que [_myWonMonths] pero para los meses en que este jugador quedó
/// de segundo lugar (subcampeón), incluyendo tanto meses con datos reales
/// como subcampeones viejos puestos a mano por un admin.
List<MonthlyWinnerResult> _mySecondPlaceMonths(
  List<PlayerStatEntry> entries,
  List<Player> players,
  Player me,
  Map<String, Map<String, dynamic>> overrides,
) {
  final months = <DateTime>{};
  for (final e in entries) {
    months.add(DateTime(e.createdAt.year, e.createdAt.month));
  }
  final result = <MonthlyWinnerResult>[];
  final resultMonthKeys = <String>{};
  for (final month in months) {
    final second = computeMonthlySecondPlace(entries, players, month);
    if (second != null && second.isMonthOver && second.player.id == me.id) {
      result.add(second);
      resultMonthKeys.add(
        '${month.year}-${month.month.toString().padLeft(2, '0')}',
      );
    }
  }

  overrides.forEach((monthKey, data) {
    if (resultMonthKeys.contains(monthKey)) return;
    if (data['secondPlacePlayerId'] != me.id) return;
    final parts = monthKey.split('-');
    if (parts.length != 2) return;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null) return;
    result.add(
      MonthlyWinnerResult(
        player: me,
        month: DateTime(year, month),
        wins: (data['secondPlaceWins'] as num?)?.toInt() ?? 0,
        losses: (data['secondPlaceLosses'] as num?)?.toInt() ?? 0,
      ),
    );
  });

  result.sort((a, b) => b.month.compareTo(a.month));
  return result;
}

void _showSetOverrideDialog(
  BuildContext context,
  MonthlyOverrideRepository overrides,
  List<Player> players,
  DateTime month, {
  Player? currentPlayer,
  int currentWins = 1,
  int currentLosses = 0,
  Player? currentSecondPlace,
  int currentSecondPlaceWins = 1,
  int currentSecondPlaceLosses = 0,
}) {
  Player? selected =
      currentPlayer ?? (players.isNotEmpty ? players.first : null);
  final winsController = TextEditingController(text: '$currentWins');
  final lossesController = TextEditingController(text: '$currentLosses');

  var setSecondPlace = currentSecondPlace != null;
  Player? selectedSecondPlace = currentSecondPlace;
  final secondWinsController = TextEditingController(
    text: '$currentSecondPlaceWins',
  );
  final secondLossesController = TextEditingController(
    text: '$currentSecondPlaceLosses',
  );

  showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: Text(
          currentPlayer == null
              ? 'Establecer ganador de este mes'
              : 'Corregir ganador de este mes',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Para meses sin ninguna ganada o perdida registrada (ej. '
                'antes de usar la app). Elige quién ganó y sus estadísticas.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Player>(
                initialValue: selected,
                decoration: const InputDecoration(labelText: 'Campeón'),
                items: players
                    .map(
                      (p) =>
                          DropdownMenuItem(value: p, child: Text(p.fullName)),
                    )
                    .toList(),
                onChanged: (p) => setState(() => selected = p),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: winsController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Ganadas'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: lossesController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Perdidas'),
              ),
              const Divider(height: 32),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('También establecer subcampeón'),
                value: setSecondPlace,
                onChanged: (v) => setState(() => setSecondPlace = v ?? false),
              ),
              if (setSecondPlace) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<Player>(
                  initialValue: selectedSecondPlace,
                  decoration: const InputDecoration(labelText: 'Subcampeón'),
                  items: players
                      .map(
                        (p) =>
                            DropdownMenuItem(value: p, child: Text(p.fullName)),
                      )
                      .toList(),
                  onChanged: (p) => setState(() => selectedSecondPlace = p),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: secondWinsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Ganadas'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: secondLossesController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Perdidas'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: selected == null
                ? null
                : () async {
                    final wins = int.tryParse(winsController.text.trim()) ?? 0;
                    final losses =
                        int.tryParse(lossesController.text.trim()) ?? 0;
                    final wantsSecondPlace =
                        setSecondPlace && selectedSecondPlace != null;
                    final secondWins = int.tryParse(
                      secondWinsController.text.trim(),
                    );
                    final secondLosses = int.tryParse(
                      secondLossesController.text.trim(),
                    );
                    Navigator.pop(dialogContext);
                    try {
                      await overrides.setMonthlyOverride(
                        month,
                        selected!.id,
                        wins,
                        losses,
                        secondPlacePlayerId: wantsSecondPlace
                            ? selectedSecondPlace!.id
                            : null,
                        secondPlaceWins: secondWins,
                        secondPlaceLosses: secondLosses,
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('No se pudo guardar: $e')),
                      );
                    }
                  },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

class CertificadosTab extends StatefulWidget {
  const CertificadosTab({super.key});

  @override
  State<CertificadosTab> createState() => _CertificadosTabState();
}

/// Frases cuando vas de primero este mes. Se elige una al azar cada vez
/// que se entra a la pantalla, para que no se sienta repetitivo.
const _kLeaderMessages = [
  '¡Vas de primero este mes! Ahora toca defender el puesto.',
  'El liderato es tuyo — que no te lo quiten tan fácil.',
  'Sigues arriba. Todos quieren tu puesto, no lo sueltes.',
  'De primero y con todo. Mantén el ritmo hasta que se acabe el mes.',
];

/// Frases cuando estás cerca del que va ganando (a pocas ganadas).
const _kCloseMessages = [
  'Estás cerca del primer lugar — una buena racha y te pones arriba.',
  'No estás lejos de la punta. Unas ganadas más y volteas esto.',
  'El primer puesto está al alcance. Ve por él.',
  'Todavía puedes voltear esto antes de que se acabe el mes.',
];

/// Frases generales para cuando vas más atrás o recién empiezas el mes.
const _kBehindMessages = [
  'Todavía queda mes por delante — dale que esto se puede voltear.',
  'No importa cómo empiezas el mes, importa cómo lo terminas.',
  'Cada partida es una oportunidad de subir en la tabla.',
  'El dominó da muchas vueltas — hoy vas abajo, el mes que viene puedes ser el campeón.',
  'Sigue jugando, todavía hay tiempo de remontar.',
];

class _CertificadosTabState extends State<CertificadosTab> {
  late DateTime _selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );

  // Se elige una sola vez por visita a la pantalla (no en cada rebuild,
  // que pasaría seguido por los streams de Firestore), para que el
  // mensaje se sienta estable mientras se está viendo, pero cambie la
  // próxima vez que se entre a Certificados.
  final int _messageSeed = DateTime.now().microsecondsSinceEpoch;

  String _pickMessage(List<String> pool) => pool[_messageSeed % pool.length];

  // Guardados una sola vez (o solo cuando cambia el mes) en vez de
  // llamarse dentro de build(): así, cualquier otro rebuild de esta
  // pantalla no desconecta y vuelve a conectar los mismos listeners de
  // Firestore.
  late final Stream<List<Player>> _playersStream;
  late final Stream<List<PlayerStatEntry>> _entriesStream;
  late final Stream<Map<String, Map<String, dynamic>>> _allOverridesStream;
  late Stream<Map<String, dynamic>?> _overrideStream;

  @override
  void initState() {
    super.initState();
    _playersStream = context.read<PlayerRepository>().watchAllPlayers();
    _entriesStream = context.read<StatsRepository>().watchAllStatEntries();
    final overridesRepo = context.read<MonthlyOverrideRepository>();
    _allOverridesStream = overridesRepo.watchAllMonthlyOverrides();
    _overrideStream = overridesRepo.watchMonthlyOverride(_selectedMonth);
  }

  void _changeMonth(DateTime month) {
    setState(() {
      _selectedMonth = month;
      _overrideStream = context
          .read<MonthlyOverrideRepository>()
          .watchMonthlyOverride(month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final isAdmin = auth.isAdmin;
    // El invitado juega en su propio espacio: ahí los certificados son
    // suyos y se los arma él, sin ser administrador de nada.
    final isGuest = context.read<GuestSession>().isGuest;

    return Scaffold(
      backgroundColor: context.kFondo,
      body: Column(
        children: [
          const KEncabezado(
            titulo: 'Certificados',
          ),
          Expanded(
            child: StreamBuilder<List<Player>>(
              stream: _playersStream,
              builder: (context, playersSnap) {
                // Esta pantalla vuelve a empezar de cero cada vez que se
                // visita (para resetear al mes actual), así que mientras no ha
                // llegado ni un solo dato todavía se muestra cargando en vez
                // de la lista vacía — si no, se ve un parpadeo raro al
                // cambiar de pestaña.
                if (!playersSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final players = playersSnap.data ?? [];

                Player? me;
                for (final p in players) {
                  if (p.authUid == auth.currentUser?.uid) me = p;
                }

                return StreamBuilder<List<PlayerStatEntry>>(
                  stream: _entriesStream,
                  builder: (context, entriesSnap) {
                    if (!entriesSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final entries = entriesSnap.data ?? [];

                    // Si el mes no tiene ni una sola ganada o perdida registrada
                    // (ej. un mes anterior a que se empezara a usar la app), no
                    // se inventa un líder: no hay nada que mostrar, a menos que
                    // un admin haya declarado un ganador a mano para ese mes.
                    // El "siempre hay alguien arriba" solo aplica a un mes que
                    // sí se está jugando (aunque nadie tenga una ganada aún).
                    final hasActivityThisMonth = entries.any(
                      (e) =>
                          e.createdAt.year == _selectedMonth.year &&
                          e.createdAt.month == _selectedMonth.month,
                    );

                    return StreamBuilder<Map<String, dynamic>?>(
                      stream: _overrideStream,
                      builder: (context, overrideSnap) {
                        final override = overrideSnap.data;

                        MonthlyWinnerResult? leader;
                        if (hasActivityThisMonth) {
                          leader = computeMonthlyLeaderOrFallback(
                            entries,
                            players,
                            _selectedMonth,
                          );
                        } else if (override != null) {
                          final overridePlayer = players
                              .where((p) => p.id == override['playerId'])
                              .cast<Player?>()
                              .firstWhere((_) => true, orElse: () => null);
                          if (overridePlayer != null) {
                            leader = MonthlyWinnerResult(
                              player: overridePlayer,
                              month: _selectedMonth,
                              wins: (override['wins'] as num?)?.toInt() ?? 0,
                              losses:
                                  (override['losses'] as num?)?.toInt() ?? 0,
                            );
                          }
                        }
                        final isMeTheLeader =
                            leader != null &&
                            me != null &&
                            leader.player.id == me.id;

                        // El subcampeón puesto a mano por un admin para un mes sin
                        // datos reales (mismo patrón que el campeón manual).
                        final overrideSecondPlaceId =
                            override?['secondPlacePlayerId'] as String?;
                        final overrideSecondPlacePlayer =
                            overrideSecondPlaceId == null
                            ? null
                            : players
                                  .where((p) => p.id == overrideSecondPlaceId)
                                  .cast<Player?>()
                                  .firstWhere((_) => true, orElse: () => null);

                        MonthlyWinnerResult? secondPlace;
                        if (hasActivityThisMonth) {
                          secondPlace = computeMonthlySecondPlace(
                            entries,
                            players,
                            _selectedMonth,
                          );
                        } else if (overrideSecondPlacePlayer != null) {
                          secondPlace = MonthlyWinnerResult(
                            player: overrideSecondPlacePlayer,
                            month: _selectedMonth,
                            wins:
                                (override?['secondPlaceWins'] as num?)
                                    ?.toInt() ??
                                0,
                            losses:
                                (override?['secondPlaceLosses'] as num?)
                                    ?.toInt() ??
                                0,
                          );
                        }

                        // En qué puesto voy de verdad este mes, con el
                        // mismo criterio con el que se decide el campeón
                        // (porcentaje, no ganadas sueltas). Antes esto se
                        // deducía restando ganadas al líder, y con 12-5
                        // arriba y 11-6 tuyo la resta daba 1: te decía que
                        // estabas cerca del primer puesto aunque fueras
                        // último de la tabla.
                        final tablaDelMes = computeMonthlyRanking(
                          entries,
                          players,
                          _selectedMonth,
                        );
                        final indiceMio = me == null
                            ? -1
                            : tablaDelMes.indexWhere(
                                (f) => f.player.id == me!.id,
                              );
                        final int? miPuesto = indiceMio < 0
                            ? null
                            : indiceMio + 1;
                        final cuantosEnTabla = tablaDelMes.length;

                        return StreamBuilder<Map<String, Map<String, dynamic>>>(
                          stream: _allOverridesStream,
                          builder: (context, allOverridesSnap) {
                            final allOverrides = allOverridesSnap.data ?? {};
                            final overridesRepo = context
                                .read<MonthlyOverrideRepository>();

                            return ListView(
                              padding: EdgeInsets.fromLTRB(
                                20,
                                16,
                                20,
                                24 + MediaQuery.paddingOf(context).bottom,
                              ),
                              children: [
                                MonthSelector(
                                  month: _selectedMonth,
                                  onChanged: _changeMonth,
                                ),
                                const SizedBox(height: 20),
                                ..._buildChampionSection(
                                  isAdmin,
                                  leader,
                                  secondPlace,
                                  isMeTheLeader,
                                  miPuesto,
                                  cuantosEnTabla,
                                  players.isEmpty,
                                  !hasActivityThisMonth && override == null,
                                  !hasActivityThisMonth && override != null,
                                  () => _showSetOverrideDialog(
                                    context,
                                    overridesRepo,
                                    players,
                                    _selectedMonth,
                                  ),
                                  () => _showSetOverrideDialog(
                                    context,
                                    overridesRepo,
                                    players,
                                    _selectedMonth,
                                    currentPlayer: leader?.player,
                                    currentWins: leader?.wins ?? 1,
                                    currentLosses: leader?.losses ?? 0,
                                    currentSecondPlace:
                                        overrideSecondPlacePlayer,
                                    currentSecondPlaceWins:
                                        (override?['secondPlaceWins'] as num?)
                                            ?.toInt() ??
                                        1,
                                    currentSecondPlaceLosses:
                                        (override?['secondPlaceLosses'] as num?)
                                            ?.toInt() ??
                                        0,
                                  ),
                                  () => overridesRepo.clearMonthlyOverride(
                                    _selectedMonth,
                                  ),
                                ),
                                if (isAdmin && secondPlace != null) ...[
                                  const SizedBox(height: 12),
                                  _SecondPlaceCard(
                                    result: secondPlace,
                                    monthLabel: DateFormat(
                                      'MMMM yyyy',
                                      'es',
                                    ).format(_selectedMonth),
                                  ),
                                ],
                                if (isAdmin || isGuest) ...[
                                  const SizedBox(height: 22),
                                  KTarjetaAccion(
                                    icono: Icons.edit_document,
                                    titulo: 'Certificado manual',
                                    descripcion:
                                        'Con cualquier nombre, mes o puntaje.',
                                    textoBoton: 'Crear',
                                    onTap: () => showManualCertificateDialog(
                                      context,
                                      players,
                                    ),
                                  ),
                                ],
                                if (me != null) ...[
                                  ..._buildMyCertificateHistory(
                                    _myWonMonths(
                                      entries,
                                      players,
                                      me,
                                      allOverrides,
                                    ),
                                  ),
                                  ..._buildMySecondPlaceHistory(
                                    _mySecondPlaceMonths(
                                      entries,
                                      players,
                                      me,
                                      allOverrides,
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildChampionSection(
    bool isAdmin,
    MonthlyWinnerResult? leader,
    MonthlyWinnerResult? secondPlace,
    bool isMeTheLeader,
    int? miPuesto,
    int cuantosEnTabla,
    bool noPlayers,
    bool canSetOverride,
    bool isManualOverride,
    VoidCallback onSetOverride,
    VoidCallback onEditOverride,
    VoidCallback onClearOverride,
  ) {
    if (leader == null) {
      if (noPlayers) {
        return const [
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Agrega jugadores a la liga para ver certificados.'),
            ),
          ),
        ];
      }
      // Mes sin ninguna actividad registrada: no se inventa nada, pero un
      // admin puede declarar a mano quién ganó (ej. antes de usar la app).
      if (isAdmin && canSetOverride) {
        return [
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_calendar_outlined),
            label: const Text('Establecer ganador de este mes'),
            onPressed: onSetOverride,
          ),
        ];
      }
      return const [];
    }

    final label = DateFormat('MMMM yyyy', 'es').format(_selectedMonth);

    // Mensaje personal ("vas ganando", "te falta poco", "todavía hay
    // tiempo"...) solo tiene sentido mientras el mes sigue en juego. Ya
    // cerrado el mes, no hay nada que "voltear" — solo se informa quién
    // ganó (y el subcampeón, si hay), sin animar a remontar algo que ya
    // pasó.
    final subcampeonTexto = leader.isMonthOver && secondPlace != null
        ? 'El subcampeón de $label fue ${secondPlace.player.displayName}.'
        : null;
    // El puesto va primero y con todas las letras: la frase que sigue
    // es de ánimo, pero el dato es el dato y así no puede sonar a
    // mentira. Si no he jugado nada este mes no salgo en la tabla y no
    // se dice ningún puesto.
    final puestoTexto = (miPuesto == null || cuantosEnTabla < 2)
        ? null
        : 'Este mes vas en el puesto $miPuesto de $cuantosEnTabla.';

    final String? frase;
    if (leader.isMonthOver) {
      frase = null;
    } else if (isMeTheLeader) {
      frase = _pickMessage(_kLeaderMessages);
    } else if (miPuesto == 2) {
      frase = _pickMessage(_kCloseMessages);
    } else {
      frase = _pickMessage(_kBehindMessages);
    }

    final personalText = frase == null
        ? null
        : (puestoTexto == null ? frase : '$puestoTexto $frase');

    return [
      // Provisional contra oficial, de un vistazo: antes era una línea
      // de texto gris encima de la tarjeta y se leía como relleno.
      Align(
        alignment: Alignment.centerLeft,
        child: leader.isMonthOver
            ? const KEtiqueta(
                'Resultado oficial',
              )
            : KEtiqueta(
                'Provisional, el mes sigue',
                icono: Icons.hourglass_bottom_rounded,
                fondo: const Color(0x1FD6B46A),
                color: context.esOscuro
                    ? const Color(0xFFE0C486)
                    : const Color(0xFF8A6B22),
              ),
      ),
      const SizedBox(height: 10),
      MonthlyWinnerCard(
        result: leader,
        canGenerate: isAdmin,
        isMe: isMeTheLeader,
      ),
      if (isAdmin && isManualOverride) ...[
        const SizedBox(height: 12),
        Text(
          'Este ganador se puso a mano. Si te equivocaste, corrígelo aquí.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Corregir'),
                onPressed: onEditOverride,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.restart_alt),
                label: const Text('Restablecer'),
                onPressed: onClearOverride,
              ),
            ),
          ],
        ),
      ],
      // Ya no se repite "el ganador de X fue Y": eso lo dice la
      // tarjeta de arriba. Aquí queda solo lo que añade algo — el
      // subcampeón y el mensaje de ánimo mientras el mes sigue.
      if (subcampeonTexto != null || personalText != null) ...[
        const SizedBox(height: 12),
        KTarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subcampeonTexto != null)
                Text(
                  subcampeonTexto,
                  style: TextStyle(
                    fontFamily: 'DMSans',
                    fontSize: 13.5,
                    height: 1.45,
                    color: context.kTextoSuave,
                  ),
                ),
              if (personalText != null) ...[
                if (subcampeonTexto != null) const SizedBox(height: 8),
                Text(
                  personalText,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    height: 1.4,
                    color: context.kTexto,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ];
  }

  /// Lista de todos los meses ya ganados por el jugador que tiene la
  /// sesión abierta, sin importar el mes que esté seleccionado arriba
  /// en el calendario — su historial completo de certificados. Siempre
  /// se muestra el título, aunque todavía no haya ninguno, para que se
  /// note que la sección existe.
  List<Widget> _buildMyCertificateHistory(List<MonthlyWinnerResult> won) {
    if (won.isEmpty) {
      return [
        const SizedBox(height: 28),
        const KTituloSeccion('Mis certificados'),
        const SizedBox(height: 12),
        const KVacio(
          icono: Icons.workspace_premium_outlined,
          titulo: 'Todavía no has ganado un mes',
          descripcion: 'Cuando ganes uno, su certificado aparecerá aquí.',
        ),
      ];
    }

    return [
      const SizedBox(height: 28),
      const KTituloSeccion('Mis certificados'),
      const SizedBox(height: 12),
      Container(
        decoration: kTarjeta(context),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < won.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.amber,
                ),
                title: Text(
                  'Fuiste el ganador de '
                  '${DateFormat('MMMM yyyy', 'es').format(won[i].month)}',
                ),
                subtitle: Text(
                  '${won[i].wins} ganadas · ${won[i].losses} perdidas · '
                  '${won[i].winPercentage.toStringAsFixed(0)}%',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CertificateScreen(
                      winnerName: won[i].player.fullName,
                      monthLabel: DateFormat(
                        'MMMM yyyy',
                        'es',
                      ).format(won[i].month),
                      totalScore: won[i].certificateScore,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  /// Igual que [_buildMyCertificateHistory] pero para los meses en que
  /// este jugador quedó de subcampeón.
  List<Widget> _buildMySecondPlaceHistory(List<MonthlyWinnerResult> second) {
    if (second.isEmpty) {
      return [
        const SizedBox(height: 28),
        const KTituloSeccion('Mis certificados de subcampeón'),
        const SizedBox(height: 12),
        const KVacio(
          icono: Icons.military_tech_outlined,
          titulo: 'Todavía no has quedado de segundo',
          descripcion: 'Cuando pase, su certificado aparecerá aquí.',
        ),
      ];
    }

    return [
      const SizedBox(height: 28),
      const KTituloSeccion('Mis certificados de subcampeón'),
      const SizedBox(height: 12),
      Container(
        decoration: kTarjeta(context),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < second.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.military_tech_rounded,
                  color: Colors.blueGrey,
                ),
                title: Text(
                  'Fuiste el subcampeón de '
                  '${DateFormat('MMMM yyyy', 'es').format(second[i].month)}',
                ),
                subtitle: Text(
                  '${second[i].wins} ganadas · ${second[i].losses} perdidas · '
                  '${second[i].winPercentage.toStringAsFixed(0)}%',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CertificateScreen(
                      type: CertificateType.runnerUp,
                      winnerName: second[i].player.fullName,
                      monthLabel: DateFormat(
                        'MMMM yyyy',
                        'es',
                      ).format(second[i].month),
                      totalScore: second[i].certificateScore,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

/// Tarjeta para generar el certificado de subcampeón, aparte de la del
/// campeón — mismo estilo simple, sin los mensajes de racha/ánimo que sí
/// tiene el primer lugar.
class _SecondPlaceCard extends StatelessWidget {
  final MonthlyWinnerResult result;
  final String monthLabel;

  const _SecondPlaceCard({required this.result, required this.monthLabel});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Subcampeón de $monthLabel',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              result.player.displayName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              '${result.wins} ganadas · ${result.losses} perdidas · '
              '${result.winPercentage.toStringAsFixed(0)}%',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.military_tech_outlined),
              label: const Text('Generar certificado de subcampeón'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificateScreen(
                    type: CertificateType.runnerUp,
                    winnerName: result.player.fullName,
                    monthLabel: monthLabel,
                    totalScore: result.certificateScore,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
