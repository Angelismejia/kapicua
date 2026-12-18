import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/guest_session.dart';
import '../../domain/entities/player.dart';
import '../../domain/repositories/guest_repository.dart';
import '../../domain/repositories/member_repository.dart';
import '../../domain/repositories/player_repository.dart';
import '../controllers/auth_controller.dart';
import 'family_gate_screen.dart';
import 'main_shell.dart';

/// Límite de tiempo para las consultas de Firestore que deciden qué
/// pantalla mostrar justo después de iniciar sesión. Sin esto, una
/// consulta que se traba por mala señal deja la pantalla de carga para
/// siempre, sin ningún error ni forma de reintentar. Se dejan 25 segundos
/// (no 15) porque reconectar la red de Firestore después de que el celular
/// estuvo bloqueado o cambiando de app puede tardar más de eso en datos
/// móviles, y 15 alcanzaba a mostrar "no hay conexión" con la conexión ya
/// recuperándose.
const _kGateTimeout = Duration(seconds: 25);

/// Apuntarse en la lista de miembros no puede retrasar la entrada: si
/// tarda más que esto se deja para el próximo arranque.
const _kMiembroTimeout = Duration(seconds: 6);

Widget _loadingScaffold() {
  return const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Un momento...'),
        ],
      ),
    ),
  );
}

Widget _errorScaffold(String message, VoidCallback onRetry) {
  return Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    ),
  );
}

/// Resuelve si el usuario entra como invitado o debe ver el PIN familiar.
/// Guarda el Future en el estado para no repetir la consulta cada vez que
/// la lista de jugadores se actualiza (lo que antes hacía parpadear la
/// pantalla de carga).
class GuestOrFamilyGate extends StatefulWidget {
  final String uid;

  const GuestOrFamilyGate({super.key, required this.uid});

  @override
  State<GuestOrFamilyGate> createState() => _GuestOrFamilyGateState();
}

class _GuestOrFamilyGateState extends State<GuestOrFamilyGate> {
  late Future<bool> _guestFuture;

  @override
  void initState() {
    super.initState();
    _startLookup();
  }

  void _startLookup() {
    if (kDebugMode) {
      debugPrint('[AuthGate] Consultando si es invitado');
    }
    _guestFuture = context
        .read<GuestRepository>()
        .hasGuestProfile(widget.uid)
        .timeout(_kGateTimeout);
  }

  @override
  void didUpdateWidget(covariant GuestOrFamilyGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _startLookup();
    }
  }

  @override
  Widget build(BuildContext context) {
    final guestSession = context.read<GuestSession>();
    return FutureBuilder<bool>(
      future: _guestFuture,
      builder: (context, guestSnapshot) {
        if (guestSnapshot.connectionState == ConnectionState.waiting) {
          return _loadingScaffold();
        }
        if (guestSnapshot.hasError) {
          if (kDebugMode) {
            debugPrint(
              '[AuthGate] Error buscando invitado: ${guestSnapshot.error}',
            );
          }
          return _errorScaffold(
            'No se pudo conectar. Revisa tu conexión e intenta de nuevo.',
            () => setState(_startLookup),
          );
        }
        if (guestSnapshot.data == true) {
          if (kDebugMode) {
            debugPrint('[AuthGate] Es invitado, mostrando Inicio');
          }
          guestSession.isGuest = true;
          guestSession.guestUid = widget.uid;
          return const MainShell();
        }
        if (kDebugMode) {
          debugPrint('[AuthGate] No es invitado, mostrando PIN familiar');
        }
        return const FamilyGateScreen();
      },
    );
  }
}

/// Busca el jugador vinculado a esta cuenta una sola vez por uid, en vez
/// de volver a consultar cada vez que se reconstruye el widget (algo que
/// puede pasar más de una vez seguida justo al iniciar sesión, si no se
/// memoriza el Future esto reinicia la consulta cada vez y la pantalla
/// se queda pegada esperando sin avanzar nunca).
class PlayerLookupGate extends StatefulWidget {
  final String uid;

