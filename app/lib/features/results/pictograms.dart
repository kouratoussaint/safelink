import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Image et mots courts d'un indice ou d'un geste : ce que l'utilisateur
/// voit d'abord, avant toute phrase.
typedef Pictogram = ({IconData icon, String label});

/// Pictogramme d'un indice, d'après son code stable ; `null` si le code
/// n'a pas de pictogramme (la phrase complète est alors affichée).
Pictogram? signalPictogram(String code, AppLocalizations l10n) {
  Pictogram p(IconData icon, String label) => (icon: icon, label: label);
  return switch (code) {
    'URL_REPORTED' => p(SafeIcons.shieldWarning, l10n.sigReported),
    'URL_DOMAIN_NEW' => p(SafeIcons.newItem, l10n.sigDomainNew),
    'URL_DOMAIN_NOT_FOUND' => p(SafeIcons.cloudOff, l10n.sigDomainNotFound),
    'URL_USER_CONTENT' => p(SafeIcons.groups, l10n.sigUserContent),
    'URL_SHARED_HOSTING' => p(SafeIcons.buildings, l10n.sigSharedHosting),
    'URL_BRAND_LOOKALIKE' => p(SafeIcons.copy, l10n.sigBrandLookalike),
    'URL_BRAND_TYPO' => p(SafeIcons.spellcheck, l10n.sigBrandTypo),
    'URL_BRAND_IN_DOMAIN' ||
    'URL_BRAND_IN_SUBDOMAIN' ||
    'URL_BRAND_DOMAIN_IN_SUBDOMAIN' ||
    'URL_BRAND_IN_PATH' ||
    'URL_BRAND_OTHER_SUFFIX' => p(SafeIcons.storefront, l10n.sigBrandName),
    'URL_SHORTENER' => p(SafeIcons.visibilityOff, l10n.sigShortener),
    'URL_REDIRECT_PARAMETER' => p(SafeIcons.route, l10n.sigRedirect),
    'URL_APK_DOWNLOAD' => p(SafeIcons.installMobile, l10n.sigApk),
    'URL_BAIT_WORDS' => p(SafeIcons.phishing, l10n.sigBaitWords),
    'URL_CREDENTIALS' ||
    'URL_CREDENTIALS_DECEPTIVE' => p(SafeIcons.mask, l10n.sigDeceptiveAddress),
    'URL_IP_LITERAL' ||
    'URL_IP_UNUSUAL_NOTATION' => p(SafeIcons.pin, l10n.sigNumericAddress),
    'URL_MIXED_SCRIPTS' ||
    'URL_IMITATES_LATIN' ||
    'URL_INTERNATIONALIZED' ||
    'URL_HOST_PUNYCODE' ||
    'URL_UNUSUAL_HOST_CHARACTERS' ||
    'URL_INVISIBLE_CHARACTERS' ||
    'URL_ENCODED_HOST' => p(SafeIcons.translate, l10n.sigTrickLetters),
    'URL_UNENCRYPTED' => p(SafeIcons.lockOpen, l10n.sigUnencrypted),
    'URL_UNUSUAL_PORT' ||
    'URL_MANY_SUBDOMAINS' ||
    'URL_UNLISTED_SUFFIX' ||
    'URL_SINGLE_LABEL_HOST' ||
    'URL_UNUSUAL_SLASHES' ||
    'URL_PERCENT_ENCODED' => p(SafeIcons.help, l10n.sigOddAddress),
    'URL_TOO_LONG' => p(SafeIcons.ruler, l10n.sigTooLong),
    'URL_EMAIL_ADDRESS' => p(SafeIcons.email, l10n.sigEmail),
    'URL_NON_WEB_SCHEME' ||
    'URL_NOT_A_URL' ||
    'URL_EMPTY' ||
    'URL_INVALID_HOST' ||
    'URL_INVALID_PORT' ||
    'URL_NOT_ANALYZED' => p(SafeIcons.block, l10n.sigNotWeb),
    'URL_SCHEME_ADDED' ||
    'URL_SCHEME_ASSUMED' ||
    'URL_DEFAULT_PORT_REMOVED' ||
    'URL_DOT_SEGMENTS_RESOLVED' ||
    'URL_HOST_CHARS_NORMALIZED' ||
    'URL_HOST_PERCENT_DECODED' ||
    'URL_INVISIBLE_CHARS_REMOVED' ||
    'URL_SLASHES_NORMALIZED' ||
    'URL_TRAILING_DOT_REMOVED' ||
    'URL_WHITESPACE_REMOVED' => p(SafeIcons.magic, l10n.sigCorrected),
    'MSG_CREDENTIALS_REQUEST' => p(SafeIcons.password, l10n.sigAskCode),
    'MSG_SECRET_ENTRY' => p(SafeIcons.dialpad, l10n.sigSecretEntry),
    'MSG_MISTAKEN_TRANSFER' => p(SafeIcons.exchange, l10n.sigMistakenTransfer),
    'MSG_USSD_TRANSFER' => p(SafeIcons.dialpad, l10n.sigUssd),
    'MSG_FAKE_ALERT' => p(SafeIcons.bug, l10n.sigFakeAlert),
    'MSG_PAYMENT_REQUEST' => p(SafeIcons.payments, l10n.sigPayment),
    'MSG_PRIZE' => p(SafeIcons.gift, l10n.sigPrize),
    'MSG_ACCOUNT_THREAT' => p(SafeIcons.lockClock, l10n.sigAccountThreat),
    'MSG_OFF_CHANNEL' => p(SafeIcons.forum, l10n.sigOffChannel),
    'MSG_LINK_BRAND_MISMATCH' => p(SafeIcons.linkOff, l10n.sigLinkMismatch),
    'MSG_PHONE_BRAND_MISMATCH' => p(
      SafeIcons.phoneDisabled,
      l10n.sigPhoneMismatch,
    ),
    'MSG_SELECTION' => p(SafeIcons.work, l10n.sigSelection),
    'MSG_IMPERSONATION' => p(SafeIcons.badge, l10n.sigImpersonation),
    'MSG_CALL_NUMBER' => p(SafeIcons.phoneForwarded, l10n.sigCallNumber),
    'MSG_URGENCY' => p(SafeIcons.timer, l10n.sigUrgency),
    'MSG_LINK_ACTION' => p(SafeIcons.touch, l10n.sigLinkAction),
    'MSG_DEFANGED_LINK' => p(SafeIcons.link, l10n.sigDefanged),
    'MSG_FAKE_RELATIVE' => p(SafeIcons.personOff, l10n.sigFakeRelative),
    'MSG_MONEY_ASK' => p(SafeIcons.payments, l10n.sigMoneyAsk),
    'MSG_NEW_NUMBER' => p(SafeIcons.phoneForwarded, l10n.sigNewNumber),
    'MSG_DISTRESS' => p(SafeIcons.emergency, l10n.sigDistress),
    'DOC_PROGRAM_DISGUISED' => p(SafeIcons.mask, l10n.sigDocProgramDisguised),
    'DOC_DOUBLE_EXTENSION' => p(SafeIcons.mask, l10n.sigDocDoubleExtension),
    'DOC_PROGRAM' => p(SafeIcons.installMobile, l10n.sigDocProgram),
    'DOC_ARCHIVE_PROGRAM' => p(SafeIcons.folderOpen, l10n.sigDocArchiveProgram),
    'DOC_PDF_LAUNCH' => p(SafeIcons.play, l10n.sigDocPdfLaunch),
    'DOC_PDF_AUTO_ACTION' => p(SafeIcons.code, l10n.sigDocPdfAutoAction),
    'DOC_REMOTE_TEMPLATE' => p(SafeIcons.public, l10n.sigDocRemoteTemplate),
    'DOC_DDE_FIELD' => p(SafeIcons.code, l10n.sigDocDde),
    'DOC_HTML_PASSWORD' => p(SafeIcons.password, l10n.sigDocHtmlPassword),
    'DOC_MACROS' => p(SafeIcons.code, l10n.sigDocMacros),
    'DOC_PDF_JAVASCRIPT' => p(SafeIcons.code, l10n.sigDocPdfJavaScript),
    'DOC_RTF_OBJECT' => p(SafeIcons.attachment, l10n.sigDocRtfObject),
    'DOC_HTML_ACTIVE' => p(SafeIcons.outgoingMail, l10n.sigDocHtmlActive),
    'DOC_EXTENSION_MISMATCH' => p(SafeIcons.file, l10n.sigDocExtensionMismatch),
    'DOC_EMBEDDED_FILE' => p(SafeIcons.attachment, l10n.sigDocEmbeddedFile),
    'DOC_SUBMIT_FORM' => p(SafeIcons.textFields, l10n.sigDocSubmitForm),
    'APK_NOT_FROM_STORE' ||
    'APP_OUTSIDE_STORE' => p(SafeIcons.playStore, l10n.sigApkNotFromStore),
    'APP_FAKE_BRAND' => p(SafeIcons.shieldWarning, l10n.sigApkFake),
    'APP_FAKE_SAFELINK' => p(SafeIcons.shieldWarning, l10n.sigApkFake),
    'APP_SAFELINK_OFFICIAL' => p(
      SafeIcons.checkCircle,
      l10n.sigApkSafeLinkOfficial,
    ),
    'APP_OFFICIAL_OUTSIDE_STORE' => p(SafeIcons.copy, l10n.appsSigOfficialCopy),
    'APP_STEALER_ACTIVE' => p(SafeIcons.wallet, l10n.sigApkStealer),
    'APP_ACCESSIBILITY_ON' => p(
      SafeIcons.accessibility,
      l10n.sigApkAccessibility,
    ),
    'APP_DEVICE_ADMIN_ON' => p(SafeIcons.phoneLock, l10n.sigApkDeviceAdmin),
    'APP_SMS_GRANTED' => p(SafeIcons.sms, l10n.sigApkReadsSms),
    'APP_NOTIFICATIONS_ON' => p(
      SafeIcons.notificationsActive,
      l10n.sigApkNotifications,
    ),
    'APP_CALLS_GRANTED' => p(SafeIcons.dialpad, l10n.sigApkCalls),
    'APP_SENDS_SMS_GRANTED' => p(SafeIcons.outgoingMail, l10n.sigApkSendsSms),
    'APP_INSTALLS_APPS' => p(SafeIcons.installMobile, l10n.sigApkInstallsApps),
    'APP_DEBUG_SIGNED' => p(SafeIcons.key, l10n.sigApkDebug),
    'APK_FAKE_BRAND_APP' => p(SafeIcons.shieldWarning, l10n.sigApkFake),
    'APK_FAKE_SAFELINK' => p(SafeIcons.shieldWarning, l10n.sigApkFake),
    'APK_SAFELINK_OFFICIAL' => p(
      SafeIcons.checkCircle,
      l10n.sigApkSafeLinkOfficial,
    ),
    'APK_BRAND_NAME' => p(SafeIcons.badge, l10n.sigApkBrand),
    'APK_READS_SMS' => p(SafeIcons.sms, l10n.sigApkReadsSms),
    'APK_SENDS_SMS' => p(SafeIcons.outgoingMail, l10n.sigApkSendsSms),
    'APK_ACCESSIBILITY' => p(SafeIcons.accessibility, l10n.sigApkAccessibility),
    'APK_NOTIFICATIONS' => p(
      SafeIcons.notificationsActive,
      l10n.sigApkNotifications,
    ),
    'APK_OVERLAY' => p(SafeIcons.layers, l10n.sigApkOverlay),
    'APK_DEVICE_ADMIN' => p(SafeIcons.phoneLock, l10n.sigApkDeviceAdmin),
    'APK_INSTALLS_APPS' => p(SafeIcons.installMobile, l10n.sigApkInstallsApps),
    'APK_CALLS' => p(SafeIcons.dialpad, l10n.sigApkCalls),
    'APK_CONTACTS' => p(SafeIcons.contacts, l10n.sigApkContacts),
    'APK_DEBUG_SIGNED' => p(SafeIcons.key, l10n.sigApkDebug),
    'APK_OLD_TARGET' => p(SafeIcons.historyOff, l10n.sigApkOldTarget),
    'APK_STEALER_PATTERN' => p(SafeIcons.wallet, l10n.sigApkStealer),
    _ => null,
  };
}

