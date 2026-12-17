import 'package:flutter/services.dart';

/// AlegreyaSans la usan solo los certificados, pero Flutter web se baja
/// al arrancar todas las tipografías declaradas en pubspec. Son 106 KB
/// que pagaba todo el que entraba a la app, imprimiera un certificado o
/// no — que es casi todo el mundo.
///
/// Aquí va como recurso suelto y se registra la primera vez que hace
/// falta. Mientras no esté, el texto sale con la tipografía por
/// defecto; al cargarse, Flutter vuelve a dibujar solo.
class CertificateFonts {
  CertificateFonts._();

  static Future<void>? _cargando;

  /// Registra AlegreyaSans una sola vez. Llamarla de más no cuesta: la
  /// segunda y siguientes devuelven la misma promesa.
  static Future<void> ensureLoaded() {
    return _cargando ??= _cargar();
  }

  static Future<void> _cargar() async {
    try {
      final loader = FontLoader('AlegreyaSans')
        ..addFont(rootBundle.load('assets/fonts/AlegreyaSans-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/AlegreyaSans-Bold.ttf'));
      await loader.load();
    } catch (_) {
      // Si no se puede cargar, el certificado sale con la tipografía
      // por defecto. Feo, pero mejor que una pantalla rota — y se
      // vuelve a intentar la próxima vez que se abra uno.
      _cargando = null;
      rethrow;
    }
  }
}
