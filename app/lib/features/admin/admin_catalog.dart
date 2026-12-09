import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/admin/content_image.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart' show BrandCategory;

// Onglet « Contenus » de la console, étape 4c (ADR 0039) : fiches de
// conseils et questions du quiz (équipe), marques et applis officielles
// (administrateurs). Tout complète ce que l'appli contient déjà.

/// Lignes d'une table de contenus, publiées ou non, pour l'équipe.
// ignore: specify_nonobvious_property_types
final adminContentRowsProvider = FutureProvider.autoDispose
    .family<List<Map<String, Object?>>, String>((ref, table) async {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) throw const CommunityException(401);
      return await ref
          .watch(communityApiProvider)
          .contentRows(table, token: session.accessToken);
    }, retry: (_, _) => null);

/// Recharge les contenus de l'équipe dans la console et dans l'appli.
Future<void> refreshTeamContent(WidgetRef ref) async {
  ref.invalidate(adminContentRowsProvider);
  await Future.wait([
    ref.read(teamBrandRowsProvider.notifier).refresh(),
    ref.read(teamTipRowsProvider.notifier).refresh(),
    ref.read(teamQuizRowsProvider.notifier).refresh(),
  ]);
}

Future<void> _save(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> action,
) async {
  final reply = await runAdminAction(context, ref, action);
  if (reply != null) await refreshTeamContent(ref);
}

String _snake(String camel) =>
    camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

String _lines(Object? value) => [
  if (value is List)
    for (final v in value)
      if (v is String) v,
].join('\n');

