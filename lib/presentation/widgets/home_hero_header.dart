import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'showcase_helper.dart';

/// Paleta del encabezado. Se mantiene aquí y no en [AppTheme] porque son
/// los tonos propios del hero (siempre sobre verde oscuro), no los del
/// resto de la app.
class HeroPalette {
  const HeroPalette._();

  static const darkGreen = Color(0xFF194B16);
  static const primaryGreen = Color(0xFF2D681F);
  static const secondaryGreen = Color(0xFF4E852F);
  static const lightGreen = Color(0xFFEAF2E3);
  static const background = Color(0xFFF8F9F6);
  static const textPrimary = Color(0xFF202420);
  static const textSecondary = Color(0xFF757575);
}

/// Encabezado principal de Inicio: fondo verde con degradado, dos ondas
/// en la base, el logo arriba al centro, el saludo a la izquierda y las
/// fichas de dominó apoyadas sobre la curva de la derecha.
///
/// No decide nada por su cuenta: el saludo, el nombre y las acciones se
/// los pasa [HomeTab], que es quien conoce los datos reales.
/// Aire sobre el logo, además de lo que ya reserva el sistema
/// (la muesca o la barra de estado). Sin esto el logo y los iconos
/// quedaban pegados al borde de arriba.
///
/// Lo usan dos sitios a la vez: el relleno del encabezado y el anclaje
/// del sticker de fichas. Si se cambian por separado, el sticker se
/// despega de la fila de iconos.
const double _kAireSuperior = 16;

class HomeHeroHeader extends StatefulWidget {
  /// "Buenos días" / "Buenas tardes" / "Buenas noches", ya resuelto por
  /// quien lo usa según la hora.
  final String greeting;

  /// Nombre real del jugador conectado. Nulo mientras no se sabe todavía
  /// (o si la cuenta aún no está vinculada a un jugador): en ese caso se
  /// muestra solo el saludo, nunca un nombre inventado.
  final String? name;

  /// Foto de perfil del jugador (base64, como se guarda en Firestore).
  /// Nula si todavía no puso ninguna: entonces se ve su inicial.
  final String? photoBase64;
  final bool hasNotifications;

  final VoidCallback onNotificationsTap;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;

  /// Llaves del tour de bienvenida (dueño: MainShell). Nulas si no hay
  /// recorrido en curso.
  final GlobalKey? notifKey;
  final GlobalKey? settingsKey;

  const HomeHeroHeader({
    super.key,
    required this.greeting,
    required this.name,
    required this.photoBase64,
    required this.hasNotifications,
    required this.onNotificationsTap,
    required this.onProfileTap,
    required this.onSettingsTap,
    this.notifKey,
    this.settingsKey,
  });

  @override
  State<HomeHeroHeader> createState() => _HomeHeroHeaderState();
}

