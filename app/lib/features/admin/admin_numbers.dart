import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/admin/admin_contents.dart';
import 'package:safelink/features/admin/admin_providers.dart';
import 'package:safelink/features/admin/console_form.dart' show publishDate;
import 'package:safelink/features/admin/content_fiche.dart';
import 'package:safelink/features/tips/official_number_screen.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Numéros officiels de la fiche « Déjà piégé ? Que faire » (maquettes du
// 10/12/2026), gérés par les administrateurs : ajouter, modifier, masquer,
// retirer, changer l'ordre. Fonctions SQL `admin_number_save`,
// `admin_number_remove`, `admin_numbers_order`, inscrites au journal.

/// Section « Numéros officiels » de l'onglet Contenus (administrateurs).
class AdminNumbersSection extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final count = ref.watch(adminNumbersProvider).value?.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ContentHeader(
          icon: SafeIcons.call,
          title: l10n.numbersTitle,
          hint: l10n.numbersHint,
          action: FilledButton.tonalIcon(
            icon: const Icon(SafeIcons.edit),
            label: Text(l10n.numbersManage),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AdminNumbersScreen(),
              ),
            ),
          ),
        ),
        if (count != null)
          Text(
            l10n.numbersCount(count),
            style: LumiereType.small(
              context,
              color: LumiereTokens.of(context).muted,
            ),
          ),
      ],
    );
  }
}

/// Écran plein d'une partie de la console : Retour, titre, contenu.
class _SubScreen extends StatelessWidget {
  const new({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LumiereSpace.screen,
                8,
                LumiereSpace.screen,
                4,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: SafeIcons.arrowBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: LumiereType.section(context)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Liste des numéros : ordre par glisser, ajout, modification.
class AdminNumbersScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AdminNumbersScreen> createState() => _AdminNumbersScreenState();
}

class _AdminNumbersScreenState extends ConsumerState<AdminNumbersScreen> {
  /// Ordre montré pendant l'enregistrement d'un nouvel ordre.
  List<OfficialNumber>? _order;

  Future<void> _reorder(List<OfficialNumber> list, int from, int to) async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final next = [...list];
    final moved = next.removeAt(from);
    next.insert(to, moved);
    setState(() => _order = next);
    try {
      await runNumbersRpc(ref, 'admin_numbers_order', {
        'p_ids': [for (final n in next) n.id],
      });
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.numbersError)));
    }
    if (mounted) setState(() => _order = null);
  }

  Future<void> _edit(OfficialNumber? number) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AdminNumberEditScreen(number: number),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return _SubScreen(
      title: l10n.numbersTitle,
      child: adminLoading(context, ref.watch(adminNumbersProvider), (loaded) {
        final list = _order ?? loaded;
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            8,
            LumiereSpace.screen,
            32,
          ),
          children: [
            Text(
              l10n.numbersHint,
              style: LumiereType.body(context, color: t.muted),
            ),
            const SizedBox(height: 12),
            LumiereTile(
              padding: EdgeInsets.zero,
              child: ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (from, to) => _reorder(list, from, to),
                children: [
                  for (final (i, n) in list.indexed)
                    ListTile(
                      key: ValueKey(n.id),
                      contentPadding: const EdgeInsets.only(left: 4, right: 12),
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: Tooltip(
                          message: l10n.numbersDrag,
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(SafeIcons.dragHandle),
                          ),
                        ),
                      ),
                      title: Text(
                        n.published
                            ? n.name
                            : '${n.name} · ${l10n.numbersHidden}',
                        style: LumiereType.card(context),
                      ),
                      subtitle: Text('${n.display} · ${n.purpose}'),
                      trailing: const Icon(SafeIcons.chevronRight),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AdminNumberFicheScreen(number: n, rank: i + 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.numbersReorderHint,
              style: LumiereType.small(context, color: t.muted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.newItem),
              label: Text(l10n.numbersAdd),
              onPressed: () => _edit(null),
            ),
          ],
        );
      }),
    );
  }
}

/// Fiche d'un numéro officiel dans la console.
class AdminNumberFicheScreen extends ConsumerWidget {
  const new({required this.number, required this.rank, super.key});

  final OfficialNumber number;

  /// Place dans la liste (à partir de 1).
  final int rank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final n = number;
    Future<bool> toggle(BuildContext context) async {
      final messenger = Toaster.of(context);
      try {
        await runNumbersRpc(ref, 'admin_number_save', {
          ...n.toSave(),
          'p_published': !n.published,
        });
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.numberSaved)));
        return true;
      } on Object {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.numbersError)));
        return false;
      }
    }

    return ContentFicheScreen(
      title: l10n.numberTitle,
      status: n.published ? l10n.ficheNumberShown : l10n.ficheHidden,
      tone: n.published ? FicheTone.live : FicheTone.hidden,
      preview: OfficialNumberView(number: n),
      infos: [
        (l10n.ficheOrder, '$rank'),
        (l10n.numberSourceOn, n.sourceHost),
        if (n.updatedAt case final at?) (l10n.ficheUpdated, publishDate(at)),
      ],
      secondary: FicheAction(
        label: n.published ? l10n.ficheHide : l10n.ficheShow,
        icon: n.published ? SafeIcons.visibilityOff : SafeIcons.visibility,
        destructive: n.published,
        run: toggle,
      ),
      primary: FicheAction(
        label: l10n.consoleEdit,
        icon: SafeIcons.edit,
        run: (context) async =>
            await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => AdminNumberEditScreen(number: n),
              ),
            ) ??
            false,
      ),
    );
  }
}

