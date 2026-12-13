import 'package:flutter/widgets.dart';

import '../core/models/vault_models.dart';
import '../core/security/password_generator.dart';
import '../state/app_providers.dart';
import 'app_localizations.dart';

export 'app_language.dart';
export 'app_localizations.dart';

final AppLocalizations _fallbackL10n =
    lookupAppLocalizations(const Locale('zh'));

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this) ?? _fallbackL10n;
}

extension ItemCategoryL10n on ItemCategory {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        ItemCategory.login => l10n.categoryLogin,
        ItemCategory.creditCard => l10n.categoryCreditCard,
        ItemCategory.identity => l10n.categoryIdentity,
        ItemCategory.secureNote => l10n.categorySecureNote,
        ItemCategory.password => l10n.categoryPassword,
        ItemCategory.bankAccount => l10n.categoryBankAccount,
        ItemCategory.license => l10n.categoryLicense,
        ItemCategory.passport => l10n.categoryPassport,
        ItemCategory.computer => l10n.categoryComputer,
        ItemCategory.wifi => l10n.categoryWifi,
        ItemCategory.misc => l10n.categoryMisc,
        ItemCategory.passkey => l10n.categoryPasskey,
      };
}

extension AuditFilterTypeL10n on AuditFilterType {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        AuditFilterType.strong => l10n.auditStrongLabel,
        AuditFilterType.breached => l10n.auditBreachedLabel,
        AuditFilterType.weak => l10n.auditWeakLabel,
        AuditFilterType.similar => l10n.auditSimilarLabel,
        AuditFilterType.old => l10n.auditOldLabel,
        AuditFilterType.missing2fa => l10n.auditMissing2faLabel,
        AuditFilterType.expiring => l10n.auditExpiringLabel,
      };

  String localizedDescription(AppLocalizations l10n) => switch (this) {
        AuditFilterType.strong => l10n.auditStrongDesc,
        AuditFilterType.breached => l10n.auditBreachedDesc,
        AuditFilterType.weak => l10n.auditWeakDesc,
        AuditFilterType.similar => l10n.auditSimilarDesc,
        AuditFilterType.old => l10n.auditOldDesc,
        AuditFilterType.missing2fa => l10n.auditMissing2faDesc,
        AuditFilterType.expiring => l10n.auditExpiringDesc,
      };
}

extension ItemSortOrderL10n on ItemSortOrder {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        ItemSortOrder.title => l10n.sortTitle,
        ItemSortOrder.chineseFirstChar => l10n.sortChineseFirstChar,
        ItemSortOrder.updatedAt => l10n.sortUpdatedAt,
        ItemSortOrder.createdAt => l10n.sortCreatedAt,
      };
}

extension BrowseFilterL10n on BrowseFilter {
  String localizedLabel(AppLocalizations l10n) => switch (kind) {
        BrowseFilterKind.all => l10n.browseAllItems,
        BrowseFilterKind.favorites => l10n.browseFavorites,
        BrowseFilterKind.category =>
          category?.localizedLabel(l10n) ?? l10n.browseCategory,
        BrowseFilterKind.tag => '#$tag',
        BrowseFilterKind.audit =>
          auditType?.localizedLabel(l10n) ?? l10n.browseAudit,
        BrowseFilterKind.passkey => l10n.categoryPasskey,
        BrowseFilterKind.totp => l10n.sidebarTotp,
        BrowseFilterKind.attachments => l10n.sidebarAttachments,
        BrowseFilterKind.archived => l10n.sidebarArchived,
        BrowseFilterKind.trash => l10n.sidebarTrash,
      };
}

extension PasswordStrengthLevelL10n on PasswordStrengthLevel {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
        PasswordStrengthLevel.veryWeak => l10n.strengthVeryWeak,
        PasswordStrengthLevel.weak => l10n.strengthWeak,
        PasswordStrengthLevel.fair => l10n.strengthFair,
        PasswordStrengthLevel.strong => l10n.strengthStrong,
        PasswordStrengthLevel.veryStrong => l10n.strengthVeryStrong,
      };
}

extension VaultItemL10n on VaultItem {
  String localizedDerivedSubtitle(AppLocalizations l10n) {
    if (subtitle.trim().isNotEmpty) return subtitle;
    for (final f in fields) {
      if (!f.isSensitive &&
          f.value.trim().isNotEmpty &&
          (f.type == FieldType.email ||
              f.type == FieldType.phone ||
              f.type == FieldType.text ||
              f.type == FieldType.url)) {
        return f.value.trim();
      }
    }
    return category.localizedLabel(l10n);
  }
}

