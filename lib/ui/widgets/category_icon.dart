import 'package:flutter/material.dart';

import '../../core/models/login_templates.dart';
import '../../core/models/vault_models.dart';
import '../../core/security/password_generator.dart';
import '../../l10n/l10n.dart';

IconData iconForCategory(ItemCategory category) {
  switch (category) {
    case ItemCategory.login:
      return Icons.language_rounded;
    case ItemCategory.creditCard:
      return Icons.credit_card_rounded;
    case ItemCategory.identity:
      return Icons.badge_rounded;
    case ItemCategory.secureNote:
      return Icons.description_rounded;
    case ItemCategory.password:
      return Icons.key_rounded;
    case ItemCategory.bankAccount:
      return Icons.payments_rounded;
    case ItemCategory.license:
      return Icons.card_membership_rounded;
    case ItemCategory.passport:
      return Icons.flight_rounded;
    case ItemCategory.computer:
      return Icons.computer_rounded;
    case ItemCategory.wifi:
      return Icons.wifi_rounded;
    case ItemCategory.misc:
      return Icons.extension_rounded;
    case ItemCategory.passkey:
      return Icons.manage_accounts_rounded;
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        iconForCategory(category),
        color: color,
        size: size * 0.54,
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

/// Resolves either a branded website template icon or the category icon.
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

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({
    super.key,
    required this.password,
  });

  final String password;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = PasswordGenerator.evaluateStrength(password);
    final score = report.level.score;
    final progress = (score + 1) / 5.0;
    final color = switch (score) {
      0 => Colors.red,
      1 => Colors.orange,
      2 => Colors.amber.shade700,
      3 => Colors.lightGreen.shade700,
      _ => Colors.green,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: password.isEmpty ? 0 : progress,
            minHeight: 6,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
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
                  ),
            ),
            if (password.isNotEmpty)
              Text(
                '${report.entropyBits.round()} bits',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        if (password.isNotEmpty && report.warning != null) ...[
          const SizedBox(height: 4),
          Text(
            report.warning!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
          ),
        ],
      ],
    );
  }
}
