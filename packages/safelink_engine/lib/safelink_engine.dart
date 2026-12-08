/// Moteur de détection de SafeLink.
///
/// Dart pur : aucune dépendance à Flutter, aucun accès réseau. Les verdicts
/// sont prudents par construction et ne qualifient jamais un contenu de sûr.
library;

export 'src/apk/apk_analyzer.dart';
export 'src/apk/installed_apps.dart';
export 'src/apk/safelink_app.dart';
export 'src/combined/combined_analyzer.dart';
export 'src/common/analysis.dart';
export 'src/common/codes.dart' show stableCodePattern;
export 'src/common/content_type.dart';
export 'src/common/notes.dart';
export 'src/common/provider_result.dart';
export 'src/common/signal.dart';
export 'src/common/verdicts.dart';
export 'src/data/data_bundle.dart';
export 'src/document/document_analyzer.dart';
export 'src/document/document_reader.dart';
export 'src/document/pdf_reader.dart';
export 'src/message/message_analyzer.dart';
export 'src/message/message_dictionary.dart';
export 'src/message/message_extraction.dart';
export 'src/message/message_grammar.dart';
export 'src/message/message_reading.dart';
export 'src/message/message_rules.dart';
export 'src/message/message_text.dart';
export 'src/phone/phone_numbers.dart';
export 'src/url/brands.dart';
export 'src/url/idna.dart';
export 'src/url/ip_address.dart';
export 'src/url/link_identity.dart';
export 'src/url/online_evidence.dart';
export 'src/url/online_rules.dart';
export 'src/url/parsed_url.dart';
export 'src/url/public_suffix_list.dart';
export 'src/url/punycode.dart';
export 'src/url/unicode_security.dart';
export 'src/url/url_analyzer.dart';
export 'src/url/url_masking.dart';
export 'src/url/url_parser.dart';
export 'src/url/url_rules.dart';
