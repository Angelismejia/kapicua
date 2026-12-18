import '../entities/app_user.dart';

/// Inicio de sesión con correo y contraseña (o anónimo para "jugar sin
/// cuenta"). Todos los métodos de acción devuelven un mensaje de error
/// en español listo para mostrar, o `null` si todo salió bien.
abstract class AuthRepository {
  AppUser? get currentUser;

  bool get isSignedIn;

  Stream<AppUser?> authStateChanges();

  Future<String?> signUp(String email, String password);

  Future<String?> signIn(String email, String password);

  Future<String?> sendPasswordResetEmail(String email);

  /// Requiere la contraseña actual porque Firebase exige un inicio de
  /// sesión reciente para operaciones sensibles como esta.
  Future<String?> changePassword(String currentPassword, String newPassword);

  /// Para jugar sin ninguna cuenta: no pide nada, entra directo como
  /// invitado (sus partidas no se sincronizan con otro dispositivo).
  Future<String?> playWithoutAccount();

  /// Convierte la sesión de invitado en una cuenta con correo, sin
  /// cambiar de identificador: todo lo que jugó se queda donde está y
  /// desde ahora puede volver a entrar desde cualquier teléfono.
  /// Devuelve null si salió bien, o el motivo si no.
  ///
  /// [conProgreso] solo cambia el aviso de "ese correo ya existe": el
  /// invitado lleva partidas encima y hay que advertirle que las
  /// perdería, pero quien viene del registro familiar abrió la sesión
  /// anónima hace un minuto y no tiene nada que perder.
  Future<String?> linkGuestWithEmail(
    String email,
    String password, {
    bool conProgreso = true,
  });

  Future<void> signOut();
}
