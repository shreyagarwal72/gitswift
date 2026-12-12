import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'components.dart';
import 'tokens.dart';

/// Unified obsidian rounded header (#121212, 28px bottom radius)
/// with consistent height and spacing across all main screens.
class GsHeader extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? bottom;
  final double titleSize;

  const GsHeader({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.bottom,
    this.titleSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Gs.of(context).dark;
    final header = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        leading == null ? 20 : 10,
        MediaQuery.of(context).padding.top + 16,
        trailing == null ? 20 : 10,
        20,
      ),
      decoration: BoxDecoration(
        color: dark ? Gs.obsidianSurface : Gs.obsidian,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF9CA3AF),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 14),
            bottom!,
          ],
        ],
      ),
    );
    // Dark theme inside, so icons, search fields and segments stay legible
    // on the obsidian surface; light status bar icons to match.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(data: AppTheme.darkTheme, child: header),
    );
  }
}

