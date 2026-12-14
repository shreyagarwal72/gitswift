import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/controls.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../utils/token_scopes.dart';
import '../widgets/common.dart';

/// Remaining API calls, token scopes and a fine-grained token helper.
class TokenScreen extends StatefulWidget {
  final GitHubService github;

  /// Opens sign-in with these extra permissions switched on.
  final void Function(Set<String> extras) onGrant;

  const TokenScreen(
      {super.key, required this.github, required this.onGrant});

  @override
  State<TokenScreen> createState() => _TokenScreenState();
}

class _TokenScreenState extends State<TokenScreen> {
  late Future<({Map<String, dynamic> limits, String? scopes})> _future =
      widget.github.getRateLimit();

  /// Extras ticked here that the token does not have yet.
  final _wanted = <String>{};

  /// Browser sign-in exists only for github.com builds with a client id.
  bool get _canGrant =>
      AuthService.clientId.isNotEmpty &&
      widget.github.apiBase == GitHubService.defaultApi;

  List<Widget> _extraPermissions(String? scopes) {
    final have = AuthService.grantedExtras(scopes);
    // No scope list means a fine-grained or app token; it cannot be upgraded.
    if (!_canGrant || (scopes ?? '').isEmpty) return const [];
    return [
      GsGroup(label: 'Extra permissions', children: [
        for (final name in AuthService.extraScopes.keys)
          if (have.contains(name))
            GsRow(title: name, subtitle: 'Allowed')
          else
            GsToggleRow(
              title: name,
              value: _wanted.contains(name),
              onChanged: (on) => setState(
                  () => on ? _wanted.add(name) : _wanted.remove(name)),
            ),
      ]),
      if (_wanted.isNotEmpty) ...[
        const SizedBox(height: Gs.s),
        // The ones already allowed are asked for again so they are kept.
        GsButton('Allow with GitHub',
            onTap: () => widget.onGrant({...have, ..._wanted})),
      ],
      const SizedBox(height: Gs.l),
    ];
  }

  Future<void> _open(String path) async {
    final url = Uri.parse('${webBaseOf(widget.github.apiBase)}$path');
    var ok = false;
    try {
      ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      showGsToast(context, 'Could not open the browser.', error: true);
    }
  }

  String _limit(Map<String, dynamic> v) {
    final reset = DateTime.fromMillisecondsSinceEpoch(
        (v['reset'] as num).toInt() * 1000);
    final local = reset.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${v['remaining']} of ${v['limit']} left, resets $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'API and token',
      body: FutureBuilder(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: GsSpinner(size: 32));
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(Gs.l),
              child: GsState(friendlyError(snapshot.error),
                  onRetry: () => setState(
                      () => _future = widget.github.getRateLimit())),
            );
          }
          final data = snapshot.data!;
          final missing = missingScopes(data.scopes);
          return ListView(
            padding: const EdgeInsets.all(Gs.l),
            children: [
              GsGroup(label: 'Rate limit', children: [
                for (final name in ['core', 'search', 'graphql'])
                  if (data.limits[name] != null)
                    GsRow(
                        title: name,
                        subtitle: _limit(Map<String, dynamic>.from(
                            data.limits[name] as Map))),
              ]),
              const SizedBox(height: Gs.l),
              GsGroup(label: 'Authorized apps', children: [
                GsRow(
                  title: 'Review or revoke OAuth apps',
                  subtitle: 'GitHub only allows this on its website',
                  onTap: () => _open('/settings/applications'),
                ),
              ]),
              const SizedBox(height: Gs.l),
              GsGroup(label: 'Token scopes', children: [
                GsRow(
                    title: 'Granted to this token',
                    subtitle: (data.scopes ?? '').isEmpty
                        ? 'Not reported'
                        : data.scopes!),
                if (missing == null)
                  const GsRow(
                      title: 'Unknown',
                      subtitle: 'This token type does not report scopes.')
                else if (missing.isEmpty)
                  const GsRow(title: 'All needed scopes are granted')
                else
                  GsRow(
                    title: 'Missing: ${missing.join(', ')}',
                    subtitle: 'Tap to edit your token on GitHub',
                    onTap: () => _open('/settings/tokens'),
                  ),
              ]),
              const SizedBox(height: Gs.l),
              ..._extraPermissions(data.scopes),
              GsGroup(label: 'Fine-grained token', children: [
                const GsRow(
                    title: '1. Pick repositories',
                    subtitle: 'Choose only the ones you need.'),
                const GsRow(
                    title: '2. Check permissions',
                    subtitle: 'Contents, Issues, Pull requests, Actions, '
                        'Workflows: write. Gists and Starring are optional.'),
                const GsRow(
                    title: '3. Know the limits',
                    subtitle: 'Notifications need a classic token.'),
                GsRow(
                  title: 'Create token on GitHub',
                  subtitle: 'Then add it in Profile, Add account',
                  onTap: () => _open('/settings/personal-access-tokens/new'
                      '?name=GitSwift&contents=write&issues=write'
                      '&pull_requests=write&actions=write&workflows=write'),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}