/// Sections « Fiches de conseils », « Questions du quiz » et, pour les
/// administrateurs, « Marques et applis officielles ».
class AdminCatalogSections extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final admin = ref.watch(accountProvider).value?.isAdmin ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        ContentHeader(
          icon: SafeIcons.lightbulb,
          title: l10n.contentsTips,
          hint: l10n.contentsTipsHint,
          action: FilledButton.tonalIcon(
            icon: const Icon(SafeIcons.newItem),
            label: Text(l10n.contentsNewTip),
            onPressed: () => _editTip(context, ref, null),
          ),
        ),
        _Rows(
          table: TeamTables.tips,
          empty: l10n.contentsNoTip,
          icon: SafeIcons.lightbulb,
          title: (row) => row['title'] as String? ?? '',
          subtitle: (row) => row['trap'] as String? ?? '',
          onEdit: (row) => _editTip(context, ref, row),
          republish: _tipAction,
        ),
        const SizedBox(height: 24),
        ContentHeader(
          icon: SafeIcons.help,
          title: l10n.contentsQuiz,
          hint: l10n.contentsQuizHint,
          action: FilledButton.tonalIcon(
            icon: const Icon(SafeIcons.newItem),
            label: Text(l10n.contentsNewQuestion),
            onPressed: () => _editQuestion(context, ref, null),
          ),
        ),
        _Rows(
          table: TeamTables.quiz,
          empty: l10n.contentsNoQuestion,
          icon: SafeIcons.help,
          title: (row) => row['text'] as String? ?? '',
          subtitle: (row) =>
              row['scam'] == true ? l10n.quizScam : l10n.quizNotScam,
          onEdit: (row) => _editQuestion(context, ref, row),
          republish: _quizAction,
        ),
        if (admin) ...[
          const SizedBox(height: 24),
          ContentHeader(
            icon: SafeIcons.verified,
            title: l10n.contentsBrands,
            hint: l10n.contentsBrandsHint,
            action: FilledButton.tonalIcon(
              icon: const Icon(SafeIcons.newItem),
              label: Text(l10n.contentsNewBrand),
              onPressed: () => _editBrand(context, ref, null),
            ),
          ),
          _Rows(
            table: TeamTables.brands,
            empty: l10n.contentsNoBrand,
            icon: SafeIcons.verified,
            title: (row) => '${row['name']} (${row['id']})',
            subtitle: (row) => [
              _lines(row['domains']).replaceAll('\n', ', '),
              _lines(row['android_apps']).replaceAll('\n', ', '),
              ?row['verified_on'] as String?,
            ].where((s) => s.isNotEmpty).join(' · '),
            onEdit: (row) => _editBrand(context, ref, row),
            republish: _brandAction,
          ),
        ],
      ],
    );
  }

  static Map<String, Object?> _tipAction(Map<String, Object?> row) => {
    'action': 'conseil_enregistrer',
    for (final k in ['id', 'title', 'trap', 'signs', 'actions', 'level'])
      k: row[k],
  };

  static Map<String, Object?> _quizAction(Map<String, Object?> row) => {
    'action': 'quiz_enregistrer',
    for (final k in ['id', 'text', 'scam', 'explain']) k: row[k],
  };

  static Map<String, Object?> _brandAction(Map<String, Object?> row) => {
    'action': 'marque_enregistrer',
    for (final k in [
      'id',
      'name',
      'category',
      'domains',
      'keywords',
      'tokens',
      'android_apps',
      'certificates',
      'source',
      'verified_on',
      'note',
    ])
      if (row[k] != null) k: row[k],
  };

  Future<void> _editTip(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?>? row,
  ) async {
    final l10n = AppLocalizations.of(context);
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => ContentFormDialog(
        title: row == null ? l10n.contentsNewTip : l10n.consoleEdit,
        fields: [
          FormText('title', l10n.adminAlertTitle, row?['title'], max: 80),
          FormText('trap', l10n.tipFormTrap, row?['trap'], max: 300, lines: 3),
          FormText('signs', l10n.tipFormSigns, _lines(row?['signs']), lines: 4),
          FormText(
            'actions',
            l10n.tipFormActions,
            _lines(row?['actions']),
            lines: 4,
          ),
          FormChoice(
            'level',
            l10n.formLevel,
            (row?['level'] as String?) ?? 'attention',
            {'danger': l10n.levelDanger, 'attention': l10n.levelAttention},
          ),
          FormImage(row),
        ],
      ),
    );
    if (values == null || !context.mounted) return;
    await _save(context, ref, {
      'action': 'conseil_enregistrer',
      'id': ?row?['id'],
      ...values,
    });
  }

  Future<void> _editQuestion(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?>? row,
  ) async {
    final l10n = AppLocalizations.of(context);
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => ContentFormDialog(
        title: row == null ? l10n.contentsNewQuestion : l10n.consoleEdit,
        fields: [
          FormText(
            'text',
            l10n.contentsQuizSituation,
            row?['text'],
            max: 300,
            lines: 3,
          ),
          FormChoice(
            'scam',
            l10n.contentsQuizAnswer,
            row?['scam'] == false ? 'false' : 'true',
            {'true': l10n.quizScam, 'false': l10n.quizNotScam},
          ),
          FormText(
            'explain',
            l10n.contentsQuizExplanation,
            row?['explain'],
            max: 400,
            lines: 3,
          ),
          FormImage(row),
        ],
      ),
    );
    if (values == null || !context.mounted) return;
    await _save(context, ref, {
      'action': 'quiz_enregistrer',
      'id': ?row?['id'],
      'text': values['text'],
      'scam': values['scam'] == 'true',
      'explain': values['explain'],
      'image_path': values['image_path'],
      'image_alt': values['image_alt'],
    });
  }

  Future<void> _editBrand(
    BuildContext context,
    WidgetRef ref,
    Map<String, Object?>? row,
  ) async {
    final l10n = AppLocalizations.of(context);
    final certificates = row?['certificates'];
    final values = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (context) => ContentFormDialog(
        title: row == null ? l10n.contentsNewBrand : l10n.consoleEdit,
        fields: [
          FormText(
            'id',
            l10n.brandFormId,
            row?['id'],
            helper: l10n.brandFormIdHelp,
            max: 64,
            readOnly: row != null,
          ),
          FormText('name', l10n.brandFormName, row?['name'], max: 80),
          FormChoice(
            'category',
            l10n.brandFormCategory,
            (row?['category'] as String?) ?? 'telecom',
            {for (final c in BrandCategory.values) _snake(c.name): c.label},
          ),
          FormText(
            'domains',
            l10n.brandFormDomains,
            _lines(row?['domains']),
            lines: 3,
            optional: true,
          ),
          FormText(
            'tokens',
            l10n.brandFormTokens,
            _lines(row?['tokens']),
            helper: l10n.brandFormTokensHelp,
            lines: 2,
            optional: true,
          ),
          FormText(
            'android_apps',
            l10n.brandFormApps,
            _lines(row?['android_apps']),
            lines: 2,
            optional: true,
          ),
          FormText(
            'certificates',
            l10n.brandFormCertificates,
            [
              if (certificates is Map<String, Object?>)
                for (final MapEntry(:key, :value) in certificates.entries)
                  for (final sha in value is List ? value : const [])
                    '$key = $sha',
            ].join('\n'),
            helper: l10n.brandFormCertificatesHelp,
            lines: 3,
            optional: true,
          ),
          FormText(
            'source',
            l10n.contentsSource,
            row?['source'],
            helper: l10n.brandFormSourceHelp,
            max: 300,
            lines: 2,
          ),
          FormImage(row),
        ],
      ),
    );
    if (values == null || !context.mounted) return;
    final shas = <String, List<String>>{};
    for (final line in ((values['certificates'] as String?) ?? '').split(
      '\n',
    )) {
      final parts = line.split('=');
      if (parts.length != 2) continue;
      (shas[parts[0].trim()] ??= []).add(parts[1].trim());
    }
    await _save(context, ref, {
      'action': 'marque_enregistrer',
      'id': values['id'],
      'name': values['name'],
      'category': values['category'],
      'domains': values['domains'],
      'tokens': values['tokens'],
      'android_apps': values['android_apps'],
      'certificates': shas,
      'source': values['source'],
      'image_path': values['image_path'],
      'image_alt': values['image_alt'],
      if (row?['keywords'] case final List<Object?> k when k.isNotEmpty)
        'keywords': k,
    });
  }
}

