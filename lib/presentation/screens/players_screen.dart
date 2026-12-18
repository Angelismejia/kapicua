import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/guest_session.dart';
import '../../domain/entities/player.dart';
import '../../domain/repositories/player_repository.dart';
import '../../domain/usecases/delete_player_permanently_usecase.dart';
import '../../domain/usecases/merge_players_usecase.dart';
import '../controllers/auth_controller.dart';
import '../widgets/add_player_dialog.dart';
import '../widgets/kapicua_ui.dart';
import '../widgets/merge_players_dialog.dart';
import '../widgets/photo_viewer.dart';

class PlayersScreen extends StatefulWidget {
  const PlayersScreen({super.key});

  @override
  State<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends State<PlayersScreen> {
  // Guardado una sola vez, como en las demás pantallas. Antes esta era
  // la única que llamaba a watchAllPlayers() dentro de build(), y como
  // también escucha al AuthController (para saber si eres admin), cada
  // aviso de ese controlador creaba un stream nuevo: el StreamBuilder
  // se quedaba otra vez sin datos y volvía a la ruedita. Con varios
  // avisos seguidos, la pestaña Liga no llegaba a abrir nunca.
  late Stream<List<Player>> _playersStream;

  @override
  void initState() {
    super.initState();
    _playersStream = context.read<PlayerRepository>().watchAllPlayers();
  }

  @override
  Widget build(BuildContext context) {
    final players = context.read<PlayerRepository>();
    final isGuest = context.read<GuestSession>().isGuest;
    // Un invitado no es "administrador", pero su espacio es privado y
    // solo suyo — nadie más lo comparte, así que puede manejarlo
    // libremente igual que un admin maneja la liga de la familia.
    final canManage = context.watch<AuthController>().isAdmin || isGuest;

    return StreamBuilder<List<Player>>(
      stream: _playersStream,
      builder: (context, snapshot) {
        final playerList = snapshot.data ?? [];
        return Scaffold(
          backgroundColor: context.kFondo,
          body: Column(
            children: [
              KEncabezado(
                // En la pantalla se llama Jugadores; en la barra de
                // abajo se queda como Liga.
                titulo: 'Jugadores',
                accion: canManage && playerList.length >= 2
                    ? KBotonEncabezado(
                        icono: Icons.merge_type_rounded,
                        tooltip: 'Unificar jugadores duplicados',
                        onTap: () => showMergePlayersDialog(
                          context,
                          context.read<MergePlayersUseCase>(),
                          playerList,
                        ),
                      )
                    : null,
              ),
              Expanded(
                // Si el stream falla, antes se quedaba la ruedita dando
                // vueltas para siempre y no había forma de saber qué
                // pasó. Ahora lo dice y deja reintentar.
                child: snapshot.hasError
                    ? _ErrorDeLista(
                        onReintentar: () => setState(() {
                          _playersStream = context
                              .read<PlayerRepository>()
                              .watchAllPlayers();
                        }),
                      )
                    : !snapshot.hasData
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          16,
                          20,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: [
                          if (canManage) ...[
                            KTarjetaAccion(
                              icono: Icons.person_add_alt_1_rounded,
                              titulo: 'Agregar un jugador',
                              descripcion: 'Suma a quien falte en la mesa.',
                              textoBoton: 'Agregar',
                              iconoBoton: Icons.add_rounded,
                              onTap: () =>
                                  showAddPlayerDialog(context, players),
                            ),
                            const SizedBox(height: 22),
                          ],
                          if (playerList.isEmpty)
                            const KVacio(
                              icono: Icons.groups_outlined,
                              titulo: 'Todavía no hay jugadores',
                              descripcion:
                                  'Agrega al primero y empieza a anotar '
                                  'partidas.',
                            )
                          else ...[
                            Builder(
                              builder: (context) {
                                final activos = playerList
                                    .where((p) => p.active)
                                    .toList();
                                final inactivos = playerList
                                    .where((p) => !p.active)
                                    .toList();
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    KTituloSeccion(
                                      'Jugando (${activos.length})',
                                    ),
                                    const SizedBox(height: 12),
                                    ...activos.map(
                                      (player) => _playerTile(
                                        context,
                                        players,
                                        canManage,
                                        player,
                                      ),
                                    ),
                                    if (inactivos.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Theme(
                                        data: Theme.of(context).copyWith(
                                          dividerColor: Colors.transparent,
                                        ),
                                        child: ExpansionTile(
                                          tilePadding: EdgeInsets.zero,
                                          childrenPadding: EdgeInsets.zero,
                                          title: Text(
                                            'Inactivos (${inactivos.length})',
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 16,
                                              color: context.kTexto,
                                            ),
                                          ),
                                          children: inactivos
                                              .map(
                                                (player) => _playerTile(
                                                  context,
                                                  players,
                                                  canManage,
                                                  player,
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _playerTile(
    BuildContext context,
    PlayerRepository players,
    bool canManage,
    Player player,
  ) {
    final apagado = !player.active;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: KTarjeta(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          children: [
            Opacity(
              opacity: apagado ? 0.55 : 1,
              child: GestureDetector(
                onTap: player.photoBase64 != null
                    ? () => showFullPhoto(context, player.photoBase64!)
                    : null,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: context.kVerdePastel,
                  backgroundImage: player.photoBase64 != null
                      ? MemoryImage(base64Decode(player.photoBase64!))
                      : null,
                  child: player.photoBase64 == null
                      ? Text(
                          player.displayName.isNotEmpty
                              ? player.displayName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: context.kVerdeLegible,
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          player.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: apagado
                                ? context.kTextoSuave
                                : context.kTexto,
                          ),
                        ),
                      ),
                      if (apagado) ...[
                        const SizedBox(width: 8),
                        const KEtiqueta('Inactivo'),
                      ],
                    ],
                  ),
                  if (player.shortName != null &&
                      player.shortName!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      player.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'DMSans',
                        fontSize: 12.5,
                        color: context.kTextoSuave,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canManage)
              // Un menú en vez de hasta tres iconos en fila: con nombres
              // largos no cabían y el nombre quedaba recortado.
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: context.kTextoSuave),
                tooltip: 'Acciones',
                onSelected: (opcion) {
                  switch (opcion) {
                    case 'editar':
                      _showEditDialog(context, players, player);
                    case 'inactivo':
                      _confirmRemove(context, players, player);
                    case 'reactivar':
                      _reactivate(context, players, player);
                    case 'borrar':
                      _confirmPermanentDelete(context, player);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'editar',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Editar'),
                    ),
                  ),
                  if (player.active)
                    const PopupMenuItem(
                      value: 'inactivo',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_outline),
                        title: Text('Marcar como inactivo'),
                      ),
                    )
                  else ...[
                    const PopupMenuItem(
                      value: 'reactivar',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.restore),
                        title: Text('Reactivar'),
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'borrar',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_forever_outlined),
                        title: Text('Eliminar para siempre'),
                      ),
                    ),
                  ],
                ],
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(
    BuildContext context,
    PlayerRepository players,
    Player player,
  ) {
    final fullNameController = TextEditingController(text: player.fullName);
    final shortNameController = TextEditingController(
      text: player.shortName ?? '',
    );
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Editar jugador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: GestureDetector(
                onTap: player.photoBase64 != null
                    ? () => showFullPhoto(context, player.photoBase64!)
                    : null,
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.12),
                  backgroundImage: player.photoBase64 != null
                      ? MemoryImage(base64Decode(player.photoBase64!))
                      : null,
                  child: player.photoBase64 == null
                      ? Text(
                          player.displayName.isNotEmpty
                              ? player.displayName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 26,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: fullNameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nombre completo'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: shortNameController,
              decoration: const InputDecoration(
                labelText: 'Apodo o nombre corto (opcional)',
                helperText: 'Así aparecerá en las listas y partidas',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final fullName = fullNameController.text.trim();
              if (fullName.isNotEmpty) {
                players.updatePlayer(
                  player.id,
                  fullName,
                  shortName: shortNameController.text,
                );
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(
    BuildContext context,
    PlayerRepository players,
    Player player,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Marcar como inactivo'),
        content: Text(
          '¿Quitar a ${player.displayName} de la lista de jugadores '
          'activos? Su historial de ganadas, perdidas y certificados no '
          'se borra, y lo puedes reactivar cuando quieras.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                await players.removePlayer(player.id);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('No se pudo marcar como inactivo: $e'),
                    ),
                  );
                }
              }
            },
            child: const Text('Marcar inactivo'),
          ),
        ],
      ),
    );
  }

  Future<void> _reactivate(
    BuildContext context,
    PlayerRepository players,
    Player player,
  ) async {
    try {
      await players.reactivatePlayer(player.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo reactivar: $e')));
      }
    }
  }

  void _confirmPermanentDelete(BuildContext context, Player player) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar para siempre'),
        content: Text(
          '¿Borrar a ${player.displayName} para siempre? Si ya tiene '
          'ganadas, perdidas o partidas registradas, no se va a poder '
          'borrar (para no perder su historial de certificados y '
          'estadísticas). Esto no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              final deletePlayerPermanently = context
                  .read<DeletePlayerPermanentlyUseCase>();
              Navigator.pop(dialogContext);
              try {
                await deletePlayerPermanently(player.id);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
                );
              }
            },
            child: const Text('Eliminar para siempre'),
          ),
        ],
      ),
    );
  }
}

/// Lo que se ve cuando la lista de jugadores no carga, en vez de una
/// ruedita eterna.
class _ErrorDeLista extends StatelessWidget {
  final VoidCallback onReintentar;

  const _ErrorDeLista({required this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: context.kTextoSuave,
            ),
            const SizedBox(height: 12),
            Text(
              'No se pudo cargar la liga',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: context.kTexto,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Revisa tu conexión e inténtalo otra vez.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'DMSans',
                fontSize: 12.5,
                height: 1.3,
                color: context.kTextoSuave,
              ),
            ),
            const SizedBox(height: 16),
            KBotonVerde(
              texto: 'Reintentar',
              icono: Icons.refresh_rounded,
              onTap: onReintentar,
            ),
          ],
        ),
      ),
    );
  }
}
