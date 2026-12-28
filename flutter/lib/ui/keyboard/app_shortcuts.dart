/// Keyboard/focus helpers shared by the shell and later screens.
///
/// Global shortcuts mirror `ui/app.py::_key`: F1 (help), F2 (theme), F11 (fullscreen),
/// Ctrl/Cmd + and -. Screen shortcuts (exam, overview, dialogs) are added by their widgets.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// True when the primary focus is inside a text field.
///
/// Character shortcuts (A-H, 1-8, M, S, X, N, O, Enter on Setup, ...) must be ignored while
/// the user types in a range field, note editor or search field (audit U-11).
bool isEditingText() {
  final focus = FocusManager.instance.primaryFocus;
  final context = focus?.context;
  if (context == null) return false;
  var editing = false;
  context.visitAncestorElements((element) {
    if (element.widget is EditableText) {
      editing = true;
      return false;
    }
    return true;
  });
  return editing;
}

/// Runs [action] only when no text field has focus.
bool runUnlessEditingText(VoidCallback action) {
  if (isEditingText()) return false;
  action();
  return true;
}

/// Global app shortcuts with Ctrl and macOS Cmd variants.
Map<ShortcutActivator, VoidCallback> buildGlobalShortcuts({
  required VoidCallback onHelp,
  required VoidCallback onToggleTheme,
  required VoidCallback onToggleFullscreen,
  required VoidCallback onFontIncrease,
  required VoidCallback onFontDecrease,
}) {
  return <ShortcutActivator, VoidCallback>{
    const SingleActivator(LogicalKeyboardKey.f1): onHelp,
    const SingleActivator(LogicalKeyboardKey.f2): onToggleTheme,
    const SingleActivator(LogicalKeyboardKey.f11): onToggleFullscreen,
    // Ctrl-based shortcuts on every platform, plus Cmd on macOS (audit PC-5).
    const SingleActivator(LogicalKeyboardKey.equal, control: true):
        onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.add, control: true):
        onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true):
        onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.minus, control: true):
        onFontDecrease,
    const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true):
        onFontDecrease,
    const SingleActivator(LogicalKeyboardKey.equal, meta: true): onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.add, meta: true): onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.numpadAdd, meta: true):
        onFontIncrease,
    const SingleActivator(LogicalKeyboardKey.minus, meta: true): onFontDecrease,
    const SingleActivator(LogicalKeyboardKey.numpadSubtract, meta: true):
        onFontDecrease,
  };
}

/// Wraps the app with the global shortcut table.
class AppGlobalShortcuts extends StatelessWidget {
  const AppGlobalShortcuts({
    super.key,
    required this.onHelp,
    required this.onToggleTheme,
    required this.onToggleFullscreen,
    required this.onFontIncrease,
    required this.onFontDecrease,
    required this.child,
  });

  final VoidCallback onHelp;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onFontIncrease;
  final VoidCallback onFontDecrease;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: buildGlobalShortcuts(
        onHelp: onHelp,
        onToggleTheme: onToggleTheme,
        onToggleFullscreen: onToggleFullscreen,
        onFontIncrease: onFontIncrease,
        onFontDecrease: onFontDecrease,
      ),
      child: child,
    );
  }
}
