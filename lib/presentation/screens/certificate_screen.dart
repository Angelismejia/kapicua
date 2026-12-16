import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/certificate_service.dart';
// Diferido: pdf y printing son 912 KB del paquete (el 20 %) y solo
// hacen falta al tocar Imprimir o Compartir. Asi no los interpreta
// quien nunca abre un certificado, que es casi todo el mundo.
import '../services/print_service.dart' deferred as impresion;
import '../widgets/certificate/certificate_widget.dart';
import '../widgets/certificate/runner_up_certificate_widget.dart';

enum CertificateType { champion, runnerUp }

class CertificateScreen extends StatefulWidget {
  final CertificateType type;
  final String winnerName;
  final String monthLabel;
  final int totalScore;

  const CertificateScreen({
    super.key,
    this.type = CertificateType.champion,
    required this.winnerName,
    required this.monthLabel,
    required this.totalScore,
  });

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  final GlobalKey _repaintKey = GlobalKey();
  final CertificateService _certificateService = CertificateService();
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.type == CertificateType.champion
              ? 'Certificado de campeón'
              : 'Certificado de subcampeón',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Descargar imagen',
            onPressed: _working ? null : _download,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: InteractiveViewer(
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _repaintKey,
                    child: widget.type == CertificateType.champion
                        ? CertificateWidget(
                            winnerName: widget.winnerName,
                            monthLabel: widget.monthLabel,
                            totalScore: widget.totalScore,
                          )
                        : RunnerUpCertificateWidget(
                            playerName: widget.winnerName,
                            monthLabel: widget.monthLabel,
                            totalScore: widget.totalScore,
                          ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _working ? null : _share,
                    icon: const Icon(Icons.share),
                    label: const Text('Compartir'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _working ? null : _print,
                    icon: const Icon(Icons.print),
                    label: const Text('Imprimir'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _print() async {
    setState(() => _working = true);
    try {
      final bytes = await _certificateService.capture(_repaintKey);
      await impresion.loadLibrary();
      await impresion.PrintService().printCertificate(bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo preparar la impresión. Recarga la página e '
              'intenta de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _share() async {
    setState(() => _working = true);
    try {
      final bytes = await _certificateService.capture(_repaintKey);
      await impresion.loadLibrary();
      await impresion.PrintService().shareCertificate(bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo compartir: $e')));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _download() async {
    setState(() => _working = true);
    try {
      final bytes = await _certificateService.capture(_repaintKey);
      await _certificateService.downloadToGallery(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb
                  ? 'Certificado descargado'
                  : 'Certificado guardado en tu galería',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }
}
