import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import 'task_controller.dart';
import 'task_errors.dart';

class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({this.existing, super.key});

  final Task? existing;

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  late final TextEditingController _title =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.existing?.note ?? '');
  late String _date = widget.existing?.scheduledDate ?? _todayAsDate();
  late String _time = widget.existing?.scheduledTime ?? '';
  int? _customerId;
  int? _assigneeId;
  int _customerLastPage = 1;
  int _memberLastPage = 1;
  String? _customerLabel;
  String? _assigneeLabel;
  List<Customer> _customers = <Customer>[];
  List<Member> _members = <Member>[];
  Object? _customersError;
  Object? _membersError;
  Object? _submitError;
  String? _titleError;
  String? _dateError;
  String? _timeError;
  String? _customerError;
  String? _assigneeError;
  bool _pickersLoading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final Task? task = widget.existing;
    _customerId = task?.customer?.id;
    _assigneeId = task?.assignedTo?.id;
    _customerLabel = task?.customer?.name;
    _assigneeLabel = task?.assignedTo?.name;
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(_loadPickers()));
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadPickers() async {
    final TaskRepository repository = ref.read(taskRepositoryProvider);
    try {
      final result = await repository.customersForPicker();
      if (mounted) {
        setState(() {
          _customers = result.$1;
          _customerLastPage = result.$2;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _customersError = error);
    }
    try {
      final result = await repository.membersForPicker();
      if (mounted) {
        setState(() {
          _members = result.$1;
          _memberLastPage = result.$2;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _membersError = error);
    }
    if (mounted) setState(() => _pickersLoading = false);
  }

  Future<void> _chooseDate() async {
    final DateTime now = DateTime.now();
    final DateTime initial = DateTime.tryParse(_date) ?? now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
      _dateError = null;
    });
  }

  Future<void> _chooseTime() async {
    final List<String> parts = _time.split(':');
    final TimeOfDay initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 9,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 9, minute: 0);
    final TimeOfDay? picked =
        await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      _time = '${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')}';
      _timeError = null;
    });
  }

  Future<void> _selectCustomer() async {
    if (_customersError != null) return;
    final _PickerChoice<Customer>? result =
        await showModalBottomSheet<_PickerChoice<Customer>>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _PickerSheet<Customer>(
        title: 'Müşteri seçin',
        options: _customers,
        label: (Customer item) => item.name,
        selected: _customerId,
        id: (Customer item) => item.id,
        optionalLabel: 'Müşterisiz görev',
        hasMore: _customers.length < 100 * _customerLastPage,
        loadMore: (int page) =>
            ref.read(taskRepositoryProvider).customersForPicker(page: page),
      ),
    );
    if (result == null) return;
    setState(() {
      _customerId = result.cleared ? null : result.value!.id;
      _customerLabel = result.cleared ? null : result.value!.name;
      _customerError = null;
    });
  }

  Future<void> _selectAssignee() async {
    if (_membersError != null) return;
    final _PickerChoice<Member>? result =
        await showModalBottomSheet<_PickerChoice<Member>>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _PickerSheet<Member>(
        title: 'Sorumlu seçin',
        options: _members,
        label: (Member item) => item.name,
        selected: _assigneeId,
        id: (Member item) => item.id,
        optionalLabel: 'Atanmamış',
        hasMore: _members.length < 100 * _memberLastPage,
        loadMore: (int page) =>
            ref.read(taskRepositoryProvider).membersForPicker(page: page),
      ),
    );
    if (result == null) return;
    setState(() {
      _assigneeId = result.cleared ? null : result.value!.id;
      _assigneeLabel = result.cleared ? null : result.value!.name;
      _assigneeError = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _submitError = null;
      _titleError =
          _title.text.trim().isEmpty ? 'Başlık alanı zorunludur.' : null;
      _dateError = _date.isEmpty ? 'Tarih seçin.' : null;
      _timeError = null;
      _customerError = null;
      _assigneeError = null;
    });
    if (_titleError != null || _dateError != null) {
      setState(() => _submitting = false);
      return;
    }

    final TaskInput input = TaskInput(
      title: _title.text.trim(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      scheduledDate: _date,
      scheduledTime: _time.isEmpty ? null : _time,
      customerId: _customerId,
      assignedTo: _assigneeId,
    );
    try {
      final Task? existing = widget.existing;
      if (existing == null) {
        await ref.read(taskRepositoryProvider).create(input);
      } else {
        await ref.read(taskRepositoryProvider).update(existing.id, input);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _titleError = taskFieldError(error, 'title');
          _dateError = taskFieldError(error, 'scheduled_date');
          _timeError = taskFieldError(error, 'scheduled_time');
          _customerError = taskFieldError(error, 'customer_id');
          _assigneeError = taskFieldError(error, 'assigned_to');
          final bool hasFieldError = <String?>[
            _titleError,
            _dateError,
            _timeError,
            _customerError,
            _assigneeError,
          ].any((String? value) => value != null);
          if (!hasFieldError) _submitError = error;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _submitError = error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool editing = widget.existing != null;
    final bool customerSelectionUnavailable = _customersError != null;
    final bool memberSelectionUnavailable = _membersError != null;
    final bool customerExists =
        _customers.any((Customer item) => item.id == _customerId);
    final bool assigneeExists =
        _members.any((Member item) => item.id == _assigneeId);

    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Görevi düzenle' : 'Yeni görev')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(FtTokens.space4),
          children: <Widget>[
            if (_submitError != null) ...<Widget>[
              FtErrorState(message: taskErrorMessage(_submitError)),
              const SizedBox(height: FtTokens.space4),
            ],
            TextField(
              key: const Key('task-title'),
              controller: _title,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              maxLength: 200,
              decoration:
                  InputDecoration(labelText: 'Görev', errorText: _titleError),
            ),
            const SizedBox(height: FtTokens.space3),
            TextField(
              key: const Key('task-note'),
              controller: _note,
              minLines: 2,
              maxLines: 4,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Not (isteğe bağlı)'),
            ),
            const SizedBox(height: FtTokens.space3),
            OutlinedButton.icon(
              key: const Key('task-date'),
              onPressed: _chooseDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                _date.isEmpty ? 'Tarih seçin' : 'Tarih · ${_formatDate(_date)}',
              ),
            ),
            if (_dateError != null)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 4),
                child: Text(
                  _dateError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: FtTokens.space3),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('task-time'),
                    onPressed: _chooseTime,
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_time.isEmpty ? 'Saat ekle' : _time),
                  ),
                ),
                if (_time.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Saati kaldır',
                    onPressed: () => setState(() => _time = ''),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ],
            ),
            if (_timeError != null)
              Text(
                _timeError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: FtTokens.space3),
            OutlinedButton.icon(
              key: const Key('task-customer-picker'),
              onPressed: customerSelectionUnavailable || _pickersLoading
                  ? null
                  : _selectCustomer,
              icon: const Icon(Icons.business_outlined),
              label: Text(
                _customerId == null
                    ? 'Müşteri ekle (isteğe bağlı)'
                    : 'Müşteri · ${customerExists ? _customers.firstWhere((Customer c) => c.id == _customerId).name : _customerLabel ?? 'Seçili müşteri'}',
              ),
            ),
            if (customerSelectionUnavailable)
              const _PickerUnavailable(message: 'Müşteri listesi yüklenemedi.'),
            if (_customerId != null &&
                !customerExists &&
                !customerSelectionUnavailable)
              _PickerUnavailable(
                message:
                    'Seçili müşteri korunuyor: ${_customerLabel ?? 'Müşteri'}',
              ),
            if (_customerError != null)
              Text(
                _customerError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: FtTokens.space3),
            OutlinedButton.icon(
              key: const Key('task-assignee-picker'),
              onPressed: memberSelectionUnavailable || _pickersLoading
                  ? null
                  : _selectAssignee,
              icon: const Icon(Icons.person_outline),
              label: Text(
                _assigneeId == null
                    ? 'Sorumlu seç (isteğe bağlı)'
                    : 'Sorumlu · ${assigneeExists ? _members.firstWhere((Member m) => m.id == _assigneeId).name : _assigneeLabel ?? 'Seçili kişi'}',
              ),
            ),
            if (memberSelectionUnavailable)
              const _PickerUnavailable(
                message:
                    'Ekip listesi gösterilemiyor; kayıtlı sorumlu korunacak.',
              ),
            if (_assigneeId != null &&
                !assigneeExists &&
                !memberSelectionUnavailable)
              _PickerUnavailable(
                message:
                    'Seçili sorumlu korunuyor: ${_assigneeLabel ?? 'Ekip üyesi'}',
              ),
            if (_assigneeError != null)
              Text(
                _assigneeError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: FtTokens.space5),
            FilledButton(
              key: const Key('task-save'),
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(editing ? 'Değişiklikleri kaydet' : 'Görevi oluştur'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String value) {
    final List<String> parts = value.split('-');
    return parts.length == 3 ? '${parts[2]}.${parts[1]}.${parts[0]}' : value;
  }

  String _todayAsDate() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}