/// Pictogramme d'un geste recommandé ; `forbid` marque une interdiction
/// (« ne … pas »), dessinée en rouge. `null` si le code est inconnu.
({IconData icon, String label, bool forbid})? actionPictogram(
  String code,
  AppLocalizations l10n,
) {
  ({IconData icon, String label, bool forbid}) p(
    IconData icon,
    String label, {
    bool forbid = false,
  }) => (icon: icon, label: label, forbid: forbid);
  return switch (code) {
    'DO_NOT_OPEN' => p(SafeIcons.doNotTouch, l10n.actDoNotOpen, forbid: true),
    'DELETE_MESSAGE' => p(SafeIcons.delete, l10n.actDeleteMessage),
    'IF_ALREADY_OPENED' => p(SafeIcons.lockReset, l10n.actIfAlreadyOpened),
    'NEVER_SHARE_CODES' => p(
      SafeIcons.password,
      l10n.actNeverShareCodes,
      forbid: true,
    ),
    'VERIFY_OFFICIAL_CHANNEL' => p(
      SafeIcons.supportAgent,
      l10n.actVerifyOfficial,
    ),
    'OPEN_ONLY_IF_EXPECTED' => p(
      SafeIcons.mailRead,
      l10n.actOpenOnlyIfExpected,
    ),
    'CHECK_BALANCE_OFFICIAL' => p(SafeIcons.wallet, l10n.actCheckBalance),
    'DO_NOT_DIAL' => p(
      SafeIcons.phoneDisabled,
      l10n.actDoNotDial,
      forbid: true,
    ),
    'IGNORE_FAKE_ALERT' => p(
      SafeIcons.doNotTouch,
      l10n.actIgnoreFakeAlert,
      forbid: true,
    ),
    'DO_NOT_PAY' => p(SafeIcons.moneyOff, l10n.actDoNotPay, forbid: true),
    'REPORT_AND_BLOCK' => p(SafeIcons.block, l10n.actReportAndBlock),
    'STAY_ALERT' => p(SafeIcons.visibility, l10n.actStayAlert),
    'CALL_USUAL_NUMBER' => p(SafeIcons.phoneInTalk, l10n.actCallUsualNumber),
    'DOC_DO_NOT_OPEN' => p(
      SafeIcons.doNotTouch,
      l10n.actDocDoNotOpen,
      forbid: true,
    ),
    'DOC_DELETE_FILE' => p(SafeIcons.delete, l10n.actDocDeleteFile),
    'STAY_ON_OFFICIAL_CHANNELS' => p(
      SafeIcons.verifiedUser,
      l10n.actStayOfficial,
    ),
    'PASTE_MESSAGE' => p(SafeIcons.paste, l10n.actPasteMessage),
    'APK_DO_NOT_INSTALL' => p(
      SafeIcons.doNotDisturb,
      l10n.actApkDoNotInstall,
      forbid: true,
    ),
    'APK_DELETE_FILE' => p(SafeIcons.delete, l10n.actApkDeleteFile),
    'APK_USE_STORE' => p(SafeIcons.playStore, l10n.actApkUseStore),
    'APK_KEEP_SAFELINK' => p(SafeIcons.checkCircle, l10n.actApkKeepSafeLink),
    'APK_IF_INSTALLED' => p(SafeIcons.lockReset, l10n.actApkIfInstalled),
    'APK_WARN_SENDER' => p(SafeIcons.campaign, l10n.actApkWarnSender),
    _ => null,
  };
}
