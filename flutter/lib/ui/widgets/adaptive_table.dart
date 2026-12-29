import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_focus_ring.dart';

/// One column of an [AdaptiveTable].
class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cell,
    this.width,
    this.numeric = false,
    this.showOnCard = true,
  });

  final String label;
  final Widget Function(T row) cell;

  /// Fixed width in the wide table; ignored for cards.
  final double? width;
  final bool numeric;

  /// Whether the column appears in the narrow card layout. Action columns usually hide.
  final bool showOnCard;
}

/// Responsive table: real DataTable with horizontal scrolling on wide layouts, card list on
/// narrow layouts (RESPONSIVE_UI_SPEC.md sections 2.6, 2.7, 2.8).
///
/// * Wide (`width >= cardBreakpoint`): [DataTable] inside a horizontal [Scrollbar] and scroll
///   view, so all columns stay reachable (fixes audit U-4).
/// * Narrow: each row is a focusable card; `cardBuilder` can customise the content, otherwise
///   columns with [AppTableColumn.showOnCard] are rendered as label/value pairs.
/// * Selection is exposed through [selectedKeys] and [onSelect]; [onOpen] is used for card taps
///   when no selection callback is given.
class AdaptiveTable<T> extends StatefulWidget {
  const AdaptiveTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.rowKey,
    this.selectedKeys = const <Object?>{},
    this.onSelect,
    this.onOpen,
    this.cardBuilder,
    this.cardBreakpoint = 700,
    this.emptyText = 'No data yet',
    this.minTableWidth,
    this.shrinkWrap = true,
  });

  final List<AppTableColumn<T>> columns;
  final List<T> rows;
  final Object? Function(T row) rowKey;
  final Set<Object?> selectedKeys;
  final ValueChanged<T>? onSelect;
  final ValueChanged<T>? onOpen;
  final Widget Function(BuildContext context, T row, bool selected)?
  cardBuilder;
  final double cardBreakpoint;
  final String emptyText;
  final double? minTableWidth;

  /// Kept true for embedding inside a vertical scroll view (screens own the vertical scrolling).
  final bool shrinkWrap;

  @override
  State<AdaptiveTable<T>> createState() => _AdaptiveTableState<T>();
}

class _AdaptiveTableState<T> extends State<AdaptiveTable<T>> {
  final ScrollController _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            widget.emptyText,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.colors.muted),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (width >= widget.cardBreakpoint) {
          return _buildWide(context, width);
        }
        return _buildCards(context);
      },
    );
  }

  Widget _buildWide(BuildContext context, double available) {
    final colors = context.colors;
    final table = DataTable(
      headingRowColor: WidgetStatePropertyAll(colors.bg),
      headingTextStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: colors.muted),
      dataTextStyle: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: colors.text),
      horizontalMargin: 12,
      columnSpacing: 24,
      showCheckboxColumn: false,
      columns: [
        for (final column in widget.columns)
          DataColumn(
            numeric: column.numeric,
            label: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: column.width ?? double.infinity,
              ),
              child: Text(column.label, softWrap: true),
            ),
          ),
      ],
      rows: [for (final row in widget.rows) _dataRow(row, colors)],
    );
    final content = ConstrainedBox(
      constraints: BoxConstraints(minWidth: available, minHeight: 0),
      child: table,
    );
    return Scrollbar(
      controller: _horizontal,
      thumbVisibility: false,
      child: SingleChildScrollView(
        controller: _horizontal,
        scrollDirection: Axis.horizontal,
        child: widget.minTableWidth != null
            ? ConstrainedBox(
                constraints: BoxConstraints(minWidth: widget.minTableWidth!),
                child: content,
              )
            : content,
      ),
    );
  }

  DataRow _dataRow(T row, AppColors colors) {
    final key = widget.rowKey(row);
    final selected = widget.selectedKeys.contains(key);
    final callback = widget.onSelect ?? widget.onOpen;
    return DataRow(
      key: ValueKey<Object?>(key),
      selected: selected,
      color: selected
          ? WidgetStatePropertyAll(colors.sel)
          : WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.hovered)) return colors.hover;
              return null;
            }),
      onSelectChanged: callback == null ? null : (value) => callback(row),
      cells: [
        for (final column in widget.columns)
          DataCell(
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: column.width ?? double.infinity,
              ),
              child: column.cell(row),
            ),
          ),
      ],
    );
  }

  Widget _buildCards(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _buildCard(context, colors, theme, widget.rows[i]),
        ],
      ],
    );
  }

  Widget _buildCard(
    BuildContext context,
    AppColors colors,
    ThemeData theme,
    T row,
  ) {
    final key = widget.rowKey(row);
    final selected = widget.selectedKeys.contains(key);
    final callback = widget.onSelect ?? widget.onOpen;
    final content = widget.cardBuilder != null
        ? widget.cardBuilder!(context, row, selected)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final column in widget.columns.where((c) => c.showOnCard))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.start,
                    children: [
                      Text(
                        column.label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.muted,
                        ),
                      ),
                      DefaultTextStyle.merge(
                        style: theme.textTheme.bodyMedium,
                        child: column.cell(row),
                      ),
                    ],
                  ),
                ),
            ],
          );
    return AppFocusSurface(
      onTap: callback == null ? null : () => callback(row),
      selected: selected,
      color: colors.card,
      borderColor: colors.border,
      borderRadius: 10,
      padding: const EdgeInsets.all(12),
      semanticsLabel: 'Row ${widget.rows.indexOf(row) + 1}',
      child: content,
    );
  }
}