class _HomeHeroHeaderState extends State<HomeHeroHeader>
    with TickerProviderStateMixin {
  /// Dos relojes separados y nada más: la entrada corre una sola vez al
  /// abrir y después queda quieta; el flotar de las fichas es el único
  /// que sigue en bucle, y es un movimiento de 3 px.
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    _entrance.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Si en el sistema está activado "reducir movimiento", el flotar de
    // las fichas no arranca: queda la composición quieta, que es lo que
    // esa opción pide.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _float.stop();
      _float.value = 0;
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // El ancho sale de LayoutBuilder, NO de MediaQuery. En el escritorio
    // la app se dibuja dentro de una columna de 480 px (ver el builder
    // de MaterialApp en main.dart), así que MediaQuery devolvía el ancho
    // de toda la ventana: en una pantalla de 1920 px el saludo se creía
    // con 1700 px de sitio y la composición quedaba descuadrada.
    return LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints.maxWidth),
    );
  }

  Widget _build(BuildContext context, double width) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.paddingOf(context).top;

    // Mobile-first: en pantallas angostas todo encoge un punto para que
    // el saludo y las fichas nunca se pisen.
    final compact = width < 360;
    // El logo manda en el encabezado, así que se recorta el aire a su
    // alrededor en vez de encogerlo a él.
    final logoHeight = compact ? 78.0 : 90.0;
    // A 24 el saludo se partía en dos líneas en un iPhone de 390 px;
    // con 22 entra de una sola, como en la referencia.
    final greetingSize = compact ? 20.0 : 22.0;

    // Las fichas ocupan una fracción del ancho (no un tamaño fijo): así
    // guardan la misma proporción con el saludo en un teléfono angosto
    // que en una tablet.
    // Medido en pantalla: a 0.38 del ancho las fichas bajaban tanto que
    // se metían detrás de la tarjeta de jugadores y del botón Agregar.
    // Con el encabezado ya recortado, este es el tamaño que cabe entero
    // dentro del verde.
    final tilesSize = (width * 0.23).clamp(86.0, 104.0);
    // Separación desde el borde derecho. Antes era negativa y el
    // sticker se salía por el costado.
    final tilesRight = compact ? 4.0 : 10.0;
    // Borde izquierdo real del sticker. El saludo se corta justo antes,
    // así que el texto y las fichas no pueden pisarse por mucho que
    // crezca el nombre del jugador.
    // Positioned(right: R) deja el borde derecho del sticker a R del
    // borde del encabezado, así que su izquierda es width - R - ancho.
    // Antes esto sumaba R en vez de restarlo.
    final tilesLeftEdge = width - tilesRight - tilesSize;

    final fade = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    final slide = Tween<Offset>(
      begin: const Offset(0, -0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic));

    // El encabezado es verde oscuro, así que el reloj y la batería del
    // teléfono deben dibujarse en claro; con el estilo por defecto
    // quedaban en negro sobre el verde y casi no se leían.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Stack(
        // Las fichas asoman por debajo del verde, así que el Stack no
        // puede recortar a sus hijos.
        clipBehavior: Clip.none,
        children: [
          // Onda clara: se ve solo en la franja que la de arriba deja
          // libre. Va primero para quedar por detrás.
          Positioned.fill(
            child: ClipPath(
              clipper: const _WaveClipper(secondary: true),
              child: ColoredBox(
                color: isDark
                    ? const Color(0xFF24511F)
                    : HeroPalette.secondaryGreen,
              ),
            ),
          ),
          // El encabezado propiamente dicho: es el hijo sin posicionar, o
          // sea el que le da el alto al Stack.
          _heroSurface(
            isDark: isDark,
            topInset: topInset,
            compact: compact,
            logoHeight: logoHeight,
            greetingSize: greetingSize,
            greetingMaxWidth: tilesLeftEdge - 16 - 6,
            fade: fade,
            slide: slide,
          ),
          // Fichas: fuera del recorte a propósito, para que se salgan del
          // verde y se apoyen sobre el blanco como en la referencia.
          //
          // Se anclan POR DEBAJO de la fila de iconos, no al borde de
          // abajo. Antes colgaban desde abajo con un desplazamiento fijo,
          // y al agrandar el sticker su borde superior subía hasta tapar
          // la campana y el menú. Así el alto de las fichas ya no puede
          // alcanzar esa fila, por grandes que se pongan.
          Positioned(
            // Justo debajo de la fila de iconos. Entre este tope y su
            // tamaño, el sticker queda contenido en el encabezado: no
            // puede subir hasta la campana ni bajar hasta la tarjeta.
            top: topInset + _kAireSuperior + logoHeight + 2,
            right: tilesRight,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: fade,
                  child: _FloatingTiles(animation: _float, size: tilesSize),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroSurface({
    required bool isDark,
    required double topInset,
    required bool compact,
    required double logoHeight,
    required double greetingSize,
    required double greetingMaxWidth,
    required Animation<double> fade,
    required Animation<Offset> slide,
  }) {
    return ClipPath(
      clipper: const _WaveClipper(),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF10300E), HeroPalette.darkGreen]
                : const [
                    HeroPalette.darkGreen,
                    HeroPalette.primaryGreen,
                    HeroPalette.secondaryGreen,
                  ],
            stops: isDark ? const [0, 1] : const [0, 0.62, 1],
          ),
        ),
        child: Padding(
          // El relleno de abajo deja sitio para las dos ondas, para que
          // el texto nunca quede cortado por la curva.
          padding: EdgeInsets.fromLTRB(16, topInset + _kAireSuperior, 12, 56),
          child: FadeTransition(
            opacity: fade,
            child: SlideTransition(
              position: slide,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TopBar(
                    hasNotifications: widget.hasNotifications,
                    photoBase64: widget.photoBase64,
                    name: widget.name,
                    onProfileTap: widget.onProfileTap,
                    onSettingsTap: widget.onSettingsTap,
                    onNotificationsTap: widget.onNotificationsTap,
                    notifKey: widget.notifKey,
                    settingsKey: widget.settingsKey,
                    logoHeight: logoHeight,
                  ),
                  SizedBox(height: compact ? 2 : 4),
                  _Greeting(
                    greeting: widget.greeting,
                    name: widget.name,
                    fontSize: greetingSize,
                    maxWidth: greetingMaxWidth,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fila de arriba: la foto de perfil a la izquierda, el logo al centro,
/// y notificaciones y configuración a la derecha.
class _TopBar extends StatelessWidget {
  final bool hasNotifications;
  final String? photoBase64;
  final String? name;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onNotificationsTap;
  final GlobalKey? notifKey;
  final GlobalKey? settingsKey;
  final double logoHeight;

  const _TopBar({
    required this.hasNotifications,
    required this.photoBase64,
    required this.name,
    required this.onProfileTap,
    required this.onSettingsTap,
    required this.onNotificationsTap,
    required this.notifKey,
    required this.settingsKey,
    required this.logoHeight,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: logoHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // El logo va centrado respecto al encabezado completo, no al
          // hueco que dejan los iconos: así queda en el eje de la
          // pantalla aunque a un lado haya uno y al otro dos.
          Image.asset(
            'assets/sticker_logo.png',
            height: logoHeight,
            // Mantiene la proporción original del sticker: se limita el
            // alto y el ancho sale solo.
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'Kapicua',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _ProfileAvatar(
              photoBase64: photoBase64,
              name: name,
              onTap: onProfileTap,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                maybeShowcase(
                  key: notifKey,
                  title: 'Notificaciones',
                  description:
                      'Aquí ves tus rachas, aniversario de cuenta y avisos '
                      'de la liga.',
                  child: _HeroIconButton(
                    icon: Icons.notifications_none_rounded,
                    tooltip: 'Notificaciones',
                    onPressed: onNotificationsTap,
                    showDot: hasNotifications,
                  ),
                ),
                maybeShowcase(
                  key: settingsKey,
                  title: 'Configuración',
                  description:
                      'Aquí puedes cambiar tu contraseña y poner una foto '
                      'de perfil.',
                  child: _HeroIconButton(
                    icon: Icons.settings_outlined,
                    tooltip: 'Configuración y ayuda',
                    onPressed: onSettingsTap,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto de perfil, o la inicial del nombre si todavía no hay ninguna.
/// Entrar al perfil se hace tocándola, igual que antes del rediseño.
class _ProfileAvatar extends StatelessWidget {
  final String? photoBase64;
  final String? name;
  final VoidCallback onTap;

  const _ProfileAvatar({
    required this.photoBase64,
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = (name != null && name!.isNotEmpty) ? name! : null;
    final initial = displayName != null ? displayName[0].toUpperCase() : '?';

    return Semantics(
      button: true,
      label: 'Tu perfil',
      child: Tooltip(
        message: 'Tu perfil',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
                  width: 1.5,
                ),
              ),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                backgroundImage: photoBase64 != null
                    ? MemoryImage(base64Decode(photoBase64!))
                    : null,
                child: photoBase64 == null
                    ? Text(
                        initial,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo que se lee debajo del saludo. Arranca con el estado ("listo para
/// jugar") y al rato pasa a la invitación. Son dos frases y se queda en
/// la segunda: no es un carrusel dando vueltas, que cansa la vista.
const List<String> _kSubtitulos = [
  'Listo para jugar dominó.',
  'Registra, compite y gana.',
];

/// Cuánto se lee la primera antes de pasar a la segunda.
const Duration _kEsperaSubtitulo = Duration(seconds: 4);

class _Greeting extends StatefulWidget {
  final String greeting;
  final String? name;
  final double fontSize;
  final double maxWidth;

  const _Greeting({
    required this.greeting,
    required this.name,
    required this.fontSize,
    required this.maxWidth,
  });

  @override
  State<_Greeting> createState() => _GreetingState();
}

class _GreetingState extends State<_Greeting> {
  int _indice = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Si el sistema pide menos movimiento, se queda con la primera y no
    // se programa nada: un texto que cambia solo también es movimiento.
    final menosMovimiento =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (menosMovimiento) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer(_kEsperaSubtitulo, () {
      if (mounted) setState(() => _indice = 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name;
    final greeting = widget.greeting;
    final fontSize = widget.fontSize;
    final maxWidth = widget.maxWidth;
    final displayName = (name != null && name.isNotEmpty) ? name : null;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(maxWidth, 170)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            displayName != null ? '$greeting, $displayName' : greeting,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: fontSize,
              height: 1.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            // El reparto por defecto centra a los dos mientras se
            // cruzan, y aquí el texto va pegado a la izquierda: sin
            // esto la frase se vería corrida justo en el cambio.
            layoutBuilder: (actual, anteriores) => Stack(
              alignment: Alignment.centerLeft,
              children: [...anteriores, ?actual],
            ),
            transitionBuilder: (child, animacion) => FadeTransition(
              opacity: animacion,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(animacion),
                child: child,
              ),
            ),
            child: Text(
              _kSubtitulos[_indice],
              key: ValueKey<int>(_indice),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w400,
                fontSize: fontSize * 0.56,
                height: 1.3,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón de icono del hero: blanco sobre el verde, con el puntito rojo
/// opcional de "tienes algo sin ver".
class _HeroIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showDot;

  const _HeroIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: Icon(icon, color: Colors.white, size: 22),
          tooltip: tooltip,
          onPressed: onPressed,
          padding: EdgeInsets.zero,
          // Más estrechos que los 48 px de serie: con tres iconos a la
          // derecha, el ancho por defecto le comía sitio al logo del
          // centro y lo hacía chocar con ellos.
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        ),
        if (showDot)
          Positioned(
            top: 4,
            right: 4,
            child: IgnorePointer(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4D3D),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: HeroPalette.primaryGreen,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Las dos fichas, con un vaivén muy corto (3 px arriba y abajo, y poco
/// más de medio grado de giro) para que el encabezado respire sin
/// llamar la atención ni costar rendimiento.
class _FloatingTiles extends StatelessWidget {
  final Animation<double> animation;
  final double size;

  const _FloatingTiles({required this.animation, required this.size});

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/sticker_fichas.png',
      width: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );

    return AnimatedBuilder(
      animation: animation,
      // El sticker se construye una sola vez y se pasa como child: la
      // animación solo mueve el resultado, no lo vuelve a crear en cada
      // cuadro.
      child: image,
      builder: (context, child) {
        final t = animation.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(0, math.sin(t) * 3),
          child: Transform.rotate(angle: math.sin(t) * 0.012, child: child),
        );
      },
    );
  }
}

/// Borde inferior ondulado del encabezado. Dos curvas encadenadas (baja
/// a la izquierda, sube a la derecha) en vez de un semicírculo, para que
/// se lea como una onda y no como un recorte.
class _WaveClipper extends CustomClipper<Path> {
  /// La onda de atrás, en verde más claro: la misma curva bajada hasta
  /// el borde del encabezado y con la fase algo corrida, para que asome
  /// como una segunda cresta en vez de un borde paralelo.
  final bool secondary;

  const _WaveClipper({this.secondary = false});

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    // La onda se define en proporción al ancho, así se adapta sola de un
    // iPhone angosto a una tablet sin volverse más plana ni más abrupta.
    final a = math.min(w * 0.045, 18.0);

    // La clara llega hasta el borde de abajo; la principal se queda una
    // franja por encima, y esa diferencia es justo lo que se ve de la
    // segunda onda. Sin esto las dos terminaban recortadas contra el
    // mismo borde y la de atrás no asomaba por ningún lado.
    final base = secondary ? h - a : h - a * 1.9;
    final skew = secondary ? 0.07 : 0.0;

    return Path()
      ..lineTo(0, base - a * 0.1)
      ..quadraticBezierTo(
        w * (0.26 + skew),
        base + a * 1.05,
        w * (0.54 + skew),
        base + a * 0.15,
      )
      ..quadraticBezierTo(w * (0.8 + skew), base - a * 0.8, w, base + a * 0.3)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _WaveClipper oldClipper) =>
      oldClipper.secondary != secondary;
}
