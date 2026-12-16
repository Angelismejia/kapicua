import 'package:flutter/material.dart';

class AppTheme {
  // El verde del rediseño de Inicio (#2D681F) vive dentro de home_tab y
  // home_hero_header, que no usan colorScheme. El seed se queda en el
  // verde original a propósito: de él derivan los acentos de Reglas,
  // Liga, Perfil y los diálogos, y moverlo les cambiaba el tono sin que
  // nadie lo hubiera pedido.
  static const Color seedColor = Color(0xFF2E6B3F);

  static ThemeData light() {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: seedColor),
      useMaterial3: true,
      fontFamily: 'Poppins',
      scaffoldBackgroundColor: const Color(0xFFF8F9F6),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        // Sin la sombra propia de Material 3: la barra se separa del
        // contenido con un borde muy fino desde MainShell, que va mejor
        // con las tarjetas planas del rediseño.
        elevation: 0,
        height: 66,
        indicatorColor: const Color(0xFFEAF2E3),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        // Las 5 etiquetas se ven siempre (no solo la de la pestaña
        // seleccionada) — se achica un poco la letra para que "Estadísticas"
        // y "Certificados" no queden pegadas entre sí con 5 pestañas.
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Poppins',
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            fontSize: 10.5,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF2D681F)
                : const Color(0xFF757575),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF2D681F)
                : const Color(0xFF757575),
          ),
        ),
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
      fontFamily: 'Poppins',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF151A14),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: const Color(0xFF203A28),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        // Igual que en el tema claro: las 5 etiquetas visibles. En
        // oscuro estaba en "onlyShowSelected", así que al cambiar de
        // tema desaparecían cuatro de los cinco nombres.
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Poppins',
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            fontSize: 10.5,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF8FD4A0)
                : const Color(0xFFA9B4AA),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF8FD4A0)
                : const Color(0xFFA9B4AA),
          ),
        ),
      ),
    );
  }
}
