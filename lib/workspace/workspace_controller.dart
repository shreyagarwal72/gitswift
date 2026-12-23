import 'package:flutter/foundation.dart';
import 'workspace_tab.dart';

/// Holds state for GitSwift's multi-tab native GitHub web-style workspace,
/// including history, bookmarks, desktop density, fullscreen mode, and the
/// optional toggleable WebView preference (OFF by default).
class WorkspaceController extends ChangeNotifier {
  final List<WorkspaceTab> _tabs = [];
  final List<WorkspaceTab> _history = [];
  final List<WorkspaceTab> _bookmarks = [];

  int _activeIndex = 0;
  bool _desktopDensity = false;
  bool _fullscreen = false;
  bool _webViewEnabled = false;

  List<WorkspaceTab> get tabs => List.unmodifiable(_tabs);
  List<WorkspaceTab> get history => List.unmodifiable(_history);
  List<WorkspaceTab> get bookmarks => List.unmodifiable(_bookmarks);

  int get activeIndex => _activeIndex;
  bool get desktopDensity => _desktopDensity;
  bool get fullscreen => _fullscreen;
  bool get webViewEnabled => _webViewEnabled;

  WorkspaceTab? get activeTab =>
      _tabs.isEmpty ? null : _tabs[_activeIndex.clamp(0, _tabs.length - 1)];

  void openTab(WorkspaceTab tab, {bool makeActive = true}) {
    final existing = _tabs.indexWhere((t) => t.id == tab.id);
    if (existing >= 0) {
      _tabs[existing] = tab;
      if (makeActive) _activeIndex = existing;
    } else {
      _tabs.add(tab);
      if (makeActive) _activeIndex = _tabs.length - 1;
    }
    _history.removeWhere((h) => h.id == tab.id);
    _history.insert(0, tab);
    if (_history.length > 50) _history.removeLast();
    notifyListeners();
  }

  void selectTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _activeIndex = index;
    notifyListeners();
  }

  void closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    _tabs.removeAt(index);
    if (_activeIndex >= _tabs.length) {
      _activeIndex = _tabs.isEmpty ? 0 : _tabs.length - 1;
    }
    notifyListeners();
  }

  void toggleBookmark(WorkspaceTab tab) {
    final idx = _bookmarks.indexWhere((b) => b.id == tab.id);
    if (idx >= 0) {
      _bookmarks.removeAt(idx);
    } else {
      _bookmarks.insert(0, tab);
    }
    notifyListeners();
  }

  bool isBookmarked(WorkspaceTab tab) =>
      _bookmarks.any((b) => b.id == tab.id);

  void setDesktopDensity(bool value) {
    if (_desktopDensity == value) return;
    _desktopDensity = value;
    notifyListeners();
  }

  void toggleFullscreen() {
    _fullscreen = !_fullscreen;
    notifyListeners();
  }

  void setWebViewEnabled(bool value) {
    if (_webViewEnabled == value) return;
    _webViewEnabled = value;
    notifyListeners();
  }
}
