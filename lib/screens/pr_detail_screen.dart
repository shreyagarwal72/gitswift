import 'package:flutter/material.dart';
import '../services/github_service.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

class PrDetailScreen extends StatefulWidget {
  final GitHubService github;
  final String owner;
  final String repo;
  final int number;
  final String title;

  const PrDetailScreen({
    super.key,
    required this.github,
    required this.owner,
    required this.repo,
    required this.number,
    required this.title,
  });

  @override
  State<PrDetailScreen> createState() => _PrDetailScreenState();
}

class _PrDetailScreenState extends State<PrDetailScreen> {
  late Future<List<Map<String, dynamic>>> _filesFuture;
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    _filesFuture = widget.github.getPullRequestFiles(
      widget.owner,
      widget.repo,
      widget.number,
    );
  }

  Future<void> _mergePr() async {
    setState(() => _merging = true);
    try {
      await widget.github.mergePullRequest(
        widget.owner,
        widget.repo,
        widget.number,
      );
      if (mounted) {
        showGsToast(context, 'Pull Request merged!');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        showGsToast(context, friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = Gs.of(context);
    return GsScaffold(
      title: 'PR #${widget.number}',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, Gs.m),
            child: SizedBox(
              width: double.infinity,
              child: GsCard(child: Text(widget.title, style: g.heading)),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _filesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView(
                    padding: const EdgeInsets.symmetric(horizontal: Gs.l),
                    children: const [
                      GsSkeleton(height: 120),
                      SizedBox(height: 12),
                      GsSkeleton(height: 120),
                    ],
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(Gs.l),
                    child: GsState(friendlyError(snapshot.error)),
                  );
                }
                final files = snapshot.data ?? [];
                if (files.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(Gs.l),
                    child: GsState('No changed files'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gs.l, 0, Gs.l, 100),
                  itemCount: files.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final f = files[index];
                    final patch = (f['patch'] ?? '').toString();
                    return Container(
                      decoration: BoxDecoration(
                        color: g.surface,
                        borderRadius: BorderRadius.circular(Gs.radius),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(Gs.m),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    (f['filename'] ?? '').toString(),
                                    style: g.code
                                        .copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '+${f['additions'] ?? 0} -${f['deletions'] ?? 0}',
                                  style:
                                      g.code.copyWith(color: g.accentText),
                                ),
                              ],
                            ),
                          ),
                          if (patch.isNotEmpty)
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(
                                  Gs.m, 0, Gs.m, Gs.m),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: patch.split('\n').map((line) {
                                  final isAdd = line.startsWith('+');
                                  final isDel = line.startsWith('-');
                                  return Text(
                                    line,
                                    style: g.code.copyWith(
                                      fontSize: 11.5,
                                      color: isAdd
                                          ? const Color(0xFF22C55E)
                                          : isDel
                                              ? Gs.danger
                                              : g.muted,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(Gs.l, Gs.s, Gs.l, Gs.m),
        child: Row(
          children: [
            Expanded(
              child: GsButton(
                'Approve',
                primary: false,
                onTap: _merging
                    ? null
                    : () => runAction(
                          context,
                          () => widget.github.submitPrReview(
                            owner: widget.owner,
                            repo: widget.repo,
                            prNumber: widget.number,
                            event: 'APPROVE',
                          ),
                          success: 'Pull Request approved!',
                        ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GsButton(
                _merging ? 'Merging...' : 'Merge',
                onTap: _merging ? null : _mergePr,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