/// Identifiant d'un nouveau numéro, tiré du nom de la marque.
String numberIdFor(String name, Iterable<String> taken) {
  const accents = {
    'à': 'a',
    'â': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'ô': 'o',
    'ù': 'u',
    'û': 'u',
  };
  final plain = [for (final c in name.toLowerCase().split('')) accents[c] ?? c]
      .join();
  var base = plain
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (base.isEmpty || !RegExp('^[a-z]').hasMatch(base)) base = 'numero-$base';
  if (base.length > 56) base = base.substring(0, 56);
  var id = base;
  for (var i = 2; taken.contains(id); i++) {
    id = '$base-$i';
  }
  return id;
}

/// Ajout ou modification d'un numéro.
class AdminNumberEditScreen extends ConsumerStatefulWidget {
  const new({this.number, super.key});

  /// Numéro modifié ; `null` : nouveau.
  final OfficialNumber? number;

  @override
  ConsumerState<AdminNumberEditScreen> createState() =>
      _AdminNumberEditScreenState();
}

class _AdminNumberEditScreenState extends ConsumerState<AdminNumberEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.number?.name);
  late final _purpose = TextEditingController(text: widget.number?.purpose);
  late final _display = TextEditingController(text: widget.number?.display);
  late final _dial = TextEditingController(text: widget.number?.dial);
  late final _source = TextEditingController(text: widget.number?.source);
  late bool _published = widget.number?.published ?? true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _purpose, _display, _dial, _source]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(String rpc, Map<String, Object?> body, String done) async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await runNumbersRpc(ref, rpc, body);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
      navigator.pop(true);
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.numbersError)));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final l10n = AppLocalizations.of(context);
    final taken = [
      for (final n
          in ref.read(adminNumbersProvider).value ?? const <OfficialNumber>[])
        n.id,
    ];
    final number = OfficialNumber(
      id: widget.number?.id ?? numberIdFor(_name.text.trim(), taken),
      name: _name.text.trim(),
      purpose: _purpose.text.trim(),
      display: _display.text.trim(),
      dial: _dial.text.trim(),
      source: _source.text.trim(),
      published: _published,
    );
    await _run('admin_number_save', number.toSave(), l10n.numberSaved);
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.numberRemoveConfirm),
        content: Text(l10n.numberRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.numberRemove),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run('admin_number_remove', {
      'p_id': widget.number!.id,
    }, l10n.numberRemoved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    String? required(String? v, int min, String error) =>
        (v ?? '').trim().length < min ? error : null;
    Widget field(
      TextEditingController c,
      String label, {
      String? help,
      String? Function(String?)? validator,
      TextInputType? keyboard,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 3,
        ),
        validator: validator,
      ),
    );
    return _SubScreen(
      title: widget.number == null ? l10n.numbersNew : l10n.numbersEdit,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LumiereSpace.screen,
            12,
            LumiereSpace.screen,
            32,
          ),
          children: [
            field(
              _name,
              l10n.numberName,
              validator: (v) => required(v, 2, l10n.numberErrorName),
            ),
            field(
              _purpose,
              l10n.numberPurpose,
              help: l10n.numberPurposeHelp,
              validator: (v) => required(v, 3, l10n.numberErrorPurpose),
            ),
            field(
              _display,
              l10n.numberDisplay,
              keyboard: TextInputType.phone,
              validator: (v) => required(v, 2, l10n.numberErrorDisplay),
            ),
            field(
              _dial,
              l10n.numberDial,
              help: l10n.numberDialHelp,
              keyboard: TextInputType.phone,
              validator: (v) => OfficialNumber.validDial((v ?? '').trim())
                  ? null
                  : l10n.numberErrorDial,
            ),
            field(
              _source,
              l10n.numberSource,
              help: l10n.numberSourceHelp,
              keyboard: TextInputType.url,
              validator: (v) {
                final s = (v ?? '').trim();
                return s.startsWith('https://') && s.length > 12
                    ? null
                    : l10n.numberErrorSource;
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.numberShown, style: LumiereType.card(context)),
              value: _published,
              onChanged: withTap((v) => setState(() => _published = v)),
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: t.attentionSoft,
                borderRadius: BorderRadius.circular(LumiereSpace.radiusTile),
              ),
              child: Padding(
                padding: const EdgeInsets.all(LumiereSpace.inner),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(SafeIcons.warning, color: t.attention),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.numberWarning,
                        style: LumiereType.small(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.check),
              label: Text(l10n.numberSave),
              onPressed: _busy ? null : _save,
            ),
            if (widget.number != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: t.danger,
                ),
                icon: const Icon(SafeIcons.delete),
                label: Text(l10n.numberRemove),
                onPressed: _busy ? null : _remove,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
