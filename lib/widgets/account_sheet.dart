import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';

/// Lists the signed-in accounts: tap to switch, or remove one, or add one.
Future<void> showAccountSheet(
  BuildContext context, {
  required ValueChanged<AuthAccount> onSwitch,
  required VoidCallback onAdd,
  required Future<void> Function(AuthAccount) onRemove,
}) async {
  final auth = AuthService();
  final accounts = await auth.getAccounts();
  final active = (await auth.activeAccount())?.id;
  if (!context.mounted) return;
  await showGsSheet<void>(
    context,
    Builder(
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheet).size.height * 0.6),
        child: SingleChildScrollView(
          child: GsGroup(children: [
            for (final a in accounts)
              Row(children: [
                const SizedBox(width: Gs.m),
                _Avatar(a),
                Expanded(
                  child: GsRow(
                    title: a.label,
                    subtitle: a.id == active ? 'Active' : null,
                    onTap: () {
                      Navigator.pop(sheet);
                      if (a.id != active) onSwitch(a);
                    },
                  ),
                ),
                GsIconButton(
                  GsGlyph.trash,
                  label: 'Remove ${a.label}',
                  color: Gs.danger,
                  onTap: () async {
                    Navigator.pop(sheet);
                    final sure = await gsConfirm(
                      context,
                      'Remove ${a.label}?',
                      message: 'Its token, saved pages and unsent changes '
                          'are deleted from this device.',
                      confirm: 'Remove',
                    );
                    if (sure) await onRemove(a);
                  },
                ),
              ]),
            GsRow(
              glyph: GsGlyph.userAdd,
              title: 'Add account',
              onTap: () {
                Navigator.pop(sheet);
                onAdd();
              },
            ),
          ]),
        ),
      ),
    ),
    title: 'Accounts',
  );
}

class _Avatar extends StatelessWidget {
  final AuthAccount account;
  const _Avatar(this.account);

  @override
  Widget build(BuildContext context) {
    final letter = Center(
      child: Text(
        account.username.isEmpty ? '?' : account.username[0].toUpperCase(),
        style: const TextStyle(
            color: Gs.onAccent, fontWeight: FontWeight.bold),
      ),
    );
    return ClipOval(
      child: Container(
        width: 36,
        height: 36,
        color: Gs.accent,
        child: account.avatarUrl.isEmpty
            ? letter
            : Image.network(account.avatarUrl,
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter),
      ),
    );
  }
}
