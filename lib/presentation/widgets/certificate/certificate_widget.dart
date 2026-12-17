import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'certificate_positions.dart';

class CertificateWidget extends StatelessWidget {
  final String winnerName;
  final String monthLabel;
  final int totalScore;

  /// La plantilla de fondo. Por omisión la grande, que es la que hay que
  /// usar para imprimir y exportar. El carrusel de Inicio pasa la
  /// liviana: ahí el certificado se ve del tamaño de un sello y la
  /// grande son 1,2 MB que retrasarían la carga de Inicio.
  final String assetPath;

  /// Quienes firman. Si se dejan como vienen, no se toca nada: la
  /// plantilla ya los trae impresos y se ven mejor que cualquier cosa
  /// que dibujemos encima. Solo si se cambian se tapa y se reescribe.
  final String president;
  final String secretary;

  const CertificateWidget({
    super.key,
    required this.winnerName,
    required this.monthLabel,
    required this.totalScore,
    this.assetPath = 'assets/certificado.png',
    this.president = CertificatePositions.defaultPresident,
    this.secretary = CertificatePositions.defaultSecretary,
  });

  /// Tapa el nombre impreso y escribe el nuevo, centrado donde estaba.
  Widget _firma(String nombre, double left, double width) {
    return Positioned(
      top: CertificatePositions.signatureBoxTop,
      left: left,
      width: width,
      height: CertificatePositions.signatureBoxHeight,
      child: ColoredBox(
        color: CertificatePositions.coverColor,
        // Un nombre largo se achica en vez de salirse: medido, "Juan
        // Carlos Pérez" en cursiva ocupa 389 px y el hueco entre la
        // rayita y el sello son 296.
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              nombre,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: CertificatePositions.signatureFontFamily,
                fontSize: CertificatePositions.signatureFontSize,
                color: CertificatePositions.accentColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: _buildCertificate(context),
    );
  }

  Widget _buildCertificate(BuildContext context) {
    return SizedBox(
      width: CertificatePositions.canvasWidth,
      height: CertificatePositions.canvasHeight,
      child: Stack(
        children: [
          Image.asset(
            assetPath,
            width: CertificatePositions.canvasWidth,
            height: CertificatePositions.canvasHeight,
            fit: BoxFit.fill,
          ),
          // Tapa el nombre de ejemplo del diseño original
          Positioned(
            top: CertificatePositions.nameBoxTop,
            left: CertificatePositions.nameBoxLeft,
            width: CertificatePositions.nameBoxWidth,
            height: CertificatePositions.nameBoxHeight,
            child: Container(color: CertificatePositions.coverColor),
          ),
          // Tapa el párrafo de ejemplo del diseño original
          Positioned(
            top: CertificatePositions.paragraphBoxTop,
            left: CertificatePositions.paragraphBoxLeft,
            width: CertificatePositions.paragraphBoxWidth,
            height: CertificatePositions.paragraphBoxHeight,
            child: Container(color: CertificatePositions.coverColor),
          ),
          Positioned(
            top: CertificatePositions.nameBoxTop,
            left: CertificatePositions.nameBoxLeft,
            width: CertificatePositions.nameBoxWidth,
            height: CertificatePositions.nameBoxHeight,
            child: Center(
              child: Text(
                winnerName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: CertificatePositions.nameFontFamily,
                  fontSize: CertificatePositions.nameFontSize,
                  color: CertificatePositions.accentColor,
                ),
              ),
            ),
          ),
          // Repone la rayita dorada bajo el nombre que borró el recuadro blanco
          const Positioned(
            top: CertificatePositions.dividerTop,
            left: CertificatePositions.dividerLeft,
            width: CertificatePositions.dividerWidth,
            height: CertificatePositions.dividerHeight,
            child: _NameDivider(),
          ),
          Positioned(
            top: CertificatePositions.paragraphBoxTop,
            left: CertificatePositions.paragraphBoxLeft,
            width: CertificatePositions.paragraphBoxWidth,
            height: CertificatePositions.paragraphBoxHeight,
            child: Column(
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontFamily: CertificatePositions.paragraphFontFamily,
                      fontSize: CertificatePositions.paragraphFontSize,
                      height: CertificatePositions.paragraphLineHeight,
                      color: CertificatePositions.bodyTextColor,
                    ),
                    children: [
                      const TextSpan(
                        text:
                            'Por su sobresaliente desempeño en el Torneo de Dominó de ',
                      ),
                      TextSpan(
                        text: monthLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: CertificatePositions.accentColor,
                        ),
                      ),
                      const TextSpan(
                        text: ', logrando un impresionante puntaje de ',
                      ),
                      TextSpan(
                        text: '$totalScore puntos',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: CertificatePositions.accentColor,
                        ),
                      ),
                      const TextSpan(
                        text:
                            ', posicionándose como el mejor jugador del mes y superando a '
                            'todos los competidores. Este reconocimiento destaca su estrategia, '
                            'habilidad y dedicación en cada partida.',
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  '¡Felicidades, campeón!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: CertificatePositions.paragraphFontFamily,
                    fontSize: CertificatePositions.paragraphFontSize,
                    fontWeight: FontWeight.bold,
                    color: CertificatePositions.accentColor,
                  ),
                ),
              ],
            ),
          ),
          if (president != CertificatePositions.defaultPresident)
            _firma(
              president,
              CertificatePositions.signatureLeftBoxLeft,
              CertificatePositions.signatureLeftBoxWidth,
            ),
          if (secretary != CertificatePositions.defaultSecretary)
            _firma(
              secretary,
              CertificatePositions.signatureRightBoxLeft,
              CertificatePositions.signatureRightBoxWidth,
            ),
        ],
      ),
    );
  }
}

/// Línea dorada con un rombo en el centro, calcada de la que trae
/// assets/certificado.png debajo del nombre.
class _NameDivider extends StatelessWidget {
  const _NameDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: _DividerLine(fadeToLeft: true)),
        const SizedBox(width: CertificatePositions.dividerDiamondGap),
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: CertificatePositions.dividerDiamondSize,
            height: CertificatePositions.dividerDiamondSize,
            color: CertificatePositions.dividerColor,
          ),
        ),
        const SizedBox(width: CertificatePositions.dividerDiamondGap),
        const Expanded(child: _DividerLine(fadeToLeft: false)),
      ],
    );
  }
}

/// Medio trazo de la línea: se desvanece hacia el extremo de afuera igual que
/// en la plantilla.
class _DividerLine extends StatelessWidget {
  final bool fadeToLeft;

  const _DividerLine({required this.fadeToLeft});

  @override
  Widget build(BuildContext context) {
    const color = CertificatePositions.dividerColor;
    return Container(
      height: CertificatePositions.dividerLineThickness,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: fadeToLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: fadeToLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: const [Color(0x00B99355), color, color],
          stops: const [0, 0.3, 1],
        ),
      ),
    );
  }
}
