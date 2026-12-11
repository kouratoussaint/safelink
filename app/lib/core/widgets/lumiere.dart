import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/motion/count_up.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';

// Composants de la DA « SafeLink Lumière — Console » (charte validée le
// 08/12/2026) : tuile, bloc groupé, ligne d'alerte, pastille de gravité,
// avatar, onglets de la console, filtres, boutons et graphiques. Tout
// contenu vit sur une tuile blanche ; la couleur ne dit que le risque ; le
// mot est toujours écrit à côté de la couleur.

/// Niveau de risque affiché par la DA.
enum Severity {
  danger,
  attention,
  uncertain;

  /// Couleurs du niveau : texte, point, fond, anneau.
  (Color text, Color dot, Color soft, Color ring) colors(LumiereTokens t) =>
      switch (this) {
        danger => (t.danger, t.dangerDot, t.dangerSoft, t.dangerRing),
        attention => (
          t.attention,
          t.attentionDot,
          t.attentionSoft,
          t.attentionRing,
        ),
        uncertain => (t.ink3, t.muted, t.neutralSoft, t.stroke),
      };

  /// Icône de la pastille pleine.
  IconData get icon => switch (this) {
    danger => SafeIcons.shieldWarning,
    attention => SafeIcons.warning,
    uncertain => SafeIcons.help,
  };
}

/// Famille de couleur d'une icône en pastille.
enum IconFamily {
  accent,
  amber,
  success,
  info,
  violet,
  danger,
  neutral;

  /// Couleur du trait et fond doux.
  (Color fg, Color bg) colors(LumiereTokens t) => switch (this) {
    accent => (t.accentStrong, t.accentSoft),
    amber => (t.amber, t.amberSoft),
    success => (t.success, t.successSoft),
    info => (t.info, t.infoSoft),
    violet => (t.violet, t.violetSoft),
    danger => (t.danger, t.dangerSoft),
    neutral => (t.ink2, t.neutralSoft),
  };
}

/// Surface blanche de la charte : rayon 24, ombre de tuile. Touchable si
/// [onTap] est donné.
class LumiereTile extends StatelessWidget {
  const new({
    required this.child,
    this.padding = const EdgeInsets.all(LumiereSpace.inner),
    this.onTap,
    this.radius = LumiereSpace.radiusTile,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final shape = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, boxShadow: t.tileShadow),
      child: Material(
        color: t.tile,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Icône dans une pastille carrée arrondie de 36 px, sur le fond doux de
/// sa famille.
class IconBadge extends StatelessWidget {
  const new(
    this.icon, {
    this.family = IconFamily.accent,
    this.size = 36,
    super.key,
  });

  final IconData icon;
  final IconFamily family;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = family.colors(LumiereTokens.of(context));
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(LumiereSpace.radiusIcon),
        ),
        child: Icon(icon, size: size * 0.55, color: fg),
      ),
    );
  }
}

/// Flèche de tendance neutre (« ↗ 20 % ») : plus n'est ni bien ni mal.
class TrendBadge extends StatelessWidget {
  const new(this.percent, {super.key});

  /// Écart en pour cent avec la période précédente.
  final int percent;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final arrow = percent > 0
        ? '↗'
        : percent < 0
        ? '↘'
        : '→';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.neutralSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$arrow ${percent.abs()} %',
        style: LumiereType.meta(context, color: t.ink2),
      ),
    );
  }
}

/// Tuile : un chiffre, un libellé, une icône en pastille et, si utile,
/// une tendance.
class StatTile extends StatelessWidget {
  const new({
    required this.value,
    required this.label,
    this.icon,
    this.family = IconFamily.accent,
    this.trend,
    this.trendLabel,
    this.hero = false,
    this.footer,
    this.onTap,
    super.key,
  });

  /// Tendance dite par les lecteurs d'écran (« 50 % de plus que… »).
  final String? trendLabel;

  /// Chiffre déjà formaté (espace insécable des milliers, « 24 min »).
  final String value;
  final String label;
  final IconData? icon;
  final IconFamily family;
  final int? trend;

  /// Chiffre en grand (36 au lieu de 28).
  final bool hero;

