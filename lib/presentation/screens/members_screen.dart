import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/player.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/repositories/member_repository.dart';
import '../../domain/repositories/player_repository.dart';
import '../widgets/kapicua_ui.dart';

/// Quién pertenece a la liga de la familia.
///
/// Esta lista existe porque hasta ahora las reglas de Firestore daban
/// por «de la familia» a cualquiera con una cuenta de correo, y eso lo
/// consigue cualquier desconocido registrándose por su cuenta, sin
/// pasar por la app ni por el PIN.
///
/// Mientras las reglas no se cambien, esta pantalla no decide nada:
/// solo prepara la lista. El cambio de reglas va después, y a mano, una
/// vez que la lista se vea correcta — si se hiciera al revés, todo el
/// que faltara aquí se quedaría fuera de la app.
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  bool _trabajando = false;

  @override
  Widget build(BuildContext context) {
    final miembros = context.read<MemberRepository>();
    final jugadores = context.read<PlayerRepository>();
    final admins = context.read<AdminRepository>();

    return Scaffold(
      backgroundColor: context.kFondo,
      body: Column(
        children: [
          const KEncabezado(
            titulo: 'Miembros',
          ),
          Expanded(
            child: StreamBuilder<Set<String>>(
              stream: miembros.watchMemberUids(),
              builder: (context, miembrosSnap) {
                return StreamBuilder<List<Player>>(
                  stream: jugadores.watchAllPlayers(),
                  builder: (context, jugadoresSnap) {
                    return StreamBuilder<Set<String>>(
                      stream: admins.watchAdminUids(),
                      builder: (context, adminsSnap) {
                        if (!miembrosSnap.hasData ||
                            !jugadoresSnap.hasData ||
                            !adminsSnap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final enLista = miembrosSnap.data!;
                        final todos = jugadoresSnap.data!;
                        final adminUids = adminsSnap.data!;

                        // Quien ya tiene cuenta vinculada a un jugador,
                        // más los administradores: esos son los que hoy
                        // entran y por tanto los que deben quedar dentro.
                        final conCuenta = <String, String>{};
                        for (final p in todos) {
                          final uid = p.authUid;
                          if (uid != null && uid.isNotEmpty) {
                            conCuenta[uid] = p.displayName;
                          }
                        }
                        for (final uid in adminUids) {
                          conCuenta.putIfAbsent(uid, () => 'Administrador');
                        }

                        final faltan = conCuenta.keys
                            .where((uid) => !enLista.contains(uid))
                            .toList();

                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            16,
                            20,
                            24 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: [
                            _Explicacion(
                              pendientes: faltan.length,
                              enLista: enLista.length,
                            ),
                            if (faltan.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              KTarjetaAccion(
                                icono: Icons.playlist_add_check_rounded,
                                titulo: 'Preparar la lista',
                                descripcion:
                                    'Agrega a los ${faltan.length} que ya '
                                    'entran hoy.',
                                textoBoton: _trabajando ? '...' : 'Preparar',
                                onTap: _trabajando
                                    ? null
                                    : () => _preparar(
                                        miembros,
                                        faltan,
                                        conCuenta,
                                      ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            KTituloSeccion('En la lista (${enLista.length})'),
                            const SizedBox(height: 12),
                            if (enLista.isEmpty)
                              const KVacio(
                                icono: Icons.person_off_outlined,
                                titulo: 'La lista está vacía',
                                descripcion:
                                    'Prepárala arriba antes de cambiar las '
                                    'reglas de seguridad.',
                              )
                            else
                              ...enLista.map(
                                (uid) => _FilaMiembro(
                                  uid: uid,
                                  nombre: conCuenta[uid],
                                  esAdmin: adminUids.contains(uid),
                                  onQuitar: () =>
                                      _confirmarQuitar(miembros, uid),
                                ),
                              ),
                          ],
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

  Future<void> _preparar(
    MemberRepository miembros,
    List<String> faltan,
    Map<String, String> nombres,
  ) async {
    setState(() => _trabajando = true);
    var hechos = 0;
    String? fallo;
    for (final uid in faltan) {
      try {
        await miembros.addMember(uid, nota: nombres[uid]);
        hechos++;
      } catch (e) {
        fallo = '$e';
        break;
      }
    }
    if (!mounted) return;
    setState(() => _trabajando = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fallo == null
              ? 'Listo: $hechos agregados a la lista.'
              : 'Se agregaron $hechos y falló: $fallo',
        ),
      ),
    );
  }

  Future<void> _confirmarQuitar(MemberRepository miembros, String uid) async {
    final quitar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quitar de la lista'),
        content: const Text(
          'Cuando las reglas de seguridad usen esta lista, quien no esté '
          'en ella deja de poder ver y anotar partidas de la liga. Sus '
          'datos no se borran.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (quitar != true) return;
    await miembros.removeMember(uid);
  }
}

class _Explicacion extends StatelessWidget {
  final int pendientes;
  final int enLista;

  const _Explicacion({required this.pendientes, required this.enLista});

  @override
  Widget build(BuildContext context) {
    final listo = pendientes == 0 && enLista > 0;
    return KTarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                listo
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                size: 20,
                color: context.kVerdeLegible,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  listo ? 'La lista está al día' : 'Para qué sirve esta lista',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: context.kTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Hoy, para el servidor, «ser de la familia» es solo «tener una '
            'cuenta de correo», y eso lo consigue cualquier desconocido '
            'registrándose por su cuenta. Esta lista pasa a ser la que '
            'manda.\n\n'
            'Mientras tanto no cambia nada: la lista se prepara primero y '
            'las reglas se cambian después, cuando se vea correcta. Al '
            'revés, quien faltara aquí se quedaría fuera de la app.',
            style: TextStyle(
              fontFamily: 'DMSans',
              fontSize: 13,
              height: 1.5,
              color: context.kTextoSuave,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaMiembro extends StatelessWidget {
  final String uid;
  final String? nombre;
  final bool esAdmin;
  final VoidCallback onQuitar;

  const _FilaMiembro({
    required this.uid,
    required this.nombre,
    required this.esAdmin,
    required this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: KTarjeta(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.kVerdePastel,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                esAdmin ? Icons.shield_outlined : Icons.person_outline,
                size: 20,
                color: context.kVerdeLegible,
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
                          nombre ?? 'Cuenta sin jugador',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: context.kTexto,
                          ),
                        ),
                      ),
                      if (esAdmin) ...[
                        const SizedBox(width: 8),
                        const KEtiqueta('Admin'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    uid,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'DMSans',
                      fontSize: 11.5,
                      color: context.kTextoSuave,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, color: context.kTextoSuave),
              tooltip: 'Quitar de la lista',
              onPressed: onQuitar,
            ),
          ],
        ),
      ),
    );
  }
}
