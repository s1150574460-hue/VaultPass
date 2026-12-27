import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/item_preset_templates.dart';
import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/security/password_generator.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

IconData iconForCategory(ItemCategory category) {
  switch (category) {
    case ItemCategory.login:
      return LucideIcons.globe;
    case ItemCategory.creditCard:
      return LucideIcons.creditCard;
    case ItemCategory.identity:
      return LucideIcons.idCard;
    case ItemCategory.secureNote:
      return LucideIcons.fileText;
    case ItemCategory.password:
      return LucideIcons.keyRound;
    case ItemCategory.bankAccount:
      return LucideIcons.landmark;
    case ItemCategory.license:
      return LucideIcons.award;
    case ItemCategory.passport:
      return LucideIcons.plane;
    case ItemCategory.computer:
      return LucideIcons.monitor;
    case ItemCategory.wifi:
      return LucideIcons.wifi;
    case ItemCategory.misc:
      return LucideIcons.puzzle;
    case ItemCategory.passkey:
      return LucideIcons.userCog;
  }
}

Color colorForCategory(ItemCategory category) {
  switch (category) {
    case ItemCategory.login:
      return const Color(0xFF1976D2);
    case ItemCategory.creditCard:
      return const Color(0xFF7B1FA2);
    case ItemCategory.identity:
      return const Color(0xFF0288D1);
    case ItemCategory.secureNote:
      return const Color(0xFFF59E0B);
    case ItemCategory.password:
      return const Color(0xFFEF6C00);
    case ItemCategory.bankAccount:
      return const Color(0xFF2E7D32);
    case ItemCategory.license:
      return const Color(0xFF6A1B9A);
    case ItemCategory.passport:
      return const Color(0xFF1E88E5);
    case ItemCategory.computer:
      return const Color(0xFF1565C0);
    case ItemCategory.wifi:
      return const Color(0xFF00838F);
    case ItemCategory.misc:
      return const Color(0xFF00897B);
    case ItemCategory.passkey:
      return const Color(0xFF0284C7);
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.category,
    this.size = 42,
  });

  final ItemCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = colorForCategory(category);
    final isDark = AppTheme.isDark(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.18),
        ),
      ),
      child: Icon(
        iconForCategory(category),
        color: color,
        size: size * 0.50,
      ),
    );
  }
}

/// Branded avatar rendered for popular website login templates.
class LoginTemplateAvatar extends StatelessWidget {
  const LoginTemplateAvatar({
    super.key,
    required this.template,
    this.size = 42,
  });

  final LoginTemplate template;
  final double size;

  IconData? _iconFromKey(String? key) {
    return switch (key) {
      'apple' => Icons.apple_rounded,
      'play' => Icons.play_arrow_rounded,
      'game' => Icons.sports_esports_rounded,
      'cloud' => Icons.cloud_rounded,
      'code' => Icons.code_rounded,
      'music' => Icons.music_note_rounded,
      'mail' => Icons.mail_rounded,
      'ai' => Icons.auto_awesome_rounded,
      'chat' => Icons.forum_rounded,
      'send' => Icons.send_rounded,
      'tv' => Icons.live_tv_rounded,
      'box' => Icons.inventory_2_rounded,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bg = Color(template.brandColor);
    final fg = Color(template.foregroundColor);
    final iconData = _iconFromKey(template.iconKey);
    final label = template.badgeText ??
        (template.name.isNotEmpty ? template.name.characters.first : '?');

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: iconData != null
          ? Icon(iconData, color: fg, size: size * 0.56)
          : Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: label.length > 2
                    ? size * 0.30
                    : (label.length == 2 ? size * 0.36 : size * 0.46),
                height: 1,
              ),
            ),
    );
  }
}

/// Solid rounded-square avatar rendered for non-login preset templates.
class PresetTemplateAvatar extends StatelessWidget {
  const PresetTemplateAvatar({
    super.key,
    required this.template,
    this.size = 42,
  });

  final ItemPresetTemplate template;
  final double size;

