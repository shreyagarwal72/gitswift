import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Phase 0: docs/WIRING.md exists and lists all core screens', () {
    final wiring = File('docs/WIRING.md').readAsStringSync();
    for (final screen in [
      'HomeScreen',
      'ExploreScreen',
      'NotificationsScreen',
      'ProfileScreen',
      'RepoDetailScreen',
      'CodeViewerScreen',
      'PrDetailScreen',
      'ActionsScreen',
      'GistsScreen',
    ]) {
      expect(wiring, contains(screen));
    }
  });
}
