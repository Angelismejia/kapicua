import 'package:flutter/material.dart';

/// Medidas de assets/certificado.png (1492x1054), tomadas a mano sobre la
/// plantilla.
class CertificatePositions {
  static const double canvasWidth = 1492;
  static const double canvasHeight = 1054;

  // Más bajo que 2.0 = imagen más liviana = el navegador tarda menos en
  // "dibujar" el PDF antes de poder imprimir, sin perder nitidez notoria.
  static const double capturePixelRatio = 1.5;

  static const Color accentColor = Color(0xFF16302A);
  static const Color bodyTextColor = Color(0xFF1A1A22);

  /// Tono exacto del fondo de la plantilla, para que los recuadros que tapan
  /// el texto de ejemplo no se noten.
  static const Color coverColor = Color(0xFFFDFCF8);

  static const double nameBoxTop = 388;
  static const double nameBoxLeft = 260;
  static const double nameBoxWidth = 970;
  static const double nameBoxHeight = 190;
  static const String nameFontFamily = 'AlexBrush';
  static const double nameFontSize = 68;

  // La plantilla trae una rayita dorada bajo el nombre, pero el recuadro que
  // tapa el nombre de ejemplo la borra (los rabitos de las letras bajan hasta
  // pasarla), así que hay que volver a dibujarla en el mismo sitio.
  static const Color dividerColor = Color(0xFFB99355);
  static const double dividerTop = 549;
  static const double dividerLeft = 400;
  static const double dividerWidth = 690;
  static const double dividerHeight = 24;
  static const double dividerLineThickness = 2;
  static const double dividerDiamondSize = 15;
  static const double dividerDiamondGap = 10;

  // Cubre el párrafo y la línea "¡Felicidades, campeón!" juntos.
  static const double paragraphBoxTop = 583;
  static const double paragraphBoxLeft = 260;
  static const double paragraphBoxWidth = 970;
  static const double paragraphBoxHeight = 228;
  static const String paragraphFontFamily = 'AlegreyaSans';
  // 20 quedaba mucho más chico que el párrafo impreso en la plantilla; 24 con
  // este interlineado deja las mismas 4 líneas aireadas del diseño original.
  static const double paragraphFontSize = 24;
  static const double paragraphLineHeight = 1.45;

  // --- Firmas ---------------------------------------------------------
  // Los nombres vienen impresos en la plantilla. Medidos sobre el PNG:
  // la firma de la izquierda ocupa y 855..897 y x 363..611, con la
  // rayita dorada en y 902 y el rotulo "Presidente" en y 918..935. Se
  // tapa solo la franja de la firma: la raya y el rotulo se dejan como
  // estan.
  static const double signatureBoxTop = 846;
  static const double signatureBoxHeight = 54;
  static const double signatureLeftBoxLeft = 328;
  static const double signatureLeftBoxWidth = 296;
  static const double signatureRightBoxLeft = 918;
  static const double signatureRightBoxWidth = 296;
  static const String signatureFontFamily = 'AlexBrush';
  static const double signatureFontSize = 54;

  /// Los nombres que ya trae impresos la plantilla. Si no se cambian, no
  /// se tapa nada y el certificado sale tal cual estaba.
  static const String defaultPresident = 'Angel Andy Mejia';
  static const String defaultSecretary = 'Bladimir Melo';
}

/// Medidas de assets/subcampeon.png (1536x1024), tomadas a mano sobre la
/// plantilla igual que se hizo para CertificatePositions.
class RunnerUpCertificatePositions {
  static const double canvasWidth = 1536;
  static const double canvasHeight = 1024;

  static const double capturePixelRatio = 1.5;

  static const Color accentColor = Color(0xFF0A285C);
  static const Color bodyTextColor = Color(0xFF161814);

  /// El fondo de subcampeon.png es un gris casi blanco, no blanco puro: con
  /// Colors.white los recuadros que tapan el texto de ejemplo se veían como
  /// parches más claros.
  static const Color coverColor = Color(0xFFFCFCFC);

  static const double nameBoxTop = 380;
  static const double nameBoxLeft = 300;
  static const double nameBoxWidth = 940;
  static const double nameBoxHeight = 110;
  static const String nameFontFamily = 'AlexBrush';
  static const double nameFontSize = 70;

  // Cubre el párrafo y la línea "¡Felicidades, segundo lugar!" juntos,
  // igual que CertificatePositions cubre el párrafo y "¡Felicidades,
  // campeón!" en un solo bloque.
  static const double paragraphBoxTop = 510;
  static const double paragraphBoxLeft = 280;
  static const double paragraphBoxWidth = 980;
  static const double paragraphBoxHeight = 270;
  static const String paragraphFontFamily = 'AlegreyaSans';
  static const double paragraphFontSize = 24;

  // Misma idea que en el campeon. Aqui la firma es mas pequena y de
  // palo seco: y 825..847, con la raya en y 853 y el rotulo en y 866.
  static const double signatureBoxTop = 816;
  static const double signatureBoxHeight = 34;
  static const double signatureLeftBoxLeft = 356;
  static const double signatureLeftBoxWidth = 314;
  static const double signatureRightBoxLeft = 866;
  static const double signatureRightBoxWidth = 314;
  static const String signatureFontFamily = 'AlegreyaSans';
  static const double signatureFontSize = 30;

  static const String defaultPresident = 'Angel Andy Mejia';
  static const String defaultSecretary = 'Bladimir Melo';
}
