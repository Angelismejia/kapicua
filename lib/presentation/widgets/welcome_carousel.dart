import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Carrusel de bienvenida de Inicio.
///
/// Cada cuadro es un Stack: la fotografía con un desenfoque ligero, una
/// capa oscura que la calma, y encima el mensaje centrado dentro de dos
/// contenedores redondeados. El texto es interfaz de verdad, nunca va
/// incrustado en la imagen.

const Color _kVerdeOscuro = Color(0xFF1E4411);
const Color _kVerdeLimaSuave = Color(0xFFC6DC5A);
const Color _kVerdeLimaTrazo = Color(0xFFC6DC5A);
const Color _kTextoDescripcion = Color(0xFF2C5417);

/// Un mensaje del carrusel. [imagen] en null = cuadro sin foto (el del
/// campeón del mes, que se pinta sobre el verde de la marca).
class SlideBienvenida {
  final String titulo;
  final String descripcion;
  final String? imagen;
  final bool esCampeon;

  /// Si se le pasa, el cuadro entero se puede tocar y aparece debajo un
  /// pie que dice a dónde lleva. En null, el cuadro es solo de leer.
  final VoidCallback? alTocar;

  /// El texto de ese pie, p. ej. «Ver estadísticas».
  final String? textoAccion;

  /// Un fondo dibujado en vez de una fotografía — lo usa el cuadro del
  /// certificado, que no es una imagen sino el certificado de verdad.
  final Widget? fondo;

  /// Si el fondo lleva desenfoque. La foto de la mesa con la cerveza va
  /// nítida a propósito, y el certificado también: la gracia es verlo.
  final bool desenfocar;

  /// Solo la píldora del título, pegada abajo, dejando ver el fondo.
  final bool soloTitulo;

  /// Habla de la liga de la familia. A quien entra sin cuenta no le
  /// dice nada: no es su casa ni su gente.
  final bool soloFamilia;

  const SlideBienvenida({
    required this.titulo,
    this.descripcion = '',
    this.imagen,
    this.esCampeon = false,
    this.alTocar,
    this.textoAccion,
    this.fondo,
    this.desenfocar = true,
    this.soloTitulo = false,
    this.soloFamilia = false,
  });
}

const List<SlideBienvenida> kSlidesFijos = [
  SlideBienvenida(
    titulo: '¡Bienvenido a la liga de Kapicúa!',
    descripcion: 'Tu lugar para jugar, competir y compartir buenos momentos.',
    imagen: 'assets/carrusel_mesa.webp',
    desenfocar: false,
  ),
  SlideBienvenida(
    titulo: '¡El dominó nos une!',
    descripcion: 'Más partidas, más risas y nuevas historias que contar.',
    imagen: 'assets/carrusel_mesa_amigos.webp',
  ),
  SlideBienvenida(
    titulo: '¡Que comience la partida!',
    descripcion:
        'Reúne a tus jugadores, registra tus partidas y demuestra quién '
        'manda en la mesa.',
    imagen: 'assets/carrusel_fichas.webp',
  ),
  SlideBienvenida(
    titulo: 'Una vez más, reunidos en casa de Vallejo.',
    descripcion:
        'Familia, amigos, chercha y mucho dominó. ¡A disfrutar y que gane '
        'el mejor!',
    imagen: 'assets/carrusel_colores.webp',
    soloFamilia: true,
  ),
];

class WelcomeCarousel extends StatefulWidget {
  /// Cuadros que se añaden al final de los cuatro fijos: el del campeón
  /// del mes y el del certificado del mes pasado. Salen de los datos que
  /// Inicio ya tiene cargados; si no hay ninguno, el carrusel es de
  /// cuatro.
  final List<SlideBienvenida> extras;

  /// Quien entra sin cuenta no ve los cuadros de la liga familiar.
  final bool esInvitado;

  const WelcomeCarousel({
    super.key,
    this.extras = const [],
    this.esInvitado = false,
  });

  @override
  State<WelcomeCarousel> createState() => _WelcomeCarouselState();
}

class _WelcomeCarouselState extends State<WelcomeCarousel> {
  static const Duration _espera = Duration(seconds: 7);
  static const Duration _fundido = Duration(milliseconds: 500);

  final PageController _pc = PageController();
  Timer? _timer;
  int _pagina = 0;
  bool _precargado = false;

