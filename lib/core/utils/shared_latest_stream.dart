import 'dart:async';

/// Una sola suscripción a la fuente, repartida entre todos los que
/// escuchan, que además recuerda el último valor.
///
/// Nace para la historia de ganadas/perdidas: Inicio, Estadísticas y
/// Certificados piden exactamente la misma lista. El SDK de Firestore ya
/// reaprovecha la conexión, pero cada pantalla volvía a convertir las
/// ~2.900 entradas en objetos y se quedaba con su propia copia, y eso se
/// repetía entero cada vez que alguien anotaba una partida.
///
/// Recordar el último valor es lo que más se nota: la segunda pestaña
/// que se abre pinta con lo que ya hay en vez de quedarse en el círculo
/// de carga esperando otra vuelta.
///
/// Cuando se va el último que escuchaba, se corta la fuente y se olvida
/// lo guardado: no tiene sentido sostener una escucha que nadie mira, ni
/// servir después datos viejos.
class SharedLatestStream<T> {
  final Stream<T> Function() _createSource;
  final _out = StreamController<T>.broadcast();

  StreamSubscription<T>? _sourceSub;
  T? _latest;
  bool _hasLatest = false;

  SharedLatestStream(this._createSource) {
    _out.onListen = () {
      _sourceSub ??= _createSource().listen(
        (value) {
          _latest = value;
          _hasLatest = true;
          _out.add(value);
        },
        onError: _out.addError,
      );
    };
    _out.onCancel = () {
      // Solo se dispara cuando se fue el último.
      _sourceSub?.cancel();
      _sourceSub = null;
      _latest = null;
      _hasLatest = false;
    };
  }

  /// Visible para las pruebas: si hay alguien escuchando la fuente.
  bool get isConnected => _sourceSub != null;

  /// Un stream nuevo para cada quien. Si ya hay un valor guardado, lo
  /// recibe de entrada, sin esperar a la fuente.
  Stream<T> subscribe() {
    late final StreamController<T> mine;
    StreamSubscription<T>? sub;
    mine = StreamController<T>(
      onListen: () {
        sub = _out.stream.listen(
          mine.add,
          onError: mine.addError,
          onDone: mine.close,
        );
        if (_hasLatest) mine.add(_latest as T);
      },
      onCancel: () async {
        await sub?.cancel();
        sub = null;
      },
    );
    return mine.stream;
  }
}
