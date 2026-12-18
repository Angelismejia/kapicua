/// Quién pertenece a la liga de la familia.
///
/// Hasta ahora «ser de la familia» era, para las reglas de Firestore,
/// «tener una cuenta con correo» — y eso lo consigue cualquiera que se
/// registre, sin pasar por la app ni por el PIN. Esta lista es la que
/// pasa a mandar: estás dentro si tienes tu documento aquí.
abstract class MemberRepository {
  /// Los uid que hoy son miembros.
  Stream<Set<String>> watchMemberUids();

  /// Una sola lectura, para comprobaciones puntuales.
  Future<Set<String>> fetchMemberUids();

  /// Da de alta a alguien. [nota] queda guardada solo para que un
  /// humano reconozca la fila (el nombre del jugador, por ejemplo).
  Future<void> addMember(String uid, {String? nota});

  Future<void> removeMember(String uid);
}
