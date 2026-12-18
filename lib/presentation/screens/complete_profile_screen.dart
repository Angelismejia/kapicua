import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../domain/repositories/player_repository.dart';
import '../controllers/auth_controller.dart';
import 'auth_screen.dart';
import 'main_shell.dart';

class CompleteProfileScreen extends StatefulWidget {
  /// Jugador elegido en la pantalla anterior (SelectPlayerScreen), o
  /// null si dijo que era nuevo. Ya viene decidido, así que aquí no se
  /// vuelve a preguntar.
  final String? selectedPlayerId;

  const CompleteProfileScreen({super.key, required this.selectedPlayerId});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  bool _loading = false;
  bool _obscurePassword = true;
  late final TextEditingController _fullNameController;
  final _shortNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool get _isNewPlayer => widget.selectedPlayerId == null;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().currentUser;
    _fullNameController = TextEditingController(text: user?.displayName ?? '');
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _shortNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final players = context.read<PlayerRepository>();
    final colorScheme = Theme.of(context).colorScheme;
    // Una sesion anonima tambien necesita correo y contrasena: el
    // registro familiar abre una para poder leer la lista de jugadores,
    // pero una cuenta anonima no cuenta como familia (isFamilyMember en
    // las reglas la rechaza), asi que sin este paso entraria a la liga
    // y no podria ver ni las partidas ni las reglas.
    final sesion = auth.currentUser;
    final needsAccount = sesion == null || sesion.isAnonymous;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Completa tu perfil'),
        actions: [
          TextButton(
            onPressed: () async {
              // Cerrar siempre la sesion que haya: si se deja abierta la
              // anonima del registro, al volver a abrir la app no se ve
              // la pantalla de entrar sino el PIN familiar otra vez.
              if (sesion != null) {
                await auth.signOut();
              }
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text('Cancelar'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isNewPlayer
                    ? '¡Ya casi! Escribe tu nombre para crear tu ficha.'
                    : '¡Ya casi! Solo falta crear tu acceso.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_isNewPlayer) ...[
                const SizedBox(height: 20),
                TextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _shortNameController,
                  decoration: const InputDecoration(
                    labelText: 'Apodo o nombre corto (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (needsAccount) ...[
                const SizedBox(height: 20),
                Text(
                  'Crea tu acceso',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Asegúrate de escribir correctamente tu correo '
                          'electrónico. Si algún día olvidas tu contraseña, '
                          'enviaremos el enlace de recuperación a ese '
                          'correo. Si está mal escrito, no podrás recibir '
                          'el mensaje y podrías perder el acceso a tu '
                          'cuenta.',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimaryContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AutofillGroup(
                  child: Column(
                    children: [
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newUsername],
                        onSubmitted: (_) => _passwordFocus.requestFocus(),
                        decoration: const InputDecoration(
                          labelText: 'Correo',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        obscureText: _obscurePassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _submit(auth, players),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            tooltip: _obscurePassword
                                ? 'Mostrar contraseña'
                                : 'Ocultar contraseña',
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : () => _submit(auth, players),
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Continuar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(AuthController auth, PlayerRepository players) async {
    setState(() => _loading = true);

    try {
      final sesion = auth.currentUser;
      var uid = sesion?.uid;
      if (sesion == null || sesion.isAnonymous) {
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        if (email.isEmpty || password.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Escribe tu correo y contraseña.')),
          );
          return;
        }
        // Si ya hay sesion anonima (la que abrio el registro para poder
        // leer la lista), se le engancha el correo en vez de crear otra
        // cuenta: asi el uid no cambia y no queda una cuenta huerfana.
        final error = sesion == null
            ? await auth.signUp(email, password)
            : await auth.linkGuestWithEmail(
                email,
                password,
                conProgreso: false,
              );
        if (error != null) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error)));
          return;
        }
        uid = auth.currentUser!.uid;
        try {
          TextInput.finishAutofillContext();
        } catch (_) {
          // El autofill del navegador es una ayuda extra, no debe poder
          // dejar el flujo de registro pegado si falla.
        }
      }

      // Despues del enlace o del alta, la sesion tiene que existir si o
      // si; si no esta, algo fallo antes y es mejor parar que escribir
      // un jugador sin dueno.
      final uidFinal = uid ?? auth.currentUser?.uid;
      if (uidFinal == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir tu sesión. Inténtalo de nuevo.'),
          ),
        );
        return;
      }

      String? error;
      if (_isNewPlayer) {
        final fullName = _fullNameController.text.trim();
        if (fullName.isEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Escribe tu nombre completo.')),
          );
          return;
        }
        error = await players.createFamilyPlayerForSignup(
          fullName,
          shortName: _shortNameController.text,
          authUid: uidFinal,
        );
      } else {
        error = await players.linkPlayerToAuth(
          widget.selectedPlayerId!,
          uidFinal,
        );
      }

      if (error != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
        return;
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo completar: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
