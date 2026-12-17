import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/player.dart';
import '../screens/certificate_screen.dart';
import 'certificate/certificate_positions.dart';

void showManualCertificateDialog(BuildContext context, List<Player> players) {
  Player? selectedPlayer = players.isNotEmpty ? players.first : null;
  final nameController = TextEditingController();
  final monthController = TextEditingController(
    text: DateFormat('MMMM yyyy', 'es').format(DateTime.now()),
  );
  final scoreController = TextEditingController();
  // Vienen con lo que ya trae impreso la plantilla: si no se tocan, el
  // certificado sale exactamente igual que siempre.
  final presidentController = TextEditingController(
    text: CertificatePositions.defaultPresident,
  );
  final secretaryController = TextEditingController(
    text: CertificatePositions.defaultSecretary,
  );
  var useCustomName = players.isEmpty;
  var type = CertificateType.champion;

  showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: const Text('Certificado manual'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<CertificateType>(
                segments: const [
                  ButtonSegment(
                    value: CertificateType.champion,
                    label: Text('Primer lugar'),
                  ),
                  ButtonSegment(
                    value: CertificateType.runnerUp,
                    label: Text('Segundo lugar'),
                  ),
                ],
                selected: {type},
                onSelectionChanged: (s) => setState(() => type = s.first),
              ),
              const SizedBox(height: 12),
              if (players.isNotEmpty) ...[
                DropdownButtonFormField<Player>(
                  initialValue: useCustomName ? null : selectedPlayer,
                  decoration: const InputDecoration(labelText: 'Jugador'),
                  items: players
                      .map(
                        (p) =>
                            DropdownMenuItem(value: p, child: Text(p.fullName)),
                      )
                      .toList(),
                  onChanged: (p) => setState(() {
                    selectedPlayer = p;
                    useCustomName = false;
                  }),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Escribir otro nombre'),
                  value: useCustomName,
                  onChanged: (v) => setState(() => useCustomName = v ?? false),
                ),
              ],
              if (useCustomName || players.isEmpty)
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del ganador',
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: monthController,
                decoration: const InputDecoration(
                  labelText: 'Mes (ej. Junio 2026)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: scoreController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Puntaje'),
              ),
              const SizedBox(height: 20),
              Text(
                'Quién firma',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Déjalos como están para que el certificado salga igual '
                'que siempre.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: presidentController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Presidente'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: secretaryController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Secretario'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final name = useCustomName || players.isEmpty
                  ? nameController.text.trim()
                  : (selectedPlayer?.fullName ?? '');
              final month = monthController.text.trim();
              final score = int.tryParse(scoreController.text.trim()) ?? 0;
              if (name.isEmpty || month.isEmpty) return;
              // Vacío = lo que trae la plantilla, no un certificado con
              // la firma en blanco.
              final presidente = presidentController.text.trim();
              final secretario = secretaryController.text.trim();
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificateScreen(
                    type: type,
                    winnerName: name,
                    monthLabel: month,
                    totalScore: score,
                    president: presidente.isEmpty ? null : presidente,
                    secretary: secretario.isEmpty ? null : secretario,
                  ),
                ),
              );
            },
            child: const Text('Generar'),
          ),
        ],
      ),
    ),
  );
}
