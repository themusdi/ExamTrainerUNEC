import 'package:flutter/services.dart';

/// Loads the same bundled fonts as the app so golden images include
/// Azerbaijani glyphs, symbols and emoji instead of test-environment tofu.
Future<void> loadGoldenFonts() async {
  final text = FontLoader('NotoSans')
    ..addFont(rootBundle.load('assets/fonts/NotoSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
  await text.load();
  final symbols = FontLoader('NotoSansSymbols')
    ..addFont(rootBundle.load('assets/fonts/NotoSansSymbols-Regular.ttf'));
  await symbols.load();
  final symbols2 = FontLoader('NotoSansSymbols2')
    ..addFont(rootBundle.load('assets/fonts/NotoSansSymbols2-Regular.ttf'));
  await symbols2.load();
  final emoji = FontLoader('NotoEmoji')
    ..addFont(rootBundle.load('assets/fonts/NotoEmoji-Regular.ttf'));
  await emoji.load();
  final math = FontLoader('NotoSansMath')
    ..addFont(rootBundle.load('assets/fonts/NotoSansMath-Regular.ttf'));
  await math.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}
