import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/entities/rule.dart';
import '../../domain/repositories/rules_repository.dart';
import '../controllers/auth_controller.dart';
import '../widgets/home_hero_header.dart' show HeroPalette;
import '../widgets/kapicua_ui.dart';
// Diferido: ver la nota en certificate_screen.dart.
import '../services/print_service.dart' deferred as impresion;

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rules = context.read<RulesRepository>();
    final isAdmin = context.watch<AuthController>().isAdmin;

    return StreamBuilder<List<Rule>>(
      stream: rules.watchRules(),
      builder: (context, snapshot) {
        final ruleList = snapshot.data ?? [];
        return Scaffold(
          backgroundColor: HeroPalette.background,
          body: Column(
            children: [
              KEncabezado(
                titulo: 'Reglas',
                subtitulo: 'Lo que acordamos en la mesa.',
                accion: ruleList.isEmpty
                    ? null
                    : KBotonEncabezado(
                        icono: Icons.share_outlined,
                        tooltip: 'Compartir reglas',
                        onTap: () => _shareRules(context, ruleList),
                      ),
              ),
              Expanded(
                child: snapshot.hasError
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No se pudieron cargar las reglas. Revisa tu '
                            'conexión e intenta de nuevo.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : !snapshot.hasData
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          16,
                          20,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: [
                          const _BibleVerseCard(),
                          if (isAdmin) ...[
                            const SizedBox(height: 16),
                            KTarjetaAccion(
                              icono: Icons.rule_rounded,
                              titulo: 'Agregar una regla',
                              descripcion: 'Lo que falte por acordar.',
                              textoBoton: 'Agregar',
                              iconoBoton: Icons.add_rounded,
                              onTap: () => _showRuleDialog(context, rules),
                            ),
                          ],
                          const SizedBox(height: 22),
                          if (ruleList.isEmpty)
                            const KVacio(
                              icono: Icons.rule_outlined,
                              titulo: 'Todavía no hay reglas',
                              descripcion:
                                  'Cuando acuerden alguna, aparecerá aquí '
                                  'numerada.',
                            )
                          else ...[
                            KTituloSeccion('Las reglas (${ruleList.length})'),
                            const SizedBox(height: 12),
                            for (var i = 0; i < ruleList.length; i++)
                              _ruleTile(
                                context,
                                rules,
                                isAdmin,
                                i + 1,
                                ruleList[i],
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _ruleTile(
    BuildContext context,
    RulesRepository rules,
    bool isAdmin,
    int number,
    Rule rule,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: KTarjeta(
        padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // El número en su cuadrito, como los iconos de Inicio.
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.kVerdePastel,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$number',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: context.kVerdeLegible,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: isAdmin ? 6 : 5, bottom: 2),
                child: Text(
                  rule.text,
                  style: TextStyle(
                    fontFamily: 'DMSans',
                    fontSize: 14,
                    height: 1.45,
                    color: context.kTexto,
                  ),
                ),
              ),
            ),
            if (isAdmin)
              // En columna y no en fila: con una regla larga, dos
              // botones al lado dejaban el texto en un canuto.
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: context.kTextoSuave,
                    ),
                    tooltip: 'Editar',
                    onPressed: () =>
                        _showRuleDialog(context, rules, rule: rule),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.delete_outline,
                      size: 19,
                      color: context.kTextoSuave,
                    ),
                    tooltip: 'Borrar',
                    onPressed: () => _confirmDelete(context, rules, rule),
                  ),
                ],
              )
            else
              const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }

  void _showRuleDialog(
    BuildContext context,
    RulesRepository rules, {
    Rule? rule,
  }) {
    final controller = TextEditingController(text: rule?.text ?? '');
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(rule == null ? 'Agregar regla' : 'Editar regla'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: null,
          minLines: 2,
          decoration: const InputDecoration(labelText: 'Texto de la regla'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              if (rule == null) {
                rules.addRule(text);
              } else {
                rules.updateRule(rule.id, text);
              }
              Navigator.pop(dialogContext);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareRules(BuildContext context, List<Rule> ruleList) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await impresion.loadLibrary();
      await impresion.PrintService().shareRules(ruleList);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo compartir: $e')));
      }
    } finally {
      if (context.mounted) Navigator.pop(context);
    }
  }

  void _confirmDelete(BuildContext context, RulesRepository rules, Rule rule) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar regla'),
        content: const Text('¿Borrar esta regla? Esto no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () {
              rules.deleteRule(rule.id);
              Navigator.pop(dialogContext);
            },
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
  }
}

class _BibleVerseCard extends StatelessWidget {
  const _BibleVerseCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: context.kVerdePastel,
        borderRadius: BorderRadius.circular(20),
        border: Border(
          left: BorderSide(color: context.kVerdeLegible, width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '"Por eso, ya sea que estén comiendo, bebiendo o haciendo '
            'cualquier otra cosa, háganlo todo para la gloria de Dios."',
            style: TextStyle(
              fontFamily: 'DMSans',
              fontStyle: FontStyle.italic,
              fontSize: 14,
              height: 1.5,
              color: context.kTexto,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '— 1 Corintios 10:31',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                color: context.kVerdeLegible,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