/// Maps built-in template field labels (when still equal to default template text)
/// to the active UI locale while preserving custom user-edited labels verbatim.
String localizedFieldLabel(ItemField field, AppLocalizations l10n) {
  if (field.isCustom) return field.label;
  return switch ((field.id, field.label)) {
    ('username', '用户名 / 账号') => l10n.fieldLabelUsername,
    ('username', '用户名') => l10n.fieldLabelUsernameShort,
    ('email', '邮箱') => l10n.fieldLabelEmail,
    ('email', '电子邮箱') => l10n.fieldLabelEmailFull,
    ('email', '授权邮箱') => l10n.fieldLabelLicenseEmail,
    ('phone', '手机号') => l10n.fieldLabelPhone,
    ('phone', '预留手机号') => l10n.fieldLabelReservedPhone,
    ('phone', '联系电话') => l10n.fieldLabelContactPhone,
    ('password', '密码') => l10n.fieldLabelPassword,
    ('password', 'Wi-Fi 密码') => l10n.fieldLabelWifiPassword,
    ('password', '登录密码') => l10n.fieldLabelLoginPassword,
    ('url', '网址 (URL)') => l10n.fieldLabelUrl,
    ('url', '官网 / 下载地址') => l10n.fieldLabelLicenseUrl,
    ('url', '关联网址 (URL)') => l10n.fieldLabelRelatedUrl,
    ('url', '相关链接') => l10n.fieldLabelMiscUrl,
    ('totp', '动态验证码 (TOTP)') => l10n.fieldLabelTotp,
    ('note', '备注') => l10n.fieldLabelNote,
    ('note', '加密笔记内容') => l10n.fieldLabelSecureNoteContent,
    ('holder', '持卡人姓名') => l10n.fieldLabelHolder,
    ('card_number', '卡号') => l10n.fieldLabelCardNumber,
    ('expiry', '有效期 (MM/YY)') => l10n.fieldLabelCardExpiry,
    ('expiry', '到期日期') => l10n.fieldLabelExpiryDate,
    ('expiry', '有效期至 (YYYY-MM-DD)') => l10n.fieldLabelPassportExpiry,
    ('cvv', '安全码 (CVV)') => l10n.fieldLabelCvv,
    ('pin', '取款密码 (PIN)') => l10n.fieldLabelCardPin,
    ('pin', '查询密码 / 网银 PIN') => l10n.fieldLabelBankPin,
    ('bank', '发卡银行') => l10n.fieldLabelBank,
    ('bank_name', '银行名称') => l10n.fieldLabelBankName,
    ('owner', '户名') => l10n.fieldLabelBankOwner,
    ('account_no', '银行账号') => l10n.fieldLabelAccountNo,
    ('branch', '开户行 / Swift') => l10n.fieldLabelBranch,
    ('full_name', '姓名') => l10n.fieldLabelFullName,
    ('full_name', '持照人姓名') => l10n.fieldLabelPassportHolder,
    ('id_number', '证件号码') => l10n.fieldLabelIdNumber,
    ('address', '居住地址') => l10n.fieldLabelAddress,
    ('birthday', '出生日期') => l10n.fieldLabelBirthday,
    ('product', '软件名称') => l10n.fieldLabelProduct,
    ('license_key', '序列号 / 激活码') => l10n.fieldLabelLicenseKey,
    ('ssid', '网络名称 (SSID)') => l10n.fieldLabelSsid,
    ('security', '加密类型') => l10n.fieldLabelWifiSecurity,
    ('router_url', '路由器管理地址') => l10n.fieldLabelRouterUrl,
    ('admin_pwd', '管理员密码') => l10n.fieldLabelAdminPassword,
    ('passport_no', '护照号') => l10n.fieldLabelPassportNo,
    ('country', '签发国家 / 地区') => l10n.fieldLabelCountry,
    ('issued_at', '签发日期') => l10n.fieldLabelIssuedAt,
    ('host', '主机名 / IP') => l10n.fieldLabelHost,
    ('os', '操作系统') => l10n.fieldLabelOs,
    ('port', '端口 / SSH') => l10n.fieldLabelPort,
    ('account', '编号 / 账号') => l10n.fieldLabelMiscAccount,
    ('secret', '机密内容') => l10n.fieldLabelMiscSecret,
    ('rp_id', '网站 / 域名 (RP ID)') => l10n.fieldLabelPasskeyRpId,
    ('passkey_id', '通行密钥 / 公钥') => l10n.fieldLabelPasskeyId,
    ('private_key', '私钥 / 凭据密钥') => l10n.fieldLabelPasskeyPrivateKey,
    ('recovery_code', '恢复码') => l10n.fieldLabelPasskeyRecovery,
    _ => field.label,
  };
}
