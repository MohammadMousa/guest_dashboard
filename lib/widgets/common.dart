import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../utils/error_text.dart';

/// Loads data, and shows progress or an error with a retry button until it arrives.
/// Call [LoaderState.reload] through a GlobalKey after a change.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// False when the content sits inside a scrolling page and must take its natural height.
  final bool fill;

  const Loader({
    super.key,
    required this.load,
    required this.builder,
    this.fill = true,
  });

  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  /// Only the newest request may update the screen, however late older ones answer.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.load();
      if (mounted && request == _request) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorText(l, _error!)),
            const SizedBox(height: 12),
            FilledButton(onPressed: reload, child: Text(l.retry)),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const Center(child: CircularProgressIndicator());
    final content = widget.builder(context, data);
    return Column(
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: widget.fill
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 4,
          child: _loading ? const LinearProgressIndicator() : null,
        ),
        if (widget.fill) Expanded(child: content) else content,
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}

/// A table that fills the width and scrolls both ways when it does not fit.
class ScrollingTable extends StatefulWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;

  /// Set for rows that hold more than one line.
  final double? rowHeight;
  const ScrollingTable({
    super.key,
    required this.columns,
    required this.rows,
    this.rowHeight,
  });

  @override
  State<ScrollingTable> createState() => _ScrollingTableState();
}

class _ScrollingTableState extends State<ScrollingTable> {
  final _sideways = ScrollController();

  @override
  void dispose() {
    _sideways.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      // Always shown when there is more to the side: a cut-off amount can read as a smaller one.
      child: Scrollbar(
        controller: _sideways,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _sideways,
          scrollDirection: Axis.horizontal,
          // Room for the scrollbar below the last row.
          padding: const EdgeInsets.only(bottom: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              dataRowMinHeight: widget.rowHeight,
              dataRowMaxHeight: widget.rowHeight,
              // Tighter on tablets, so more columns are visible without scrolling sideways.
              columnSpacing: box.maxWidth < 900 ? 16 : 28,
              horizontalMargin: box.maxWidth < 900 ? 12 : 24,
              columns: widget.columns,
              rows: widget.rows,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A dialog with a form. It stays open and shows the reason if saving fails.
class FormDialog extends StatefulWidget {
  final String title;
  final List<Widget> Function(BuildContext context) fields;
  final Future<void> Function() onSave;

  /// Override the button texts, for example when the action itself is a cancellation.
  final String? saveLabel;
  final String? dismissLabel;

  /// What the dialog returns after a successful save; true if not given.
  final Object Function()? result;

  /// False while there is nothing yet to confirm.
  final bool canSave;

  /// Asked after the form is valid; returning false cancels the save.
  final Future<bool> Function()? beforeSave;

  const FormDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.onSave,
    this.beforeSave,
    this.saveLabel,
    this.dismissLabel,
    this.result,
    this.canSave = true,
  });

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  Object? _error;

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.beforeSave != null && !await widget.beforeSave!()) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      await widget.onSave();
      if (mounted) Navigator.pop(context, widget.result?.call() ?? true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                for (final field in widget.fields(context))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: field,
                  ),
                if (_error != null)
                  Text(
                    errorText(l, _error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(widget.dismissLabel ?? l.cancel),
        ),
        FilledButton(
          onPressed: _busy || !widget.canSave ? null : _save,
          child: Text(widget.saveLabel ?? l.save),
        ),
      ],
    );
  }
}

Future<bool> confirm(BuildContext context, String message) async {
  final l = AppLocalizations.of(context);
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: SizedBox(width: 360, child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.confirm),
        ),
      ],
    ),
  );
  return answer ?? false;
}

void showMessage(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));

class Pager extends StatelessWidget {
  final int page;
  final int size;
  final int shown;
  final int total;
  final ValueChanged<int> onPage;
  const Pager({
    super.key,
    required this.page,
    required this.size,
    required this.shown,
    required this.total,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            l.pageInfo(
              (page * size + 1).clamp(0, total),
              page * size + shown,
              total,
            ),
          ),
          IconButton(
            tooltip: l.previousPage,
            icon: const Icon(Icons.chevron_left),
            onPressed: page > 0 ? () => onPage(page - 1) : null,
          ),
          IconButton(
            tooltip: l.nextPage,
            icon: const Icon(Icons.chevron_right),
            onPressed: (page + 1) * size < total
                ? () => onPage(page + 1)
                : null,
          ),
        ],
      ),
    );
  }
}
