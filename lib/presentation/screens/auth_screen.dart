import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/guest_session.dart';
import '../controllers/auth_controller.dart';
import 'auth_gate.dart';
import 'main_shell.dart';
import 'signup_pin_screen.dart';

/// Paleta de la pantalla de entrada. Vive aquí y no en el tema global a
/// propósito: el rediseño es de esta pantalla, y tocar el tema movería
/// el color de toda la app.
class _Paleta {
  static const verde = Color(0xFF245C39);
  static const verdeOscuro = Color(0xFF183E29);
  static const crema = Color(0xFFF7F6F0);
  static const verdeSuave = Color(0xFFE9EFE3);
  static const dorado = Color(0xFFD6B46A);
  static const borde = Color(0xFFD5DBD1);
  static const textoSecundario = Color(0xFF60715F);
}

/// La de siempre en Kapicúa. No se introduce ninguna fuente
/// nueva: el rediseño es de composición, no de tipografía.
const _kFuente = 'Poppins';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;
  String? _statusMessage;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  /// Entrada escalonada: el logo, luego el saludo, luego el formulario.
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con "reducir movimiento" activado la pantalla aparece ya puesta.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entrada.value = 1;
    } else if (!_entrada.isAnimating && _entrada.value == 0) {
      _entrada.forward();
    }
  }

  @override
  void dispose() {
    // Los reconocedores de gestos de un TextSpan hay que soltarlos a
    // mano: no cuelgan de ningún widget que los limpie.
    _reconocedorCrearCuenta.dispose();
    _entrada.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Un trozo de la pantalla que entra con su propio retraso.
  Widget _conEntrada(int orden, Widget hijo) {
    return AnimatedBuilder(
      animation: _entrada,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(
          ((_entrada.value - orden * 0.12) / 0.55).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        );
      },
      child: hijo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    final ancho = MediaQuery.sizeOf(context).width;
    final altoLogo = (ancho * 0.33).clamp(112.0, 140.0);

    return Scaffold(
      backgroundColor: _Paleta.crema,
      body: Stack(
        children: [
          // Fichas de dominó al 6 %, detrás de todo y sin tocar el texto.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _entrada,
                builder: (context, _) => CustomPaint(
                  painter: _FichasDeFondo(avance: _entrada.value),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                // El relleno de abajo evita que la tarjeta quede pegada al
                // borde, y se suma al area segura del telefono.
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _conEntrada(
                        0,
                        Center(
                          child: Image.asset(
                            'assets/sticker_logo.png',
                            height: altoLogo,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _conEntrada(
                        1,
                        const Column(
                          children: [
                            // El único dorado de la pantalla: una
                            // rayita bajo el logo, nada más.
                            _RayaDorada(),
                            SizedBox(height: 12),
                            Text(
                              'La mejor forma de registrar tus partidas '
                              'de dominó.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: _kFuente,
                                fontSize: 14,
                                height: 1.45,
                                color: _Paleta.textoSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      if (_error != null)
                        _conEntrada(2, _MensajeError(texto: _error!)),
                      _conEntrada(
                        2,
                        AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Campo(
                                etiqueta: 'Correo electrónico',
                                icono: Icons.mail_outline_rounded,
                                child: TextField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.username,
                                    AutofillHints.email,
                                  ],
                                  onSubmitted: (_) =>
                                      _passwordFocus.requestFocus(),
                                  style: _estiloCampo,
                                  decoration: _decoracionCampo(
                                    'Tu correo electrónico',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              _Campo(
                                etiqueta: 'Contraseña',
                                icono: Icons.lock_outline_rounded,
                                sufijo: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 20,
                                    color: _Paleta.textoSecundario,
                                  ),
                                  tooltip: _obscurePassword
                                      ? 'Mostrar contraseña'
                                      : 'Ocultar contraseña',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                                child: TextField(
                                  controller: _passwordController,
                                  focusNode: _passwordFocus,
                                  obscureText: _obscurePassword,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onSubmitted: (_) => _submit(auth),
                                  style: _estiloCampo,
                                  decoration: _decoracionCampo('Tu contraseña'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _conEntrada(
                        3,
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => _forgotPassword(auth),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            child: const Text(
                              '¿Olvidaste tu contraseña?',
                              style: TextStyle(
                                fontFamily: _kFuente,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _Paleta.verde,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _conEntrada(
                        3,
                        _BotonPrincipal(
                          cargando: _loading,
                          mensajeCarga: _statusMessage,
                          onTap: () => _submit(auth),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _conEntrada(
                        4,
                        Center(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                const TextSpan(text: '¿Nuevo en la liga?  '),
                                TextSpan(
                                  text: 'Crear cuenta',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _Paleta.verde,
                                  ),
                                  recognizer: _reconocedorCrearCuenta,
                                ),
                              ],
                            ),
                            style: const TextStyle(
                              fontFamily: _kFuente,
                              fontSize: 14,
                              color: _Paleta.textoSecundario,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _conEntrada(4, const _SeparadorO()),
                      const SizedBox(height: 20),
                      _conEntrada(
                        5,
                        _BotonSecundario(
                          texto: 'Jugar sin cuenta',
                          // casino_outlined sale como un cuadrado
                          // vacío: el códepoint está en MaterialIcons
                          // pero el dibujo viene sin nada, igual que
                          // play_arrow_rounded. Este sí se dibuja.
                          icono: Icons.play_circle_outline_rounded,
                          onTap: _loading
                              ? null
                              : () => _playWithoutAccount(auth),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Se conserva entero el aviso de que hoy solo hay
                      // una liga, pero plegado para no saturar la
                      // pantalla de entrada.
                      _conEntrada(5, const _AvisoUnaSolaLiga()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  late final TapGestureRecognizer _reconocedorCrearCuenta =
      TapGestureRecognizer()
        ..onTap = () {
          if (_loading) return;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SignupPinScreen()),
          );
        };

  static const _estiloCampo = TextStyle(
    fontFamily: _kFuente,
    fontSize: 15,
    color: _Paleta.verdeOscuro,
  );

  InputDecoration _decoracionCampo(String pista) {
    return InputDecoration(
      hintText: pista,
      hintStyle: const TextStyle(
        fontFamily: _kFuente,
        fontSize: 15,
        color: Color(0xFF9AA79A),
      ),
      border: InputBorder.none,
      isDense: true,
      contentPadding: EdgeInsets.zero,
    );
  }

  Future<void> _submit(AuthController auth) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Escribe tu correo y contraseña.');
      return;
    }
    debugPrint('[Login] Botón de login presionado');
    setState(() {
      _loading = true;
      _error = null;
      _statusMessage = 'Conectando con el servidor...';
    });

    String? error;
    try {
      debugPrint('[Login] Iniciando autenticación');
      error = await auth.signIn(email, password);
    } catch (e) {
      // Red de seguridad: nada debe poder fallar en silencio. Si algo
      // no esperado se escapa de auth.signIn, se muestra tal cual en
      // vez de dejar la pantalla sin ninguna explicación.
      error = 'Error inesperado: $e';
      debugPrint('[Login] Excepción inesperada: $e');
    }

    if (!mounted) return;

    if (error != null) {
      debugPrint('[Login] Error de autenticación: $error');
      setState(() {
        _loading = false;
        _error = error;
        _statusMessage = null;
      });
      debugPrint('[Login] Loader finalizado');
      return;
    }

    debugPrint(
      '[Login] Firebase respondió correctamente. '
      'Usuario autenticado: ${auth.currentUser?.uid}',
    );
    try {
      TextInput.finishAutofillContext();
    } catch (_) {
      // El autofill del navegador es una ayuda extra, no debe poder
      // dejar el botón "cargando" pegado si falla.
    }

    // No se espera a que authStateChanges() avise por su cuenta: ese
    // aviso puede tardar o no llegar a tiempo y deja la pantalla
    // esperando para siempre aunque el login ya haya funcionado. Se
    // navega de inmediato con el resultado que ya se tiene.
    debugPrint('[Login] Mostrando Inicio');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PlayerLookupGate(uid: auth.currentUser!.uid),
      ),
    );
  }

  Future<void> _forgotPassword(AuthController auth) async {
    final controller = TextEditingController(text: _emailController.text);
    final email = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restablecer contraseña'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => Navigator.pop(dialogContext, controller.text),
          decoration: const InputDecoration(labelText: 'Correo'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (email == null || email.trim().isEmpty || !mounted) return;

    final error = await auth.sendPasswordResetEmail(email.trim());
    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Correo enviado'),
        content: const Text(
          'Te enviamos un correo para restablecer tu contraseña. Revisa '
          'tu bandeja de entrada y, si no lo ves ahí en unos minutos, '
          'revisa también la carpeta de spam o correo no deseado — a '
          'veces cae ahí.',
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

  Future<void> _playWithoutAccount(AuthController auth) async {
    setState(() => _loading = true);
    final error = await auth.playWithoutAccount();
    if (!mounted) return;
    if (error != null) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    // Se navega de inmediato en vez de esperar a que authStateChanges()
    // avise por su cuenta (ese aviso puede tardar o no llegar a tiempo).
    final guestSession = context.read<GuestSession>();
    guestSession.isGuest = true;
    guestSession.guestUid = auth.currentUser?.uid;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const MainShell()));
  }
}

/// Fichas de dominó muy tenues alrededor del logo. Pintadas, no una
/// imagen: pesan cero y se adaptan solas a cualquier pantalla.
class _FichasDeFondo extends CustomPainter {
  final double avance;

  _FichasDeFondo({required this.avance});

  void _ficha(
    Canvas canvas,
    Offset centro,
    double alto,
    double giro,
    double opacidad,
  ) {
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.rotate(giro);
    final w = alto * 0.5;
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: alto),
      Radius.circular(w * 0.18),
    );
    final pintura = Paint()
      ..color = _Paleta.verde.withValues(alpha: opacidad)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, alto * 0.035);
    canvas.drawRRect(r, pintura);
    canvas.drawLine(Offset(-w / 2, 0), Offset(w / 2, 0), pintura);
    // Los puntos, dos arriba y uno abajo: lo justo para que se lea
    // "ficha" sin dibujar nada recargado.
    final punto = Paint()..color = _Paleta.verde.withValues(alpha: opacidad);
    final rp = alto * 0.045;
    canvas.drawCircle(Offset(-w * 0.2, -alto * 0.3), rp, punto);
    canvas.drawCircle(Offset(w * 0.2, -alto * 0.3), rp, punto);
    canvas.drawCircle(Offset(0, alto * 0.28), rp, punto);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(avance.clamp(0.0, 1.0));
    final base = size.width * 0.34;
    // Entran deslizándose un poco: el movimiento se nota sin distraer.
    final d = (1 - t) * 10;
    _ficha(
      canvas,
      Offset(size.width * 0.12, size.height * 0.10 + d),
      base,
      -0.35,
      0.06 * t,
    );
    _ficha(
      canvas,
      Offset(size.width * 0.90, size.height * 0.07 - d),
      base * 0.8,
      0.45,
      0.05 * t,
    );
    _ficha(
      canvas,
      Offset(size.width * 0.80, size.height * 0.30 + d),
      base * 0.6,
      -0.2,
      0.04 * t,
    );
    _ficha(
      canvas,
      Offset(size.width * 0.06, size.height * 0.92 - d),
      base * 0.7,
      0.3,
      0.04 * t,
    );
  }

  @override
  bool shouldRepaint(_FichasDeFondo oldDelegate) =>
      oldDelegate.avance != avance;
}

/// Un campo con su etiqueta encima y su icono a la izquierda.
class _Campo extends StatefulWidget {
  final String etiqueta;
  final IconData icono;
  final Widget child;
  final Widget? sufijo;

  const _Campo({
    required this.etiqueta,
    required this.icono,
    required this.child,
    this.sufijo,
  });

  @override
  State<_Campo> createState() => _CampoState();
}

class _CampoState extends State<_Campo> {
  bool _enfocado = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.etiqueta,
          style: const TextStyle(
            fontFamily: _kFuente,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _Paleta.verdeOscuro,
          ),
        ),
        const SizedBox(height: 8),
        Focus(
          onFocusChange: (v) => setState(() => _enfocado = v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _enfocado ? _Paleta.verde : _Paleta.borde,
                width: _enfocado ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  widget.icono,
                  size: 20,
                  color: _enfocado ? _Paleta.verde : _Paleta.textoSecundario,
                ),
                const SizedBox(width: 12),
                Expanded(child: widget.child),
                if (widget.sufijo != null) widget.sufijo!,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// El aviso de error, con el mismo sitio de siempre pero vestido.
class _MensajeError extends StatelessWidget {
  final String texto;

  const _MensajeError({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCEDEA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9C4BC)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 19,
            color: Color(0xFFA33C27),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontFamily: _kFuente,
                fontSize: 13,
                height: 1.4,
                color: Color(0xFF8A3522),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Se encoge un pelín al presionar. Lo usan los dos botones.
class _AlPresionar extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _AlPresionar({required this.child, required this.onTap});

  @override
  State<_AlPresionar> createState() => _AlPresionarState();
}

class _AlPresionarState extends State<_AlPresionar> {
  double _escala = 1;

  void _poner(double v) {
    if (widget.onTap == null) return;
    setState(() => _escala = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _poner(0.97),
      onTapUp: (_) => _poner(1),
      onTapCancel: () => _poner(1),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _escala,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    );
  }
}

/// Iniciar sesión: la acción principal de la pantalla.
class _BotonPrincipal extends StatelessWidget {
  final bool cargando;
  final String? mensajeCarga;
  final VoidCallback onTap;

  const _BotonPrincipal({
    required this.cargando,
    required this.mensajeCarga,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AlPresionar(
          onTap: cargando ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 52,
            decoration: BoxDecoration(
              color: cargando
                  ? _Paleta.verde.withValues(alpha: 0.55)
                  : _Paleta.verde,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: cargando
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Iniciar sesión',
                          style: TextStyle(
                            fontFamily: _kFuente,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                      ],
                    ),
            ),
          ),
        ),
        if (cargando) ...[
          const SizedBox(height: 10),
          Text(
            mensajeCarga ?? 'Un momento...',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: _kFuente,
              fontSize: 12.5,
              color: _Paleta.textoSecundario,
            ),
          ),
        ],
      ],
    );
  }
}

/// Jugar sin cuenta: la acción secundaria, con el mismo peso visual que
/// merece — presente, pero sin competir con la de arriba.
class _BotonSecundario extends StatelessWidget {
  final String texto;
  final IconData icono;
  final VoidCallback? onTap;

  const _BotonSecundario({
    required this.texto,
    required this.icono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final apagado = onTap == null;
    return _AlPresionar(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: apagado
                ? _Paleta.borde
                : _Paleta.verde.withValues(alpha: 0.45),
            width: 1.4,
          ),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icono,
                size: 19,
                color: apagado ? _Paleta.textoSecundario : _Paleta.verde,
              ),
              const SizedBox(width: 9),
              Text(
                texto,
                style: TextStyle(
                  fontFamily: _kFuente,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: apagado ? _Paleta.textoSecundario : _Paleta.verde,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una rayita a cada lado con la "o" en medio.
class _SeparadorO extends StatelessWidget {
  const _SeparadorO();

  @override
  Widget build(BuildContext context) {
    const raya = Expanded(child: Divider(color: _Paleta.borde, height: 1));
    return const Row(
      children: [
        raya,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'o',
            style: TextStyle(
              fontFamily: _kFuente,
              fontSize: 13,
              color: _Paleta.textoSecundario,
            ),
          ),
        ),
        raya,
      ],
    );
  }
}

/// Rayita dorada bajo el saludo.
class _RayaDorada extends StatelessWidget {
  const _RayaDorada();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 3,
      decoration: BoxDecoration(
        color: _Paleta.dorado,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// El aviso de que hoy solo hay una liga. Se conserva entero, pero
/// plegado: cerrado es un renglón, y quien quiera saber lo abre. Así la
/// pantalla de entrada no se satura.
class _AvisoUnaSolaLiga extends StatefulWidget {
  const _AvisoUnaSolaLiga();

  @override
  State<_AvisoUnaSolaLiga> createState() => _AvisoUnaSolaLigaState();
}

class _AvisoUnaSolaLigaState extends State<_AvisoUnaSolaLiga> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _Paleta.verdeSuave,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Todo el encabezado es tocable, no solo la flecha.
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.groups_rounded,
                    size: 22,
                    color: _Paleta.verde,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gracias por pasar por aquí',
                          style: TextStyle(
                            fontFamily: _kFuente,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _Paleta.verdeOscuro,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Conoce cómo funciona nuestra liga.',
                          style: TextStyle(
                            fontFamily: _kFuente,
                            fontSize: 12.5,
                            color: _Paleta.textoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierto ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _Paleta.verde,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _abierto
                ? const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(color: Color(0x33245C39), height: 18),
                        _Parrafo(
                          titulo: '¿Eres de la familia?',
                          cuerpo:
                              '¡Bienvenido! Toca «Crear cuenta» y pon el PIN '
                              'familiar. Si no lo sabes, pídeselo a cualquiera '
                              'que ya esté dentro.',
                        ),
                        SizedBox(height: 12),
                        _Parrafo(
                          titulo: '¿Llegaste de fuera?',
                          cuerpo:
                              'Por ahora Kapicúa lleva una sola liga, así que '
                              'todavía no puedes crear la tuya. Estamos en '
                              'eso. Mientras tanto, entra con «Jugar sin '
                              'cuenta»: anotas tus partidas igual, con tus '
                              'propios jugadores.',
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Un bloque del aviso: un titulito y su explicación.
class _Parrafo extends StatelessWidget {
  final String titulo;
  final String cuerpo;

  const _Parrafo({required this.titulo, required this.cuerpo});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$titulo ',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: _Paleta.verdeOscuro,
            ),
          ),
          TextSpan(text: cuerpo),
        ],
      ),
      style: const TextStyle(
        fontFamily: _kFuente,
        fontSize: 12.5,
        height: 1.5,
        color: _Paleta.textoSecundario,
      ),
    );
  }
}
