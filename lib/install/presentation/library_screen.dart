import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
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
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        title: const Text(
          'Apps Library',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: () async {},
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderCol(context)),
              ),
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  icon: Icon(Icons.search_rounded),
                  hintText: 'Search tracked apps...',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const EmptyStateCard(
              icon: Icons.apps_rounded,
              message:
                  'No apps tracked yet. Install an APK from any GitHub release to track updates here.',
            ),
          ],
        ),
      ),
    );
  }
}
