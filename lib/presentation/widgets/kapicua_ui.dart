import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_hero_header.dart' show HeroPalette;

/// Los estilos que comparten Estadísticas, Certificados, Reglas y Liga,
/// sacados del rediseño de Inicio para que las cinco pantallas se vean
/// como la misma aplicación.
///
/// Inicio no usa este archivo a propósito: sus tarjetas ya estaban
/// hechas y tocarlas para compartir código sería arriesgar lo que ya
/// funciona a cambio de nada. Los valores de aquí son los suyos.

/// Tonos que cambian con el tema. Mismos valores que usa Inicio.
const _kDarkCard = Color(0xFF1E2620);
const _kDarkText = Color(0xFFEDF2ED);
const _kDarkMuted = Color(0xFFA9B4AA);
const _kDarkLightGreen = Color(0xFF203A28);
const _kDarkBorde = Color(0x14FFFFFF);
const _kBorde = Color(0xFFECEFE9);

extension KapicuaColores on BuildContext {
  bool get esOscuro => Theme.of(this).brightness == Brightness.dark;

  /// Fondo de la pantalla, detrás de las tarjetas. En claro es el
  /// mismo gris cálido de Inicio; en oscuro hay que dejárselo al tema,
  /// porque si se fija el claro el texto suelto (los títulos de
  /// sección) queda blanco sobre blanco.
  Color get kFondo => esOscuro
      ? Theme.of(this).scaffoldBackgroundColor
      : HeroPalette.background;

  /// Fondo de las tarjetas blancas.
  Color get kFondoTarjeta => esOscuro ? _kDarkCard : Colors.white;

  /// Texto principal.
  Color get kTexto => esOscuro ? _kDarkText : HeroPalette.textPrimary;

  /// Texto secundario, el de las descripciones.
  Color get kTextoSuave => esOscuro ? _kDarkMuted : HeroPalette.textSecondary;

  /// Verde pastel: fondo de los cuadritos de icono y de los avisos.
  Color get kVerdePastel =>
      esOscuro ? _kDarkLightGreen : HeroPalette.lightGreen;

  /// El verde que se lee sobre el pastel y sobre las tarjetas blancas.
  Color get kVerdeLegible =>
      esOscuro ? const Color(0xFF8FD4A0) : HeroPalette.primaryGreen;

  Color get kBorde => esOscuro ? _kDarkBorde : _kBorde;
}

/// La decoración de las tarjetas: radio 20, borde finísimo y una sombra
/// que apenas se nota. Igual que las de Inicio.
BoxDecoration kTarjeta(BuildContext context) {
  return BoxDecoration(
    color: context.kFondoTarjeta,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: context.kBorde),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: context.esOscuro ? 0.22 : 0.04),
        blurRadius: 14,
        offset: const Offset(0, 5),
      ),
    ],
  );
}

/// Se encoge un pelín al presionar, para que los toques se sientan.
class KEscalaAlTocar extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const KEscalaAlTocar({super.key, required this.child, required this.onTap});

  @override
  State<KEscalaAlTocar> createState() => _KEscalaAlTocarState();
}

class _KEscalaAlTocarState extends State<KEscalaAlTocar> {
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

/// Encabezado verde y compacto, con la misma onda de Inicio pero sin
/// logo, saludo ni foto: aquí solo hacen falta el título y, si acaso,
/// una línea debajo y un botón a la derecha.
class KEncabezado extends StatelessWidget {
  final String titulo;
  final Widget? accion;

  const KEncabezado({super.key, required this.titulo, this.accion});

  @override
  Widget build(BuildContext context) {
    final oscuro = context.esOscuro;
    final arriba = MediaQuery.paddingOf(context).top;

    return ClipPath(
      clipper: const _OndaCompacta(),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: oscuro
                ? const [Color(0xFF10300E), HeroPalette.darkGreen]
                : const [HeroPalette.darkGreen, HeroPalette.primaryGreen],
          ),
        ),
        child: Padding(
          // La onda se come unos 23 px de abajo: con 26 de relleno el
          // botón quedaba casi tocándola. Con 40 queda holgado, y el
          // mismo número en las cuatro pantallas las deja iguales.
          padding: EdgeInsets.fromLTRB(20, arriba + 14, 20, 40),
          // Alto fijo: sin esto, Certificados (la única sin botón) se
          // quedaba 19 px más baja que las demás y al cambiar de
          // pestaña se veía el salto. 44 es el alto del botón.
          child: SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      height: 1.15,
                      color: Colors.white,
                    ),
                  ),
                ),
                ?accion,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OndaCompacta extends CustomClipper<Path> {
  const _OndaCompacta();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    // En proporción al ancho, como la de Inicio: así no se aplana en
    // una tablet ni se vuelve abrupta en un teléfono angosto.
    final a = math.min(w * 0.045, 18.0);
    final base = h - a * 1.3;
    return Path()
      ..lineTo(0, base - a * 0.1)
      ..quadraticBezierTo(w * 0.26, base + a * 1.05, w * 0.54, base + a * 0.15)
      ..quadraticBezierTo(w * 0.8, base - a * 0.8, w, base + a * 0.3)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _OndaCompacta oldClipper) => false;
}