  /// Contenu sous le libellé (graphique, étiquette).
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final trend = this.trend;
    final footer = this.footer;
    return Semantics(
      container: true,
      label: ['$label : $value', ?trendLabel].join(', '),
      excludeSemantics: footer == null,
      child: LumiereTile(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null || trend != null)
              Row(
                children: [
                  if (icon != null) IconBadge(icon, family: family),
                  const Spacer(),
                  if (trend != null) TrendBadge(trend),
                ],
              ),
            if (icon != null || trend != null) const SizedBox(height: 12),
            CountUpText(
              value,
              style: hero
                  ? LumiereType.heroNumber(context)
                  : LumiereType.number(context),
            ),
            const SizedBox(height: 2),
            Text(label, style: LumiereType.small(context)),
            if (footer != null) ...[const SizedBox(height: 12), footer],
          ],
        ),
      ),
    );
  }
}

/// Grille « bento » à 2 colonnes : chaque enfant prend une colonne, ou
/// les deux s'il est enveloppé dans [WideCell].
class BentoGrid extends StatelessWidget {
  const new({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    Widget? pending;
    void flush() {
      if (pending case final cell?) {
        rows.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: cell),
              const SizedBox(width: LumiereSpace.gap),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
        pending = null;
      }
    }

    for (final child in children) {
      if (child is WideCell) {
        flush();
        rows.add(child.child);
      } else if (pending case final first?) {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: first),
                const SizedBox(width: LumiereSpace.gap),
                Expanded(child: child),
              ],
            ),
          ),
        );
        pending = null;
      } else {
        pending = child;
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: LumiereSpace.gap),
          row,
        ],
      ],
    );
  }
}

/// Cellule d'une [BentoGrid] sur deux colonnes.
class WideCell extends StatelessWidget {
  const new(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Surtitre de groupe en capitales espacées (« AUJOURD'HUI »).
class Overline extends StatelessWidget {
  const new(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text.toUpperCase(),
              style: LumiereType.overline(context),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Bloc groupé : un bloc blanc, des lignes séparées par un filet retiré de
/// 16 px ; [label] en surtitre au-dessus.
class GroupedBlock extends StatelessWidget {
  const new({required this.children, this.label, super.key});

  final List<Widget> children;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final label = this.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) Overline(label),
        LumiereTile(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) Divider(height: 1, indent: 16, color: t.separator),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Niveau de risque : point + mot en capitales (listes) ou pastille pleine
/// avec icône (fiches, tuiles). Le mot est toujours écrit.
class SeverityBadge extends StatelessWidget {
  const new(this.severity, this.word, {this.filled = false, super.key});

  final Severity severity;
  final String word;

  /// Pastille pleine avec icône.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final (text, dot, soft, _) = severity.colors(LumiereTokens.of(context));
    if (filled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: soft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(severity.icon, size: 16, color: text),
            const SizedBox(width: 6),
            Text(word, style: LumiereType.meta(context, color: text)),
          ],
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          word.toUpperCase(),
          style: LumiereType.overline(context, color: text),
        ),
      ],
    );
  }
}

/// Rôle montré sur un avatar.
enum AvatarRole { admin, moderator }

/// Photo de profil ronde ; initiales sur un fond doux sans photo ; badge de
/// rôle facultatif.
class AccountAvatar extends StatelessWidget {
  const new({
    required this.name,
    this.image,
    this.size = 48,
    this.role,
    this.roleLabel,
    super.key,
  });

  /// Nom ou e-mail : initiales et couleur stable.
  final String name;
  final ImageProvider? image;
  final double size;
  final AvatarRole? role;

  /// Mot du badge (« Admin », « Modo »).
  final String? roleLabel;

