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

  /// Si esta cuenta ya figura en la lista.
  Future<bool> isMember(String uid);

  /// Darse de alta uno mismo, con el jugador que ya apunta a su cuenta
  /// como prueba. Las reglas comprueban esa prueba: no se puede meter
  /// en la lista quien no tenga un jugador vinculado a su uid.
  ///
  /// No concede nada nuevo — vincularse a un jugador ya exigía lo
  /// mismo antes —, solo deja constancia de quién pasó por ahí, para
  /// que esa constancia pueda mandar más adelante.
  ///
  /// Devuelve null si salió bien, o el motivo si no.
  Future<String?> registerSelf({
    required String uid,
    required String playerId,
    String? nota,
  });
}
