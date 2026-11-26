import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models.dart';
import '../../state/auth_state.dart';
import '../../widgets/common.dart';

class RoomTypesDialog extends StatefulWidget {
  const RoomTypesDialog({super.key});

  @override
  State<RoomTypesDialog> createState() => _RoomTypesDialogState();
}

class _RoomTypesDialogState extends State<RoomTypesDialog> {
  final _loader = GlobalKey<LoaderState<List<RoomType>>>();

  Future<void> _openForm([RoomType? type]) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RoomTypeForm(type: type),
    );
    _loader.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    return AlertDialog(
      title: Text(l.roomTypes),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Loader<List<RoomType>>(
          key: _loader,
          load: () async => (await context.read<AuthState>().api.getList(
            '/api/room-types',
          )).map(RoomType.fromJson).toList(),
          builder: (context, types) => types.isEmpty
              ? EmptyState(
                  icon: Icons.category_outlined,
                  message: l.noRoomTypes,
                )
              : ListView(
                  children: [
                    for (final t in types)
                      ListTile(
                        title: Text(localName(language, t.nameEn, t.nameAr)),
                        subtitle: Text(t.active ? l.active : l.inactive),
                        trailing: IconButton(
                          tooltip: l.editRoomType,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _openForm(t),
                        ),
                      ),
                  ],
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.close),
        ),
        FilledButton(onPressed: () => _openForm(), child: Text(l.addRoomType)),
      ],
    );
  }
}

class _RoomTypeForm extends StatefulWidget {
  final RoomType? type;
  const _RoomTypeForm({this.type});

  @override
  State<_RoomTypeForm> createState() => _RoomTypeFormState();
}

class _RoomTypeFormState extends State<_RoomTypeForm> {
  late final _en = TextEditingController(text: widget.type?.nameEn);
  late final _ar = TextEditingController(text: widget.type?.nameAr);
  late bool _active = widget.type?.active ?? true;

  @override
  void dispose() {
    _en.dispose();
    _ar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FormDialog(
      title: widget.type == null ? l.addRoomType : l.editRoomType,
      onSave: () {
        final api = context.read<AuthState>().api;
        final body = {'nameEn': _en.text.trim(), 'nameAr': _ar.text.trim()};
        return widget.type == null
            ? api.post('/api/room-types', body)
            : api.put('/api/room-types/${widget.type!.id}', {
                ...body,
                'active': _active,
                'version': widget.type!.version,
              });
      },
      fields: (_) => [
        TextFormField(
          key: const Key('typeNameEn'),
          controller: _en,
          textDirection: TextDirection.ltr,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: l.nameEnglish,
            counterText: '',
          ),
          validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
        ),
        TextFormField(
          controller: _ar,
          textDirection: TextDirection.rtl,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: l.optional(l.nameArabic),
            counterText: '',
          ),
        ),
        if (widget.type != null)
          SwitchListTile(
            title: Text(l.active),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
      ],
    );
  }
}