class _PickerUnavailable extends StatelessWidget {
  const _PickerUnavailable({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 12, top: 6),
        child: Text(message, style: Theme.of(context).textTheme.bodySmall),
      );
}

class _PickerChoice<T> {
  const _PickerChoice(this.value) : cleared = false;
  const _PickerChoice.clear()
      : value = null,
        cleared = true;
  final T? value;
  final bool cleared;
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.options,
    required this.label,
    required this.id,
    required this.selected,
    required this.optionalLabel,
    required this.hasMore,
    required this.loadMore,
  });

  final String title;
  final List<T> options;
  final String Function(T item) label;
  final int Function(T item) id;
  final int? selected;
  final String optionalLabel;
  final bool hasMore;
  final Future<(List<T>, int)> Function(int page) loadMore;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  String _query = '';
  late final List<T> _options = List<T>.of(widget.options);
  bool _loadingMore = false;
  late bool _hasMore = widget.hasMore;
  Object? _loadMoreError;
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final List<T> visible = _options
        .where(
          (T item) =>
              widget.label(item).toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextField(
                autofocus: false,
                onChanged: (String value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Ara',
                ),
              ),
              ListTile(
                title: Text(widget.optionalLabel),
                trailing:
                    widget.selected == null ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context)
                    .pop<_PickerChoice<T>>(_PickerChoice<T>.clear()),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (BuildContext context, int index) {
                    final T option = visible[index];
                    return ListTile(
                      title: Text(widget.label(option)),
                      trailing: widget.id(option) == widget.selected
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context)
                          .pop<_PickerChoice<T>>(_PickerChoice<T>(option)),
                    );
                  },
                ),
              ),
              if (_hasMore)
                if (_loadMoreError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      taskErrorMessage(_loadMoreError),
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              if (_hasMore)
                TextButton(
                  onPressed: _loadingMore
                      ? null
                      : () async {
                          setState(() => _loadingMore = true);
                          try {
                            final int requestedPage = _page + 1;
                            final result = await widget.loadMore(requestedPage);
                            if (mounted) {
                              setState(() {
                                _page = requestedPage;
                                _options.addAll(result.$1);
                                _hasMore = _page < result.$2;
                                _loadMoreError = null;
                              });
                            }
                          } on Object catch (error) {
                            if (mounted) setState(() => _loadMoreError = error);
                          } finally {
                            if (mounted) setState(() => _loadingMore = false);
                          }
                        },
                  child:
                      Text(_loadingMore ? 'Yükleniyor…' : 'Daha fazla seçenek'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
