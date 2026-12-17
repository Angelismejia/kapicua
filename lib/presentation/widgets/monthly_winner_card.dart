import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/usecases/monthly_winner.dart';
import '../screens/certificate_screen.dart';
import 'kapicua_ui.dart';
import 'photo_viewer.dart';

class MonthlyWinnerCard extends StatelessWidget {
  final MonthlyWinnerResult result;
  final bool canGenerate;
  final bool isMe;

  const MonthlyWinnerCard({
    super.key,
    required this.result,
    this.canGenerate = true,
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy', 'es').format(result.month);
    final monthLabelLower =
        monthLabel[0].toLowerCase() + monthLabel.substring(1);
    final isMonthOver = result.isMonthOver;
    final titulo = isMonthOver
        ? (isMe
              ? '¡Felicidades, ganaste $monthLabelLower!'
              : 'El ganador de $monthLabelLower')
        : (isMe ? '¡Vas ganando este mes!' : 'Va ganando este mes');

    return KTarjeta(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontFamily: 'DMSans',
              fontSize: 13,
              height: 1.35,
              color: context.kTextoSuave,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              GestureDetector(
                onTap: result.player.photoBase64 != null
                    ? () => showFullPhoto(context, result.player.photoBase64!)
                    : null,
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: context.kVerdePastel,
                  backgroundImage: result.player.photoBase64 != null
                      ? MemoryImage(base64Decode(result.player.photoBase64!))
                      : null,
                  child: result.player.photoBase64 == null
                      ? Text(
                          result.player.displayName.isNotEmpty
                              ? result.player.displayName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: context.kVerdeLegible,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  result.player.displayName,
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 19,
                    height: 1.2,
                    color: context.kTexto,
                  ),
                ),
              ),
              if (isMe) ...[
                const SizedBox(width: 8),
                const KEtiqueta('Eres tú'),
              ],
            ],
          ),
          const SizedBox(height: 16),
          // Los números en columnas, no en una frase con puntos: así se
          // leen de un vistazo y caben en un teléfono angosto.
          Row(
            children: [
              _Dato(valor: '${result.wins}', etiqueta: 'Ganadas'),
              _Separador(),
              _Dato(valor: '${result.losses}', etiqueta: 'Perdidas'),
              _Separador(),
              _Dato(
                valor: '${result.winPercentage.toStringAsFixed(0)}%',
                etiqueta: 'Efectividad',
                destacado: true,
              ),
            ],
          ),
          if (canGenerate) ...[
            const SizedBox(height: 16),
            KBotonVerde(
              texto: 'Generar certificado',
              icono: Icons.workspace_premium,
              anchoCompleto: true,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificateScreen(
                    winnerName: result.player.fullName,
                    monthLabel: monthLabel,
                    totalScore: result.certificateScore,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Una cifra con su rótulo debajo, dentro de la fila de datos.
class _Dato extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final bool destacado;

  const _Dato({
    required this.valor,
    required this.etiqueta,
    this.destacado = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              valor,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 20,
                height: 1.1,
                color: destacado ? context.kVerdeLegible : context.kTexto,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            style: TextStyle(
              fontFamily: 'DMSans',
              fontSize: 11.5,
              color: context.kTextoSuave,
            ),
          ),
        ],
      ),
    );
  }
}

class _Separador extends StatelessWidget {
  const _Separador();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: context.kBorde);
  }
}