  IconData? _iconFromKey(String? key) {
    return switch (key) {
      'umbrella' => Icons.beach_access_rounded,
      'pie_chart' => Icons.pie_chart_rounded,
      'wallet' => Icons.account_balance_wallet_rounded,
      'stock' => Icons.show_chart_rounded,
      'loan' => Icons.paid_rounded,
      'bank' => Icons.account_balance_rounded,
      'finance_other' => Icons.monetization_on_rounded,
      'outdoor' => Icons.explore_rounded,
      'disc' => Icons.album_rounded,
      'driver' => Icons.directions_car_rounded,
      'license_other' => Icons.badge_rounded,
      'flight' => Icons.flight_rounded,
      'passport' => Icons.public_rounded,
      'visa' => Icons.verified_rounded,
      'flight_takeoff' => Icons.flight_takeoff_rounded,
      'hotel' => Icons.hotel_rounded,
      'location' => Icons.place_rounded,
      'ftp' => Icons.folder_shared_rounded,
      'isp' => Icons.cloud_sync_rounded,
      'im' => Icons.sms_rounded,
      'database' => Icons.storage_rounded,
      'wifi' => Icons.wifi_rounded,
      'server' => Icons.dns_rounded,
      'mail' => Icons.mail_rounded,
      'hosting' => Icons.language_rounded,
      'desktop' => Icons.computer_rounded,
      'shield' => Icons.shield_rounded,
      'school' => Icons.school_rounded,
      'itic' => Icons.co_present_rounded,
      'membership' => Icons.card_membership_rounded,
      'library' => Icons.menu_book_rounded,
      'address' => Icons.contact_mail_rounded,
      'prescription' => Icons.local_hospital_rounded,
      'reward' => Icons.card_giftcard_rounded,
      'barcode' => Icons.qr_code_2_rounded,
      'smartphone' => Icons.smartphone_rounded,
      'misc_other' => Icons.extension_rounded,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bg = Color(template.brandColor);
    final fg = Color(template.foregroundColor);
    final iconData = _iconFromKey(template.iconKey);
    final label = template.badgeText ??
        (template.name.isNotEmpty ? template.name.characters.first : '?');

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: iconData != null
          ? Icon(iconData, color: fg, size: size * 0.56)
          : Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w800,
                fontSize: label.length > 2
                    ? size * 0.30
                    : (label.length == 2 ? size * 0.36 : size * 0.42),
                height: 1,
              ),
            ),
    );
  }
}

/// Resolves either a branded website template icon, a preset template icon, or the category icon.
class ItemAvatar extends StatelessWidget {
  const ItemAvatar({
    super.key,
    required this.item,
    this.size = 42,
  });

  final VaultItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tpl = LoginTemplates.byId(item.iconName);
    if (tpl != null) {
      return LoginTemplateAvatar(template: tpl, size: size);
    }
    final preset = ItemPresetTemplates.byId(item.iconName);
    if (preset != null) {
      return PresetTemplateAvatar(template: preset, size: size);
    }
    if (item.category == ItemCategory.login) {
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF0097A7),
          borderRadius: BorderRadius.circular(size * 0.24),
        ),
        child: Icon(
          Icons.language_rounded,
          color: Colors.white,
          size: size * 0.56,
        ),
      );
    }
    return CategoryAvatar(category: item.category, size: size);
  }
}

class PasswordStrengthMeter extends StatefulWidget {
  const PasswordStrengthMeter({
    super.key,
    required this.password,
  });

  final String password;

  @override
  State<PasswordStrengthMeter> createState() => _PasswordStrengthMeterState();
}

class _PasswordStrengthMeterState extends State<PasswordStrengthMeter> {
  PasswordStrengthReport? _report;

  @override
  void initState() {
    super.initState();
    _report = PasswordGenerator.evaluateStrength(widget.password);
  }

  @override
  void didUpdateWidget(covariant PasswordStrengthMeter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.password != widget.password) {
      _report = PasswordGenerator.evaluateStrength(widget.password);
    }
  }

  @override
  void dispose() {
    _report = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.vpTokens;
    final password = widget.password;
    final report = _report ??= PasswordGenerator.evaluateStrength(password);
    final score = report.level.score;
    final filledSegments = password.isEmpty ? 0 : (score + 1).clamp(1, 5);
    final color = switch (score) {
      0 => tokens.danger,
      1 => tokens.isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
      2 => tokens.warning,
      3 => tokens.isDark ? const Color(0xFFA3E635) : const Color(0xFF65A30D),
      _ => tokens.success,
    };
    final trackColor = tokens.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : tokens.borderSubtle;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(5, (idx) {
            final active = idx < filledSegments;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: idx == 4 ? 0 : 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  height: 5,
                  decoration: BoxDecoration(
                    color: active ? color : trackColor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              password.isEmpty
                  ? l10n.strengthEnterPassword
                  : l10n.strengthPrefix(report.level.localizedLabel(l10n)),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: password.isEmpty ? null : color,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
            ),
            if (password.isNotEmpty)
              Text(
                '${report.entropyBits.round()} bits',
                style: AppTheme.monoStyle(
                  context,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (password.isNotEmpty &&
            (report.warningCode != null || report.warning != null)) ...[
          const SizedBox(height: 4),
          Text(
            _localizedPasswordWarning(report, l10n),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.danger,
                  fontSize: 12,
                ),
          ),
        ],
      ],
    );
  }

  static String _localizedPasswordWarning(
    PasswordStrengthReport report,
    AppLocalizations l10n,
  ) {
    return switch (report.warningCode) {
      1 => l10n.pwdWarn1,
      2 => l10n.pwdWarn2,
      3 => l10n.pwdWarn3,
      4 => l10n.pwdWarn4,
      5 => l10n.pwdWarn5,
      6 => l10n.pwdWarn6,
      7 => l10n.pwdWarn7,
      8 => l10n.pwdWarn8,
      9 => l10n.pwdWarn9,
      10 => l10n.pwdWarn10,
      11 => l10n.pwdWarn11,
      12 => l10n.pwdWarn12,
      13 => l10n.pwdWarn13,
      14 => l10n.pwdWarn14,
      15 => l10n.pwdWarn15,
      16 => l10n.pwdWarn16,
      _ => report.warning ?? '',
    };
  }
}