/// Botón de icono para el encabezado verde: translúcido sobre el verde,
/// con área táctil cómoda.
class KBotonEncabezado extends StatelessWidget {
  final IconData icono;
  final String tooltip;
  final VoidCallback onTap;

  const KBotonEncabezado({
    super.key,
    required this.icono,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: KEscalaAlTocar(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icono, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}

/// El rótulo que separa secciones, como «Acciones rápidas» en Inicio.
class KTituloSeccion extends StatelessWidget {
  final String texto;
  final Widget? accion;

  const KTituloSeccion(this.texto, {super.key, this.accion});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: context.kTexto,
            ),
          ),
        ),
        ?accion,
      ],
    );
  }
}

/// El botón verde de Inicio: relleno, radio 14 y el texto en Poppins.
class KBotonVerde extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final VoidCallback? onTap;
  final bool anchoCompleto;

  const KBotonVerde({
    super.key,
    required this.texto,
    required this.onTap,
    this.icono,
    this.anchoCompleto = false,
  });

  @override
  Widget build(BuildContext context) {
    final apagado = onTap == null;
    final boton = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: apagado
            ? HeroPalette.primaryGreen.withValues(alpha: 0.4)
            : HeroPalette.primaryGreen,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Row(
          mainAxisSize: anchoCompleto ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icono != null) ...[
              Icon(icono, color: Colors.white, size: 19),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return KEscalaAlTocar(
      onTap: onTap,
      child: anchoCompleto
          ? SizedBox(width: double.infinity, child: boton)
          : boton,
    );
  }
}

/// La tarjeta de «Inicia una nueva partida», reutilizable: icono sobre
/// verde pastel, título, descripción y un botón verde a la derecha.
class KTarjetaAccion extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final String textoBoton;
  final IconData? iconoBoton;
  final VoidCallback? onTap;

  const KTarjetaAccion({
    super.key,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.textoBoton,
    required this.onTap,
    this.iconoBoton,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cajas) {
        // En 320 y 360 px el texto se queda sin sitio entre el icono y
        // el botón; aquí todo encoge un punto y los textos envuelven
        // las líneas que hagan falta en vez de recortarse.
        final estrecho = cajas.maxWidth < 370;
        // Hasta 400 px el botón al lado deja al texto tan poco sitio
        // que el título se parte en dos o tres líneas; ahí el botón
        // baja y ocupa el ancho completo. Un iPhone 15 (390) entra en
        // este caso, así que es el aspecto más común, no la excepción.
        final apilado = cajas.maxWidth < 400;
        final relleno = estrecho ? 14.0 : 18.0;
        final cuadro = estrecho ? 40.0 : 46.0;

        final boton = KBotonVerde(
          texto: textoBoton,
          icono: iconoBoton,
          anchoCompleto: apilado,
          onTap: onTap,
        );

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: relleno,
            vertical: estrecho ? 13 : 16,
          ),
          decoration: kTarjeta(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: cuadro,
                    height: cuadro,
                    decoration: BoxDecoration(
                      color: context.kVerdePastel,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      icono,
                      size: estrecho ? 21 : 24,
                      color: context.kVerdeLegible,
                    ),
                  ),
                  SizedBox(width: estrecho ? 10 : 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          titulo,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: estrecho ? 15 : 16,
                            height: 1.2,
                            color: context.kTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          descripcion,
                          style: TextStyle(
                            fontFamily: 'DMSans',
                            fontSize: estrecho ? 11.5 : 12.5,
                            height: 1.3,
                            color: context.kTextoSuave,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!apilado) ...[SizedBox(width: estrecho ? 8 : 12), boton],
                ],
              ),
              if (apilado) ...[const SizedBox(height: 12), boton],
            ],
          ),
        );
      },
    );
  }
}

/// Tarjeta blanca sin más: la base de casi todo lo demás.
class KTarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const KTarjeta({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final caja = Container(
      width: double.infinity,
      padding: padding,
      decoration: kTarjeta(context),
      child: child,
    );
    if (onTap == null) return caja;
    return KEscalaAlTocar(onTap: onTap, child: caja);
  }
}

/// Etiqueta pequeña de estado: «Provisional», «Oficial», etc.
class KEtiqueta extends StatelessWidget {
  final String texto;
  final IconData? icono;
  final Color? fondo;
  final Color? color;

  const KEtiqueta(this.texto, {super.key, this.icono, this.fondo, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.kVerdeLegible;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: fondo ?? context.kVerdePastel,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Text(
            texto,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              fontSize: 11,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mensaje para cuando una lista está vacía, en vez de dejar el hueco.
class KVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? descripcion;

  const KVacio({
    super.key,
    required this.icono,
    required this.titulo,
    this.descripcion,
  });

  @override
  Widget build(BuildContext context) {
    return KTarjeta(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 26),
      child: Column(
        children: [
          Icon(icono, size: 34, color: context.kVerdeLegible),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: context.kTexto,
            ),
          ),
          if (descripcion != null) ...[
            const SizedBox(height: 6),
            Text(
              descripcion!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'DMSans',
                fontSize: 13,
                height: 1.4,
                color: context.kTextoSuave,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