  const PlayerLookupGate({super.key, required this.uid});

  @override
  State<PlayerLookupGate> createState() => _PlayerLookupGateState();
}

class _PlayerLookupGateState extends State<PlayerLookupGate> {
  late Future<Player?> _playerFuture;

  @override
  void initState() {
    super.initState();
    _startLookup();
  }

  void _startLookup() {
    if (kDebugMode) {
      debugPrint('[AuthGate] Consultando perfil en Firestore');
    }
    final miembros = context.read<MemberRepository>();
    final esAnonima = context.read<AuthController>().currentUser?.isAnonymous;
    _playerFuture = context
        .read<PlayerRepository>()
        .findPlayerByAuthUid(widget.uid)
        .timeout(_kGateTimeout)
        .then((player) async {
          // Quien tiene jugador vinculado y cuenta de verdad se apunta
          // solo en la lista de miembros. Asi la lista se llena sola
          // segun la gente va entrando, en vez de depender de que un
          // admin se acuerde de pulsar un boton — que es justo lo que
          // dejaria a alguien fuera el dia que la lista mande.
          if (player != null && esAnonima == false) {
            // Se espera a proposito, en vez de dejarlo suelto: cuando
            // isFamilyMember() pase a mirar esta lista, entrar a Inicio
            // sin estar apuntado daria permiso denegado al leer las
            // partidas. Tiene su propio limite de tiempo y, si falla,
            // no detiene nada.
            await _asegurarMiembro(miembros, player);
          }
          return player;
        });
  }

  /// Si falla, la persona entra igual y se vuelve a intentar la
  /// próxima vez que abra la app: esto no debe poder dejar a nadie
  /// fuera de su propia liga.
  ///
  /// Una vez apuntado se guarda una marca en el teléfono, para no
  /// gastar una lectura de Firestore en cada arranque — el arranque es
  /// justo lo que más se nota.
  Future<void> _asegurarMiembro(
    MemberRepository miembros,
    Player player,
  ) async {
    final marca = 'miembro_${widget.uid}';
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(marca) == true) return;

      if (await miembros.isMember(widget.uid).timeout(_kMiembroTimeout)) {
        await prefs.setBool(marca, true);
        return;
      }
      final error = await miembros
          .registerSelf(
            uid: widget.uid,
            playerId: player.id,
            nota: player.fullName,
          )
          .timeout(_kMiembroTimeout);
      if (error == null) {
        await prefs.setBool(marca, true);
      } else if (kDebugMode) {
        debugPrint('[AuthGate] No se pudo apuntar en miembros: $error');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AuthGate] No se pudo apuntar en miembros: $e');
      }
    }
  }

  @override
  void didUpdateWidget(covariant PlayerLookupGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _startLookup();
    }
  }

  @override
  Widget build(BuildContext context) {
    final guestSession = context.read<GuestSession>();
    return FutureBuilder<Player?>(
      future: _playerFuture,
      builder: (context, playerSnapshot) {
        if (playerSnapshot.connectionState == ConnectionState.waiting) {
          return _loadingScaffold();
        }
        if (playerSnapshot.hasError) {
          if (kDebugMode) {
            debugPrint(
              '[AuthGate] Error buscando perfil: ${playerSnapshot.error}',
            );
          }
          return _errorScaffold(
            'No se pudo conectar. Revisa tu conexión e intenta de nuevo.',
            () => setState(_startLookup),
          );
        }
        if (playerSnapshot.data != null) {
          if (kDebugMode) {
            debugPrint('[AuthGate] Perfil recibido, mostrando Inicio');
          }
          guestSession.isGuest = false;
          return const MainShell();
        }
        if (kDebugMode) {
          debugPrint('[AuthGate] Sin perfil vinculado todavía');
        }
        return GuestOrFamilyGate(uid: widget.uid);
      },
    );
  }
}