  /// Deux initiales tirées de [name].
  static String initialsOf(String name) {
    final words = name
        .split(RegExp(r'[\s@._-]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final first = words.first.characters.first;
    final second = words.length > 1 ? words[1].characters.first : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    const families = [
      IconFamily.accent,
      IconFamily.info,
      IconFamily.violet,
      IconFamily.amber,
      IconFamily.success,
    ];
    final hash = name.codeUnits.fold(0, (a, c) => (a * 31 + c) & 0xFFFF);
    final (fg, bg) = families[hash % families.length].colors(t);
    final image = this.image;
    final circle = ClipOval(
      child: Container(
        width: size,
        height: size,
        color: bg,
        alignment: Alignment.center,
        child: image == null
            ? Text(
                initialsOf(name),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.36,
                  color: fg,
                ),
              )
            : Image(
                image: image,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Text(
                  initialsOf(name),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: size * 0.36,
                    color: fg,
                  ),
                ),
              ),
      ),
    );
    final role = this.role;
    final label = roleLabel;
    return Semantics(
      label: [name, ?label].join(', '),
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        width: size + (role == null ? 0 : 8),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            if (role != null && label != null)
              Positioned(
                right: 0,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: role == AvatarRole.admin ? t.ink : t.info,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: t.tile, width: 1.5),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w800,
                      fontSize: 9,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Vignette d'une ligne d'alerte : image carrée 1:1, anneau de gravité de
/// 2 px décalé de 2 px, petite icône du type en bas à droite. Sans image :
/// bulle blanche avec le début du texte, ou grande icône du type.
class AlertThumb extends StatelessWidget {
  const new({
    required this.severity,
    required this.typeIcon,
    this.image,
    this.bubble,
    this.size = 88,
    super.key,
  });

  final Severity severity;
  final IconData typeIcon;
  final ImageProvider? image;

  /// Début du texte d'un message, montré en bulle.
  final String? bubble;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final (text, _, soft, ring) = severity.colors(t);
    final image = this.image;
    final bubble = this.bubble;
    final inner = size - 8;
    final Widget content;
    if (image != null) {
      content = Image(
        image: image,
        fit: BoxFit.cover,
        width: inner,
        height: inner,
        errorBuilder: (_, _, _) => Center(
          child: Icon(typeIcon, color: text, size: inner * 0.4),
        ),
      );
    } else if (bubble != null && bubble.trim().isNotEmpty) {
      content = Container(
        color: soft,
        padding: const EdgeInsets.all(8),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: t.tile,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            bubble,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 9.5,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: t.ink2,
            ),
          ),
        ),
      );
    } else {
      content = Container(
        color: soft,
        alignment: Alignment.center,
        child: Icon(typeIcon, color: text, size: inner * 0.42),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  LumiereSpace.radiusControl + 4,
                ),
                border: Border.all(color: ring, width: 2),
              ),
              padding: const EdgeInsets.all(2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
                child: SizedBox.square(dimension: inner, child: content),
              ),
            ),
            if (image != null || (bubble?.trim().isNotEmpty ?? false))
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: t.ink.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(typeIcon, size: 13, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ligne d'alerte ou de signalement : vignette à gauche ; à droite le
/// niveau, le titre, la description (ou des étiquettes) et la méta. Toute
/// la ligne se touche.
class AlertRow extends StatelessWidget {
  const new({
    required this.thumb,
    required this.severity,
    required this.severityWord,
    required this.title,
    this.description,
    this.tags = const [],
    this.meta,
    this.leadingBadges = const [],
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.longPressHint,
    super.key,
  });

  final AlertThumb thumb;

  /// Action à droite (menu « ⋯ »).
  final Widget? trailing;
  final Severity severity;
  final String severityWord;
  final String title;
  final String? description;

  /// Étiquettes (motif, « Signalé 3 fois ») à la place ou en plus de la
  /// description.
  final List<String> tags;
  final String? meta;

  /// Pastilles avant le niveau (épinglée…).
  final List<Widget> leadingBadges;
  final VoidCallback? onTap;

  /// Appui long (sélection, actions) ; [longPressHint] le dit aux lecteurs
  /// d'écran.
  final VoidCallback? onLongPress;
  final String? longPressHint;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final description = this.description;
    final meta = this.meta;
    final row = Padding(
      padding: const EdgeInsets.all(LumiereSpace.inner - 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          thumb,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SeverityBadge(severity, severityWord),
                    ...leadingBadges,
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: LumiereType.card(context),
                ),
                if (description != null && description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: LumiereType.small(context),
                  ),
                ],
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final tag in tags) TagChip(tag)],
                  ),
                ],
                if (meta != null) ...[
                  const SizedBox(height: 6),
                  Text(meta, style: LumiereType.meta(context)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    if (onTap == null && onLongPress == null) {
      return MergeSemantics(child: row);
    }
    return MergeSemantics(
      child: Semantics(
        button: true,
        onLongPressHint: onLongPress == null ? null : longPressHint,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          splashColor: t.neutralSoft,
          child: row,
        ),
      ),
    );
  }
}