  List<SlideBienvenida> get _slides => [
    for (final s in kSlidesFijos)
      if (!widget.esInvitado || !s.soloFamilia) s,
    ...widget.extras,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precargado) {
      _precargado = true;
      // Solo la primera. Precargar las cuatro de golpe eran ~139 KB
      // compitiendo con lo que Inicio necesita para pintarse; las
      // demás las pide el PageView cuando toca, que además prepara el
      // cuadro siguiente antes de que se vea.
      final primera = kSlidesFijos.first.imagen;
      if (primera != null) {
        precacheImage(AssetImage(primera), context);
      }
    }
    final menosMovimiento =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (menosMovimiento) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(_espera, (_) => _avanzar());
    }
  }

  void _avanzar() {
    if (!mounted || !_pc.hasClients) return;
    final siguiente = (_pagina + 1) % _slides.length;
    _pc.animateToPage(siguiente, duration: _fundido, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;

    return LayoutBuilder(
      builder: (context, cajas) {
        final ancho = cajas.maxWidth;
        // Alto constante: el contenido de abajo no se mueve al cambiar
        // de mensaje, pase lo que pase con el largo del texto. Bajo a
        // propósito: el carrusel no debe comerse la pantalla de Inicio.
        final alto = (ancho * 0.50).clamp(172.0, 208.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: alto,
              child: PageView.builder(
                controller: _pc,
                itemCount: slides.length,
                onPageChanged: (i) {
                  setState(() => _pagina = i);
                  // Al deslizar a mano, el reloj vuelve a empezar: si no,
                  // el cambio automático llegaba justo tras el gesto.
                  if (_timer != null) {
                    _timer!.cancel();
                    _timer = Timer.periodic(_espera, (_) => _avanzar());
                  }
                },
                itemBuilder: (context, i) => _Slide(slide: slides[i]),
              ),
            ),
            const SizedBox(height: 10),
            _Puntos(total: slides.length, activo: _pagina),
          ],
        );
      },
    );
  }
}

class _Puntos extends StatelessWidget {
  final int total;
  final int activo;

  const _Puntos({required this.total, required this.activo});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == activo ? 9 : 8,
            height: i == activo ? 9 : 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == activo
                  ? const Color(0xFF2D681F)
                  : const Color(0xFFB9D8A8),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Un cuadro del carrusel
// ---------------------------------------------------------------------

class _Slide extends StatefulWidget {
  final SlideBienvenida slide;

  const _Slide({required this.slide});

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _ac.value = 1;
    } else if (!_ac.isAnimating && _ac.value == 0) {
      _ac.forward();
    }
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.slide;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, cajas) {
            final ancho = cajas.maxWidth;

            final cuadro = Stack(
              fit: StackFit.expand,
              children: [
                // 1. El fondo: el certificado, una fotografía o, si no
                //    hay ninguno, el verde de la marca.
                RepaintBoundary(child: _Fondo(slide: s)),

                // 2. Capa oscura sobre las fotos. Sobre el certificado
                //    no va ninguna: taparlo era justo lo que no se
                //    quería.
                DecoratedBox(
                  decoration: s.soloTitulo
                      // Sobre el certificado, apenas una sombra abajo
                      // para que se lea la píldora; nada que lo tape.
                      ? const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00101F0A), Color(0x59101F0A)],
                            stops: [0.74, 1],
                          ),
                        )
                      : const BoxDecoration(color: Color(0x6B101F0A)),
                ),

                // 3. El mensaje, centrado sobre la fotografía.
                //    AnimatedSwitcher lo funde al cambiar de cuadro.
                Align(
                  alignment: s.soloTitulo
                      ? Alignment.bottomCenter
                      : Alignment.center,
                  child: AnimatedBuilder(
                    animation: _ac,
                    builder: (context, child) {
                      final t = Curves.easeOutCubic.transform(
                        _ac.value.clamp(0.0, 1.0),
                      );
                      return Opacity(
                        opacity: _ac.value.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, (1 - t) * 12),
                          child: child,
                        ),
                      );
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 500),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (actual, anteriores) => Stack(
                        alignment: Alignment.center,
                        children: [...anteriores, ?actual],
                      ),
                      // Red de seguridad: con un nombre de jugador muy
                      // largo, o con el tipo de letra del sistema más
                      // grande de lo normal, el bloque encoge en vez de
                      // desbordar el cuadro. Si cabe, no hace nada.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _Mensaje(
                          key: ValueKey(s.titulo),
                          slide: s,
                          anchoCuadro: ancho,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );

            if (s.alTocar == null) return cuadro;

            // El cuadro del campeón lleva a Estadísticas. Va con
            // GestureDetector y no con InkWell para no meter una capa
            // de Material encima de la foto: el gesto horizontal se lo
            // sigue quedando el PageView, así que deslizar funciona
            // igual que en los demás cuadros.
            return Semantics(
              button: true,
              label: '${s.titulo}. ${s.textoAccion ?? 'Abrir'}',
              child: GestureDetector(
                onTap: s.alTocar,
                behavior: HitTestBehavior.opaque,
                child: cuadro,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// El fondo de un cuadro: el certificado dibujado, una fotografía (con
/// o sin desenfoque) o el verde de la marca.
class _Fondo extends StatelessWidget {
  final SlideBienvenida slide;

  const _Fondo({required this.slide});

  @override
  Widget build(BuildContext context) {
    if (slide.fondo != null) {
      // De borde a borde, como una foto más. El certificado es más
      // cuadrado que el cuadro, así que se recorta por arriba y por
      // abajo: se ve el título, el nombre y el mes, que es lo que
      // importa de un vistazo. Entero se ve al tocarlo.
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          // Pegado arriba: lo que se recorta es el pie, y queda a la
          // vista el marco dorado, la corona y el encabezado, que es lo
          // que hace que se reconozca como un certificado.
          alignment: Alignment.topCenter,
          child: slide.fondo,
        ),
      );
    }

    if (slide.imagen == null) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2D681F), Color(0xFF4E852F)],
          ),
        ),
      );
    }

    final foto = Image.asset(
      slide.imagen!,
      fit: BoxFit.cover,
      filterQuality: slide.desenfocar
          ? FilterQuality.low
          : FilterQuality.medium,
    );
    if (!slide.desenfocar) return foto;

    return ImageFiltered(
      imageFilter: ui.ImageFilter.blur(
        sigmaX: 2.6,
        sigmaY: 2.6,
        tileMode: TileMode.clamp,
      ),
      // Un pelín más grande: el desenfoque no deja ver el borde de la
      // foto contra el borde del cuadro.
      child: Transform.scale(scale: 1.06, child: foto),
    );
  }
}

