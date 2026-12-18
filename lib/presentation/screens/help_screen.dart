import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'members_screen.dart';

import '../../domain/entities/guest_session.dart';
import '../../domain/repositories/game_repository.dart';
import '../controllers/auth_controller.dart';
import '../controllers/theme_controller.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  /// Le pone correo y contraseña a la sesión de invitado. El
  /// identificador no cambia, así que sus jugadores y partidas se
  /// quedan donde están: solo gana una forma de volver a entrar.
  Future<void> _guardarProgreso(BuildContext context) async {
    final auth = context.read<AuthController>();
    final correo = TextEditingController();
    final clave = TextEditingController();

    final guardar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        var trabajando = false;
        String? error;
        var oculta = true;
        return StatefulBuilder(
          builder: (dialogContext, setState) => AlertDialog(
            title: const Text('Guarda tu progreso'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estás jugando sin cuenta, así que todo lo que llevas '
                    'vive solo en este teléfono. Si le pones un correo, '
                    'podrás entrar desde otro aparato y seguir con los '
                    'mismos jugadores y las mismas partidas.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: correo,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Correo'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: clave,
                    obscureText: oculta,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Contraseña nueva',
                      suffixIcon: IconButton(
                        icon: Icon(
                          oculta
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => oculta = !oculta),
                      ),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: trabajando
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                child: const Text('Ahora no'),
              ),
              FilledButton(
                onPressed: trabajando
                    ? null
                    : () async {
                        if (correo.text.trim().isEmpty || clave.text.isEmpty) {
                          setState(
                            () => error =
                                'Escribe tu correo y una '
                                'contraseña.',
                          );
                          return;
                        }
                        setState(() {
                          trabajando = true;
                          error = null;
                        });
                        final fallo = await auth.linkGuestWithEmail(
                          correo.text,
                          clave.text,
                        );
                        if (!dialogContext.mounted) return;
                        if (fallo != null) {
                          setState(() {
                            trabajando = false;
                            error = fallo;
                          });
                          return;
                        }
                        Navigator.pop(dialogContext, true);
                      },
                child: trabajando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Guardar'),
              ),
            ],
          ),
        );
      },
    );

    correo.dispose();
    clave.dispose();
    if (guardar != true || !context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Listo'),
        content: const Text(
          'Tu progreso quedó guardado. Desde ahora puedes entrar con ese '
          'correo y tu contraseña desde cualquier teléfono, y encontrarás '
          'a tus jugadores y tus partidas tal como los dejaste.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearHistory(
    BuildContext context,
    GameRepository games,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar historial de partidas'),
        content: const Text(
          'Esto borra TODAS las partidas (terminadas y en curso) y sus '
          'rondas para siempre. No se puede deshacer. Las estadísticas '
          '(ganadas/perdidas) no se tocan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Borrar todo'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await games.clearGameHistory();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Historial de partidas borrado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    final isAdmin = context.watch<AuthController>().isAdmin;
    final isGuest = context.read<GuestSession>().isGuest;
    final games = context.read<GameRepository>();

    return Scaffold(
      appBar: AppBar(title: const Text('Configuración y ayuda')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode),
              title: const Text('Modo oscuro'),
              value: themeController.isDarkMode,
              onChanged: (value) => themeController.setDarkMode(value),
            ),
          ),
          // Quien juega sin cuenta solo existe en este teléfono: si
          // borra los datos del navegador o cambia de aparato, empieza
          // de cero. Con un correo se lleva su espacio a donde sea.
          if (isGuest) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_upload_outlined),
                title: const Text('Guarda tu progreso'),
                subtitle: const Text(
                  'Ponle un correo a esta sesión y podrás volver a entrar '
                  'desde otro teléfono sin perder tus jugadores ni tus '
                  'partidas.',
                ),
                onTap: () => _guardarProgreso(context),
              ),
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Miembros de la liga'),
                subtitle: const Text(
                  'Quién puede ver y anotar partidas de la familia.',
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MembersScreen()),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Borrar historial de partidas'),
                subtitle: const Text(
                  'Útil para quitar partidas de prueba antes de usar la '
                  'app de verdad.',
                ),
                onTap: () => _confirmClearHistory(context, games),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            '¿Cómo funciona Kapicua?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          _HelpStep(
            icon: Icons.people,
            title: 'Jugadores',
            description: isGuest
                ? 'Agrega a quienes están jugando contigo. Puedes eliminar a '
                      'alguien más adelante sin perder su historial.'
                : 'Agrega a todos los participantes de tu liga de dominó. '
                      'Puedes eliminar a alguien más adelante sin perder su '
                      'historial.',
          ),
          const _HelpStep(
            icon: Icons.add_circle,
            title: 'Nueva partida',
            description:
                'Arma el equipo Casa y el equipo Visita (1 o 2 jugadores cada uno) '
                'y elige la meta de puntos. Al iniciar, se abre el anotador de esa partida.',
          ),
          const _HelpStep(
            icon: Icons.scoreboard,
            title: 'Agregar ronda',
            description:
                'Después de cada mano, toca el "+" del equipo que anotó y escribe sus '
                'puntos (o "Para ambos" si los dos anotaron igual). La app suma el total '
                'automáticamente y detecta cuando un equipo llega a la meta.',
          ),
          const _HelpStep(
            icon: Icons.history,
            title: 'Historial',
            description:
                'Consulta todas las partidas ya terminadas y el detalle ronda por ronda.',
          ),
          _HelpStep(
            icon: Icons.emoji_events,
            title: 'Estadísticas',
            description: isGuest
                ? 'Ganadas, perdidas, total y porcentaje de cada jugador, '
                      'calculado automáticamente según las partidas que ya '
                      'jugaste.'
                : 'Ganadas, perdidas, total y porcentaje de cada jugador, '
                      'llevado a mano por el administrador — no depende de '
                      'las partidas anotadas arriba. Toca el ícono de '
                      'compartir arriba para mandar una imagen de la tabla '
                      'por WhatsApp.',
          ),
          if (!isGuest)
            const _HelpStep(
              icon: Icons.workspace_premium_outlined,
              title: 'Certificados',
              description:
                  'Cada mes se le hace un certificado a quien va ganando. Ábrelo y toca '
                  '"Compartir" para mandarlo por WhatsApp, o "Descargar" para guardarlo.',
            ),
          _HelpStep(
            icon: Icons.account_circle_outlined,
            title: 'Tu perfil',
            description: isGuest
                ? 'Desde el ícono de tu foto en Inicio puedes cambiar tu '
                      'nombre y tu foto de perfil.'
                : 'Desde el ícono de tu foto en Inicio puedes cambiar tu '
                      'foto de perfil y tu contraseña.',
          ),
          if (isAdmin)
            const _HelpStep(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Permisos de administrador',
              description:
                  'Desde tu perfil puedes dar o quitar permisos de administrador a otros '
                  'jugadores que ya tengan cuenta creada.',
            ),
        ],
      ),
    );
  }
}

class _HelpStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _HelpStep({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(child: Icon(icon)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
