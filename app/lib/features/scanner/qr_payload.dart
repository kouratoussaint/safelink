import 'package:flutter/foundation.dart' show immutable;

/// Ce que contient un QR code, et donc ce que SafeLink en fait.
///
/// Le texte lu n'est jamais ouvert : un lien est analysé, un numéro à
/// appeler ou un SMS sont analysés comme un message (un code USSD de
/// transfert y est repéré), un réseau Wi-Fi est seulement décrit.
@immutable
sealed class QrPayload {
  const new();

  /// Classe le texte [raw] d'un QR code.
  static QrPayload of(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return const QrEmpty();
    final lower = text.toLowerCase();
    if (lower.startsWith('wifi:')) return QrWifi(_wifiField(text, 'S'));
    if (lower.startsWith('tel:')) {
      final number = _decode(text.substring(4));
      if (number.trim().isEmpty) return const QrEmpty();
      return QrToCheck('Appeler le $number', kind: QrKind.call);
    }
    if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      return _sms(text.substring(text.indexOf(':') + 1));
    }
    if (lower.startsWith('mailto:')) {
      return _mail(text.substring(7));
    }
    return QrToCheck(text);
  }

  /// `SMSTO:numéro:texte` ou `sms:numéro?body=texte`.
  static QrPayload _sms(String rest) {
    var number = rest;
    var body = '';
    final query = rest.indexOf('?');
    if (query >= 0) {
      number = rest.substring(0, query);
      body = _queryValue(rest.substring(query + 1), 'body') ?? '';
    } else {
      final colon = rest.indexOf(':');
      if (colon >= 0) {
        number = rest.substring(0, colon);
        body = rest.substring(colon + 1);
      }
    }
    number = _decode(number).trim();
    body = _decode(body).trim();
    if (number.isEmpty && body.isEmpty) return const QrEmpty();
    return QrToCheck(
      [
        if (number.isNotEmpty) 'Envoyer un SMS au $number',
        if (body.isNotEmpty) body,
      ].join(' : '),
      kind: QrKind.sms,
    );
  }

  /// `mailto:adresse?subject=…&body=…`.
  static QrPayload _mail(String rest) {
    final query = rest.indexOf('?');
    final address = _decode(query >= 0 ? rest.substring(0, query) : rest);
    final params = query >= 0 ? rest.substring(query + 1) : '';
    final subject = _queryValue(params, 'subject');
    final body = _queryValue(params, 'body');
    final parts = [
      if (address.trim().isNotEmpty) 'E-mail à ${address.trim()}',
      ?subject,
      ?body,
    ];
    if (parts.isEmpty) return const QrEmpty();
    return QrToCheck(parts.join(' : '), kind: QrKind.email);
  }

  static String? _queryValue(String query, String name) {
    for (final pair in query.split('&')) {
      final eq = pair.indexOf('=');
      if (eq < 0) continue;
      if (pair.substring(0, eq).toLowerCase() == name) {
        final value = _decode(pair.substring(eq + 1).replaceAll('+', ' '));
        return value.trim().isEmpty ? null : value.trim();
      }
    }
    return null;
  }

  /// Décode les `%XX` ; un texte mal formé reste tel quel.
  static String _decode(String value) {
    if (_badPercent.hasMatch(value)) return value;
    try {
      return Uri.decodeComponent(value);
    } on FormatException {
      return value;
    }
  }

  /// `%` qui n'est pas suivi de deux chiffres hexadécimaux.
  static final _badPercent = RegExp('%(?![0-9A-Fa-f]{2})');

  /// Champ [name] d'un `WIFI:T:WPA;S:nom;P:mot de passe;;`, avec ses
  /// caractères protégés par `\`. Le mot de passe n'est jamais lu.
  static String? _wifiField(String text, String name) {
    final body = text.substring(5);
    final fields = <String>[];
    final current = StringBuffer();
    var escaped = false;
    for (final char in body.split('')) {
      if (escaped) {
        current.write(char);
        escaped = false;
      } else if (char == r'\') {
        escaped = true;
      } else if (char == ';') {
        fields.add(current.toString());
        current.clear();
      } else {
        current.write(char);
      }
    }
    if (current.isNotEmpty) fields.add(current.toString());
    for (final field in fields) {
      final colon = field.indexOf(':');
      if (colon > 0 && field.substring(0, colon).toUpperCase() == name) {
        final value = field.substring(colon + 1);
        return value.isEmpty ? null : value;
      }
    }
    return null;
  }
}

/// Nature d'un contenu à vérifier.
enum QrKind {
  /// Lien, texte ou carte de visite : vérifié comme un partage.
  text,

  /// Numéro à appeler (souvent un code USSD).
  call,

  /// SMS à envoyer.
  sms,

  /// E-mail à envoyer.
  email,
}

/// Lien ou texte à vérifier, comme un texte partagé.
final class QrToCheck extends QrPayload {
  /// Crée le contenu.
  const new(this.text, {this.kind = QrKind.text});

  /// Texte à vérifier, en clair (un `tel:` devient « Appeler le … »).
  final String text;

  /// Nature du contenu.
  final QrKind kind;

  @override
  bool operator ==(Object other) =>
      other is QrToCheck && other.text == text && other.kind == kind;

  @override
  int get hashCode => Object.hash(text, kind);

  @override
  String toString() => 'QrToCheck(${kind.name}, ${text.length})';
}

/// Réseau Wi-Fi : décrit, pas vérifié (SafeLink vérifie les liens et les
/// messages).
final class QrWifi extends QrPayload {
  /// Crée le contenu.
  const new(this.network);

  /// Nom du réseau, s'il est donné.
  final String? network;

  @override
  bool operator ==(Object other) => other is QrWifi && other.network == network;

  @override
  int get hashCode => network.hashCode;

  @override
  String toString() => 'QrWifi';
}

/// QR code vide : rien à vérifier.
final class QrEmpty extends QrPayload {
  /// Crée le contenu.
  const new();

  @override
  bool operator ==(Object other) => other is QrEmpty;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'QrEmpty';
}