/// El mensaje: la coronita, el título en su contenedor verde oscuro y la
/// descripción en el suyo, verde lima suave y algo más estrecho.
class _Mensaje extends StatelessWidget {
  final SlideBienvenida slide;
  final double anchoCuadro;

  const _Mensaje({super.key, required this.slide, required this.anchoCuadro});

  @override
  Widget build(BuildContext context) {
    // Todo sale del ancho del cuadro, rellenos incluidos: al cambiar de
    // pantalla la composición se achica o se estira entera, en vez de
    // que el texto encoja dentro de unos rellenos siempre iguales.
    final tituloMax = (anchoCuadro * 0.060).clamp(16.5, 22.0);
    final descMax = (anchoCuadro * 0.033).clamp(10.5, 12.5);
    final relTituloH = tituloMax * 0.82;
    final relTituloV = tituloMax * 0.46;
    final relDescH = descMax * 1.30;
    final relDescV = descMax * 0.62;

    // El del título es una barra ancha, casi del ancho del cuadro; el de
    // la descripción se ajusta a su texto y queda claramente más
    // estrecho, como en la referencia.
    final anchoTitulo = anchoCuadro * 0.90;
    final topeDesc = anchoCuadro * 0.78;

    // El cuadro del certificado lleva una sola píldora pequeña, para
    // que el certificado se vea y no quede tapado.
    if (slide.soloTitulo) {
      final chico = descMax * 0.96;
      return Padding(
        padding: EdgeInsets.only(bottom: chico * 0.55),
        child: Container(
          constraints: BoxConstraints(maxWidth: anchoCuadro * 0.86),
          padding: EdgeInsets.symmetric(
            horizontal: chico * 1.1,
            vertical: chico * 0.42,
          ),
          decoration: BoxDecoration(
            color: _kVerdeOscuro,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  slide.titulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: chico,
                    color: Colors.white,
                  ),
                ),
              ),
              if (slide.textoAccion != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: chico * 1.3,
                  color: _kVerdeLimaSuave,
                ),
            ],
          ),
        ),
      );
    }

    return Padding(
      // Pegado abajo necesita aire; centrado no lo necesita.
      padding: EdgeInsets.only(bottom: slide.soloTitulo ? 12 : 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Coronita de contorno, discreta, justo encima del título.
          if (!slide.soloTitulo) ...[
            CustomPaint(
              size: Size(tituloMax * 0.82, tituloMax * 0.56),
              painter: _Corona(),
            ),
            const SizedBox(height: 9),
          ],

          // Título: barra verde oscuro de bordes completamente redondos.
          Container(
            width: anchoTitulo,
            padding: EdgeInsets.symmetric(
              horizontal: relTituloH,
              vertical: relTituloV,
            ),
            decoration: BoxDecoration(
              color: _kVerdeOscuro,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: _TextoAjustado(
              texto: slide.titulo,
              anchoMax: anchoTitulo - relTituloH * 2,
              tamanoMax: tituloMax,
              tamanoMin: tituloMax * 0.70,
              lineasObjetivo: 2,
              ajustarAlTexto: false,
              estilo: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                height: 1.16,
                color: Colors.white,
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (slide.descripcion.isNotEmpty) const SizedBox(height: 11),

          // Descripción: contenedor verde lima, ceñido a su propio texto.
          if (slide.descripcion.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: relDescH,
                vertical: relDescV,
              ),
              decoration: BoxDecoration(
                color: _kVerdeLimaSuave,
                borderRadius: BorderRadius.circular(999),
              ),
              child: _TextoAjustado(
                texto: slide.descripcion,
                anchoMax: topeDesc - relDescH * 2,
                tamanoMax: descMax,
                tamanoMin: descMax * 0.82,
                lineasObjetivo: 3,
                ajustarAlTexto: true,
                estilo: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w400,
                  height: 1.30,
                  color: _kTextoDescripcion,
                ),
              ),
            ),

          // Pie discreto: si el cuadro lleva a algún sitio hay que
          // decirlo, porque una foto no se ve tocable por sí sola.
          if (slide.textoAccion != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  slide.textoAccion!,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: descMax * 0.88,
                    color: Colors.white,
                    letterSpacing: 0.1,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: descMax * 1.3,
                  color: Colors.white,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Texto que se achica hasta caber entero y que ocupa solo lo que mide:
/// así el contenedor se ajusta al largo del mensaje sin recortarlo.
class _TextoAjustado extends StatelessWidget {
  final String texto;
  final double anchoMax;
  final double tamanoMax;
  final double tamanoMin;
  final int lineasObjetivo;
  final TextStyle estilo;

  /// true: el hueco se ciñe a lo que mide el texto, para que la píldora
  /// crezca con el mensaje. false: ocupa el ancho que le den.
  final bool ajustarAlTexto;

  const _TextoAjustado({
    required this.texto,
    required this.anchoMax,
    required this.tamanoMax,
    required this.tamanoMin,
    required this.lineasObjetivo,
    required this.ajustarAlTexto,
    required this.estilo,
  });

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context);

    TextPainter medir(double tamano) => TextPainter(
      text: TextSpan(
        text: texto,
        style: estilo.copyWith(fontSize: tamano),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: lineasObjetivo,
      textScaler: escala,
    )..layout(maxWidth: anchoMax);

    // Se mide de verdad, no se adivina: se baja medio punto hasta que el
    // texto entra completo en las líneas previstas.
    var tamano = tamanoMax;
    var tp = medir(tamano);
    while (tp.didExceedMaxLines && tamano > tamanoMin) {
      tamano -= 0.5;
      tp = medir(tamano);
    }

    // El contenedor se queda del ancho que de verdad ocupa el texto, no
    // del tope: los mensajes cortos no estiran la píldora.
    return SizedBox(
      width: ajustarAlTexto
          ? math.min(tp.width.ceilToDouble(), anchoMax)
          : anchoMax,
      child: Text(
        texto,
        textAlign: TextAlign.center,
        // Sin maxLines ni overflow: ningún mensaje se recorta.
        softWrap: true,
        style: estilo.copyWith(fontSize: tamano),
      ),
    );
  }
}

/// Coronita de cinco puntas dibujada a trazo: contorno verde lima, sin
/// relleno y sin estridencias.
class _Corona extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(w * 0.08, h * 0.84)
      ..lineTo(w * 0.02, h * 0.18)
      ..lineTo(w * 0.28, h * 0.55)
      ..lineTo(w * 0.50, h * 0.07)
      ..lineTo(w * 0.72, h * 0.55)
      ..lineTo(w * 0.98, h * 0.18)
      ..lineTo(w * 0.92, h * 0.84)
      ..close();

    canvas.drawPath(
      p,
      Paint()
        ..color = _kVerdeLimaTrazo
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, h * 0.11)
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Corona oldDelegate) => false;
}