class _Rows extends ConsumerWidget {
  const new({
    required this.table,
    required this.empty,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.republish,
  });

  final String table;
  final String empty;
  final IconData icon;
  final String Function(Map<String, Object?> row) title;
  final String Function(Map<String, Object?> row) subtitle;
  final ValueChanged<Map<String, Object?>> onEdit;
  final Map<String, Object?> Function(Map<String, Object?> row) republish;

  String get _withdraw => switch (table) {
    TeamTables.brands => 'marque_retirer',
    TeamTables.tips => 'conseil_retirer',
    _ => 'quiz_retirer',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    return adminLoading(context, ref.watch(adminContentRowsProvider(table)), (
      rows,
    ) {
      if (rows.isEmpty) return SoftCard(child: Text(empty));
      return GroupedCard(
        children: [
          for (final row in rows)
            CardRow(
              leading: Icon(
                row['published'] == false ? SafeIcons.visibilityOff : icon,
                color: row['published'] == false
                    ? colors.textSecondary
                    : Theme.of(context).colorScheme.primary,
              ),
              title: title(row),
              subtitle: [
                subtitle(row),
                if (row['published'] == false) l10n.contentsWithdrawn,
              ].where((s) => s.isNotEmpty).join(' · '),
              trailing: PopupMenuButton<String>(
                tooltip: l10n.contentsActions,
                onSelected: (choice) async {
                  if (choice == 'edit') return onEdit(row);
                  await _save(
                    context,
                    ref,
                    choice == 'withdraw'
                        ? {'action': _withdraw, 'id': row['id']}
                        : republish(row),
                  );
                },
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'edit', child: Text(l10n.consoleEdit)),
                  if (row['published'] == false)
                    PopupMenuItem(
                      value: 'republish',
                      child: Text(l10n.consoleRepublish),
                    )
                  else
                    PopupMenuItem(
                      value: 'withdraw',
                      child: Text(l10n.adminRetract),
                    ),
                ],
              ),
            ),
        ],
      );
    });
  }
}

