import 'package:flutter/material.dart';
import '../../ui/components.dart';
import '../../ui/icons.dart';
import '../../ui/shell.dart';
import '../../ui/tokens.dart';
import '../../widgets/skeleton_card.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GsScaffold(
      title: 'Apps Library',
      body: GsRefresh(
        onRefresh: () async {},
        child: ListView(
          padding: const EdgeInsets.all(Gs.l),
          children: [
            GsSearchField(
              controller: _searchCtrl,
              hint: 'Search tracked apps...',
            ),
            const SizedBox(height: 24),
            const EmptyStateCard(
              glyph: GsGlyph.apps,
              message:
                  'No apps tracked yet. Install an APK from any GitHub release to track updates here.',
            ),
          ],
        ),
      ),
    );
  }
}
