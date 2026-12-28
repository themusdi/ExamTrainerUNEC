import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// UI model for one question block (text or cropped picture).
///
/// The PDF layer returns `BankBlock`/`PdfBitmap`; screens map those to these UI-neutral models
/// so the UI package does not import the PDF layer (FLUTTER_MIGRATION_PLAN.md 1.1).
sealed class QuestionBlock {
  const QuestionBlock();
}

/// One text paragraph of a question stem or option.
final class QuestionTextBlock extends QuestionBlock {
  const QuestionTextBlock(this.text);

  final String text;
}

/// One cropped picture/formula block with RGBA pixels.
final class QuestionImageBlock extends QuestionBlock {
  const QuestionImageBlock({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

/// One answer variant as presented in the viewer or exam screen.
class QuestionOptionData {
  const QuestionOptionData({required this.correct, required this.blocks});

  final bool correct;
  final List<QuestionBlock> blocks;
}

/// All display data of one question for the question viewer dialog.
class QuestionViewerData {
  const QuestionViewerData({
    required this.num,
    required this.stem,
    required this.options,
    this.favorite = false,
    this.difficult = false,
    this.note = '',
  });

  final int num;
  final List<QuestionBlock> stem;
  final List<QuestionOptionData> options;
  final bool favorite;
  final bool difficult;
  final String note;
}

/// Text and picture blocks of a question stem or option, mirroring `ui/widgets.py::add_blocks`.
///
/// * Text wraps to the available width; there is no fixed wrap constant.
/// * Pictures use the Python display scale 0.75 and shrink to fit the width. Crops are 2x PDF
///   points, so they show at about 1.5x on screen.
/// * Long words break (`softWrap`), so nothing overflows on a narrow phone.
class QuestionBlocks extends StatelessWidget {
  const QuestionBlocks({
    super.key,
    required this.blocks,
    this.maxWidth,
    this.textStyle,
    this.spacing = 4,
  });

  final List<QuestionBlock> blocks;

  /// Optional known wrap width. When null, the layout constraints are used.
  final double? maxWidth;
  final TextStyle? textStyle;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final style =
        textStyle ??
        theme.textTheme.bodyMedium?.copyWith(color: context.colors.text);
    return LayoutBuilder(
      builder: (context, constraints) {
        final available =
            maxWidth ??
            (constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width);
        final wrap = available.isFinite && available > 0 ? available : 600.0;
        final children = <Widget>[];
        for (var i = 0; i < blocks.length; i++) {
          if (i > 0) children.add(SizedBox(height: spacing));
          final block = blocks[i];
          switch (block) {
            case QuestionTextBlock(:final text):
              children.add(
                Text(
                  text,
                  softWrap: true,
                  style: style,
                  textAlign: TextAlign.start,
                ),
              );
            case QuestionImageBlock():
              children.add(
                _QuestionImageBlockView(block: block, maxWidth: wrap),
              );
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: children,
        );
      },
    );
  }
}

class _QuestionImageBlockView extends StatefulWidget {
  const _QuestionImageBlockView({required this.block, required this.maxWidth});

  final QuestionImageBlock block;
  final double maxWidth;

  @override
  State<_QuestionImageBlockView> createState() =>
      _QuestionImageBlockViewState();
}

class _QuestionImageBlockViewState extends State<_QuestionImageBlockView> {
  ui.Image? _image;
  bool _failed = false;
  Object? _decodedFor;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(covariant _QuestionImageBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.block, widget.block)) {
      _decodedFor = null;
      _image?.dispose();
      _image = null;
      _failed = false;
      _decode();
    }
  }

  void _decode() {
    final block = widget.block;
    if (block.width <= 0 || block.height <= 0 || block.rgba.isEmpty) {
      _failed = true;
      return;
    }
    final marker = Object();
    _decodedFor = marker;
    ui.decodeImageFromPixels(
      block.rgba,
      block.width,
      block.height,
      ui.PixelFormat.rgba8888,
      (image) {
        if (!mounted || _decodedFor != marker) {
          image.dispose();
          return;
        }
        setState(() => _image = image);
      },
    );
  }

  @override
  void dispose() {
    _decodedFor = null;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    var scale = 0.75;
    if (block.width * scale > widget.maxWidth && block.width > 0) {
      scale = widget.maxWidth / block.width;
    }
    final width = (block.width * scale).floor().clamp(1, 100000).toDouble();
    final height = (block.height * scale).floor().clamp(1, 100000).toDouble();
    final image = _image;
    if (_failed) {
      return Text(
        '[picture not available]',
        style: TextStyle(color: context.colors.muted),
      );
    }
    if (image == null) {
      return Semantics(
        image: true,
        label: 'Question picture',
        child: SizedBox(
          width: width,
          height: height,
          child: ColoredBox(color: context.colors.bg),
        ),
      );
    }
    return Semantics(
      image: true,
      label: 'Question picture',
      child: RawImage(
        image: image,
        width: width,
        height: height,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