/// Champ de texte d'un formulaire de contenu.
final class FormText {
  const new(
    this.key,
    this.label,
    this.initial, {
    this.helper,
    this.max = 2000,
    this.lines = 1,
    this.optional = false,
    this.readOnly = false,
  });

  final String key;
  final String label;
  final Object? initial;
  final String? helper;
  final int max;
  final int lines;
  final bool optional;
  final bool readOnly;
}

/// Image d'un formulaire de contenu (lot 5b), lue dans la ligne [row].
final class FormImage {
  const new(this.row);

  final Map<String, Object?>? row;
}

/// Choix d'un formulaire de contenu (valeur → libellé).
final class FormChoice {
  const new(this.key, this.label, this.initial, this.options);

  final String key;
  final String label;
  final String initial;
  final Map<String, String> options;
}

/// Formulaire simple d'un contenu : rend les valeurs saisies, ou `null`.
class ContentFormDialog extends StatefulWidget {
  const new({required this.title, required this.fields, super.key});

  final String title;

  /// [FormText] ou [FormChoice].
  final List<Object> fields;

  @override
  State<ContentFormDialog> createState() => _ContentFormDialogState();
}

class _ContentFormDialogState extends State<ContentFormDialog> {
  late final Map<String, TextEditingController> _texts = {
    for (final f in widget.fields.whereType<FormText>())
      f.key: TextEditingController(text: f.initial?.toString() ?? ''),
  };
  late final Map<String, String> _choices = {
    for (final f in widget.fields.whereType<FormChoice>()) f.key: f.initial,
  };
  late ContentImageValue? _image = switch (widget.fields
      .whereType<FormImage>()
      .firstOrNull) {
    null => null,
    final f => switch (f.row == null ? null : contentImageOf(f.row!)) {
      final ref? => ContentImageValue(path: ref.path, alt: ref.alt ?? ''),
      null => const ContentImageValue(),
    },
  };

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      widget.fields.whereType<FormText>().every(
        (f) => f.optional || _texts[f.key]!.text.trim().length >= 2,
      ) &&
      (_image?.valid ?? true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final field in widget.fields)
              switch (field) {
                FormText() => TextField(
                  controller: _texts[field.key],
                  readOnly: field.readOnly,
                  maxLength: field.max < 2000 ? field.max : null,
                  minLines: field.lines,
                  maxLines: field.lines + 2,
                  decoration: InputDecoration(
                    labelText: field.label,
                    helperText: field.helper,
                    helperMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                FormChoice() => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: DropdownButtonFormField<String>(
                    initialValue: _choices[field.key],
                    isExpanded: true,
                    decoration: InputDecoration(labelText: field.label),
                    items: [
                      for (final MapEntry(:key, :value)
                          in field.options.entries)
                        DropdownMenuItem(value: key, child: Text(value)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _choices[field.key] = v);
                    },
                  ),
                ),
                FormImage() => ContentImageField(
                  initial: _image ?? const ContentImageValue(),
                  onChanged: (v) => setState(() => _image = v),
                ),
                _ => const SizedBox.shrink(),
              },
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.adminCancel),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(context, {
                  for (final MapEntry(:key, :value) in _texts.entries)
                    key: value.text.trim(),
                  ..._choices,
                  ...?_image?.fields,
                })
              : null,
          child: Text(l10n.adminPublish),
        ),
      ],
    );
  }
}