/// Étiquette neutre (motif, « Avec un compte »).
class TagChip extends StatelessWidget {
  const new(this.text, {this.icon, super.key});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final icon = this.icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.neutralSoft,
        borderRadius: BorderRadius.circular(LumiereSpace.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: t.ink2),
            const SizedBox(width: 4),
          ],
          Text(text, style: LumiereType.meta(context, color: t.ink2)),
        ],
      ),
    );
  }
}

/// Choix d'un filtre : valeur, libellé et compteur facultatif.
typedef FilterChoice<T> = ({T value, String label, int? count});

/// Sélecteur segmenté (3 choix au plus, largeurs égales) : fond « creux »,
/// choix actif en tuile blanche ; compteur en pastille « encre » pour
/// l'actif.
class SegmentedFilter<T> extends StatelessWidget {
  const new({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    super.key,
  });

  final List<FilterChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Version basse (période 7 j · 30 j · 90 j).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.hollow,
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (final choice in choices)
            _flex(
              compact,
              Semantics(
                selected: choice.value == selected,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(choice.value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    constraints: BoxConstraints(
                      minHeight: compact ? 36 : LumiereSpace.target,
                    ),
                    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: choice.value == selected
                          ? t.tile
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: choice.value == selected
                          ? t.controlShadow
                          : const [],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            choice.label,
                            overflow: TextOverflow.ellipsis,
                            style: LumiereType.body(
                              context,
                              color: choice.value == selected ? t.ink : t.ink3,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (choice.count case final count?) ...[
                          const SizedBox(width: 6),
                          if (choice.value == selected)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: t.ink,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$count',
                                style: LumiereType.meta(context, color: t.tile),
                              ),
                            )
                          else
                            Text('$count', style: LumiereType.meta(context)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _flex(bool compact, Widget child) =>
      compact ? child : Expanded(child: child);
}

/// Puces défilantes (plus de 3 choix) : pilules blanches bordées, l'active
/// pleine « encre ».
class ChipFilters<T> extends StatelessWidget {
  const new({
    required this.choices,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<FilterChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, choice) in choices.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Semantics(
              selected: choice.value == selected,
              button: true,
              child: Material(
                color: choice.value == selected ? t.ink : t.tile,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LumiereSpace.radiusPill),
                  side: BorderSide(
                    color: choice.value == selected ? t.ink : t.stroke,
                  ),
                ),
                child: InkWell(
                  customBorder: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      LumiereSpace.radiusPill,
                    ),
                  ),
                  onTap: () => onChanged(choice.value),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: LumiereSpace.target - 4,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          [
                            choice.label,
                            if (choice.count case final c?) '$c',
                          ].join(' · '),
                          style: LumiereType.body(
                            context,
                            color: choice.value == selected ? t.tile : t.ink2,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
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

/// Onglet de la console : icône, libellé, compteur facultatif.
typedef ConsoleTabItem = ({IconData icon, String label, int? badge});

/// Onglets de la console : cartes défilantes de 84 px, icône au-dessus du
/// libellé ; l'actif est une tuile blanche avec pastille menthe.
class ConsoleTabs extends StatelessWidget {
  const new({required this.tabs, required this.controller, super.key});

  final List<ConsoleTabItem> tabs;
  final TabController controller;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: LumiereSpace.screen),
        child: Row(
          children: [
            for (final (i, tab) in tabs.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _tab(context, t, i, tab),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    LumiereTokens t,
    int i,
    ConsoleTabItem tab,
  ) {
    final active = controller.index == i;
    final badge = tab.badge;
    return Semantics(
      selected: active,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => controller.animateTo(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 84,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? t.tile : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: active ? t.tileShadow : const [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: (badge ?? 0) > 0,
                backgroundColor: t.dangerDot,
                label: Text('${badge ?? 0}'),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: active ? t.mint : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      LumiereSpace.radiusIcon,
                    ),
                  ),
                  child: Icon(
                    tab.icon,
                    size: 20,
                    color: active ? t.accentStrong : t.ink3,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    LumiereType.meta(
                      context,
                      color: active ? t.accentStrong : t.ink3,
                    ).copyWith(
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton rond blanc de 44 px de l'en-tête (Retour, Exporter…).
class RoundIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: t.floatingShadow,
        ),
        child: Material(
          color: t.tile,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: LumiereSpace.target,
              child: Icon(icon, size: 20, color: t.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Styles des boutons de la charte qui ne sont pas ceux du thème.
abstract final class LumiereButtons {
  /// Danger : texte rouge sur fond rouge doux (actions destructrices,
  /// toujours confirmées).
  static ButtonStyle danger(BuildContext context) {
    final t = LumiereTokens.of(context);
    return FilledButton.styleFrom(
      backgroundColor: t.dangerSoft,
      foregroundColor: t.danger,
      minimumSize: const Size(64, 48),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
      ),
      textStyle: LumiereType.button(context),
    );
  }
}

/// Barres d'une série (jours, heures) : barres pâles, la plus haute en
/// accent avec sa valeur au-dessus.
class SeriesBars extends StatelessWidget {
  const new({
    required this.values,
    this.labels = const [],
    this.height = 96,
    super.key,
  });

  final List<int> values;

  /// Libellés de l'axe (vides pour ne rien montrer sous une barre).
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final peak = values.isEmpty ? 0 : values.reduce(math.max);
    final peakIndex = values.indexOf(peak);
    return Semantics(
      label: [
        for (final (i, v) in values.indexed)
          '${i < labels.length ? labels[i] : i + 1} : $v',
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, v) in values.indexed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (i == peakIndex && peak > 0)
                            Text('$peak', style: LumiereType.meta(context)),
                          Container(
                            height: peak == 0
                                ? 2
                                : math.max(2, (height - 18) * v / peak),
                            decoration: BoxDecoration(
                              color: i == peakIndex && peak > 0
                                  ? t.accent
                                  : t.accentPale,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (labels.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                for (final label in labels)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: LumiereType.meta(context),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Catégorie d'un graphique : libellé et valeur.
typedef ChartEntry = ({String label, int value});

/// Barre empilée de catégories (14 px, écarts blancs de 2 px) et légende à
/// deux colonnes avec valeurs ; couleurs des séries dans l'ordre.
class StackedBar extends StatelessWidget {
  const new({required this.entries, super.key});

  final List<ChartEntry> entries;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final shown = [
      for (final e in entries)
        if (e.value > 0) e,
    ];
    // Au-delà de 6 séries : regroupées dans la dernière.
    final total = shown.fold(0, (a, e) => a + e.value);
    Color colorAt(int i) => t.series[math.min(i, t.series.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 14,
            child: total == 0
                ? ColoredBox(color: t.track)
                : Row(
                    children: [
                      for (final (i, e) in shown.indexed) ...[
                        if (i > 0)
                          ColoredBox(
                            color: t.tile,
                            child: const SizedBox(width: 2),
                          ),
                        Expanded(
                          flex: e.value,
                          child: ColoredBox(color: colorAt(i)),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          runSpacing: 8,
          children: [
            for (final (i, e) in shown.indexed)
              FractionallySizedBox(
                widthFactor: 0.5,
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorAt(i),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        e.label,
                        overflow: TextOverflow.ellipsis,
                        style: LumiereType.small(context, color: t.ink2),
                      ),
                    ),
                    Text(
                      '${e.value}',
                      style: LumiereType.meta(context, color: t.ink),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Classement (motif, opérateur) : barres horizontales accent sur la
/// piste, libellé à gauche, valeur à droite.
class RankBars extends StatelessWidget {
  const new({required this.entries, this.colors, super.key});

  final List<ChartEntry> entries;

  /// Couleur de chaque barre (opérateurs) ; accent par défaut.
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final max = entries.fold(0, (a, e) => math.max(a, e.value));
    return Column(
      children: [
        for (final (i, e) in entries.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Semantics(
              label: '${e.label} : ${e.value}',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.label,
                          overflow: TextOverflow.ellipsis,
                          style: LumiereType.small(context, color: t.ink2),
                        ),
                      ),
                      Text(
                        '${e.value}',
                        style: LumiereType.meta(context, color: t.ink),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: max == 0 ? 0 : e.value / max,
                      minHeight: 8,
                      backgroundColor: t.track,
                      color: colors != null && i < colors!.length
                          ? colors![i]
                          : t.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Encadré d'invitation en pointillés (« Vous avez reçu une arnaque ? »).
class InviteBox extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return CustomPaint(
      painter: _DashedBorder(t.strokeStrong),
      child: Padding(
        padding: const EdgeInsets.all(LumiereSpace.inner + 2),
        child: child,
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(LumiereSpace.radiusTile),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
