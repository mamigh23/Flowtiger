import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';
import 'finance_controller.dart';

/// Mobilde gelir/gider ile gerçek tahsilat aynı yerde, ayrı sayfalı bölümlerde.
class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(financeListControllerProvider.notifier).load());
    });
  }

  Future<void> _create() async {
    final FinanceListState state = ref.read(financeListControllerProvider);
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => state.segment == FinanceSegment.entries
            ? const FinanceEntryFormScreen()
            : const PaymentFormScreen(),
      ),
    );
    if (saved == true && mounted) {
      await ref.read(financeListControllerProvider.notifier).load(page: 1);
    }
  }

  Future<void> _voidEntry(FinanceEntry entry) async {
    final String? reason = await _askVoidReason(context);
    if (reason == null || !mounted) return;
    try {
      await ref.read(financeRepositoryProvider).voidEntry(entry.id, reason);
      await ref.read(financeListControllerProvider.notifier).reload();
    } on Object catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  Future<void> _voidPayment(Payment payment) async {
    final String? reason = await _askVoidReason(context);
    if (reason == null || !mounted) return;
    try {
      await ref.read(financeRepositoryProvider).voidPayment(payment.id, reason);
      await ref.read(financeListControllerProvider.notifier).reload();
    } on Object catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FinanceListState state = ref.watch(financeListControllerProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.status == FinanceListStatus.loading ? null : _create,
        icon: const Icon(Icons.add),
        label: Text(
          state.segment == FinanceSegment.entries ? 'Yeni kayıt' : 'Yeni ödeme',
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FtTokens.space4,
              FtTokens.space3,
              FtTokens.space4,
              0,
            ),
            child: SegmentedButton<FinanceSegment>(
              segments: const <ButtonSegment<FinanceSegment>>[
                ButtonSegment(
                  value: FinanceSegment.entries,
                  label: Text('Gelir / gider'),
                  icon: Icon(Icons.receipt_long_outlined),
                ),
                ButtonSegment(
                  value: FinanceSegment.payments,
                  label: Text('Ödemeler'),
                  icon: Icon(Icons.payments_outlined),
                ),
              ],
              selected: <FinanceSegment>{state.segment},
              onSelectionChanged: (Set<FinanceSegment> value) => unawaited(
                ref
                    .read(financeListControllerProvider.notifier)
                    .load(segment: value.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(FtTokens.space4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Finans',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Text(
                  '${state.total} kayıt',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Expanded(child: _content(state)),
        ],
      ),
    );
  }

  Widget _content(FinanceListState state) {
    if (state.status == FinanceListStatus.loading) return const FtLoading();
    if (state.status == FinanceListStatus.error) {
      return ListView(
        padding: const EdgeInsets.all(FtTokens.space4),
        children: <Widget>[
          FtErrorState(
            message: state.error is Exception
                ? 'Finans bilgileri alınamadı. Erişim yetkini kontrol et veya tekrar dene.'
                : 'Finans bilgileri alınamadı.',
          ),
          FilledButton(
            onPressed: () => unawaited(
              ref.read(financeListControllerProvider.notifier).reload(),
            ),
            child: const Text('Tekrar dene'),
          ),
        ],
      );
    }
    final bool entries = state.segment == FinanceSegment.entries;
    final int length = entries ? state.entries.length : state.payments.length;
    if (length == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FtTokens.space5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                entries ? Icons.receipt_long_outlined : Icons.payments_outlined,
                size: 42,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: FtTokens.space3),
              Text(
                entries ? 'Henüz finans kaydı yok.' : 'Henüz ödeme yok.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: FtTokens.space2),
              const Text('İlk kaydı ekleyerek para hareketini takip et.'),
            ],
          ),
        ),
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              FtTokens.space3,
              0,
              FtTokens.space3,
              90,
            ),
            itemCount: length,
            itemBuilder: (BuildContext context, int index) => entries
                ? _entryTile(state.entries[index])
                : _paymentTile(state.payments[index]),
          ),
        ),
        if (state.lastPage > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FtTokens.space4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                TextButton(
                  onPressed: state.page > 1
                      ? () => unawaited(
                            ref
                                .read(financeListControllerProvider.notifier)
                                .previousPage(),
                          )
                      : null,
                  child: const Text('Önceki'),
                ),
                Text('Sayfa ${state.page} / ${state.lastPage}'),
                TextButton(
                  onPressed: state.page < state.lastPage
                      ? () => unawaited(
                            ref
                                .read(financeListControllerProvider.notifier)
                                .nextPage(),
                          )
                      : null,
                  child: const Text('Sonraki'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _entryTile(FinanceEntry entry) => Card(
        elevation: 0,
        child: ListTile(
          leading: CircleAvatar(
            child: Icon(
              entry.direction == 'in' ? Icons.south_west : Icons.north_east,
            ),
          ),
          title: Text(
            entry.category?.isNotEmpty == true
                ? entry.category!
                : (entry.direction == 'in' ? 'Gelir kaydı' : 'Gider kaydı'),
          ),
          subtitle: Text(
            '${entry.customer?.name ?? 'Müşteri yok'} · ${entry.financialDate ?? 'Tarih yok'}${entry.isVoided ? ' · İptal edildi' : ''}',
          ),
          trailing: Text(
            '${entry.direction == 'in' ? '+' : '−'}${formatMinor(entry.grossMinor)} ₺',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          onTap: () => unawaited(_openEntry(entry)),
          onLongPress:
              entry.isVoided ? null : () => unawaited(_voidEntry(entry)),
        ),
      );

  Widget _paymentTile(Payment payment) => Card(
        elevation: 0,
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.payments_outlined)),
          title: Text(
            payment.method?.isNotEmpty == true ? payment.method! : 'Tahsilat',
          ),
          subtitle: Text(
            '${payment.customer?.name ?? 'Müşteri yok'} · ${payment.financialDate ?? 'Tarih yok'}${payment.isVoided ? ' · İptal edildi' : ''}\nDağıtılan ${formatMinor(payment.allocatedMinor)} ₺ · Kalan ${formatMinor(payment.remainingMinor)} ₺',
          ),
          isThreeLine: true,
          trailing: Text(
            '${formatMinor(payment.amountMinor)} ₺',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          onTap: () => unawaited(_openPayment(payment)),
          onLongPress:
              payment.isVoided ? null : () => unawaited(_voidPayment(payment)),
        ),
      );

  Future<void> _openEntry(FinanceEntry entry) async {
    final String? action = await _showEntry(context, entry);
    if (action == 'void' && mounted) {
      await _voidEntry(entry);
      return;
    }
    if (action != 'edit' || !mounted) return;
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => FinanceEntryFormScreen(existing: entry),
      ),
    );
    if (saved == true && mounted) {
      await ref.read(financeListControllerProvider.notifier).reload();
    }
  }

  Future<void> _openPayment(Payment payment) async {
    final String? action = await _showPayment(context, payment);
    if (action == 'edit' && mounted) {
      final bool? saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => PaymentFormScreen(existing: payment),
        ),
      );
      if (saved == true && mounted) {
        await ref.read(financeListControllerProvider.notifier).reload();
      }
    } else if (action == 'void' && mounted) {
      await _voidPayment(payment);
    }
  }
}

class FinanceEntryFormScreen extends ConsumerStatefulWidget {
  const FinanceEntryFormScreen({this.existing, super.key});

  final FinanceEntry? existing;
  @override
  ConsumerState<FinanceEntryFormScreen> createState() =>
      _FinanceEntryFormScreenState();
}

class _FinanceEntryFormScreenState
    extends ConsumerState<FinanceEntryFormScreen> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : formatMinor(
            widget.existing!.calculationBasis == 'net'
                ? widget.existing!.netMinor
                : widget.existing!.grossMinor,
          ),
  );
  late final TextEditingController _category =
      TextEditingController(text: widget.existing?.category ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.existing?.note ?? '');
  late String _direction = widget.existing?.direction ?? 'in';
  late String _basis = widget.existing?.calculationBasis ?? 'gross';
  late String _date = widget.existing?.financialDate ?? _today();
  late String _vat = widget.existing == null
      ? '20'
      : widget.existing!.vatRateBp == null
          ? 'none'
          : (widget.existing!.vatRateBp! ~/ 100).toString();
  bool _saving = false;
  Object? _error;

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final int? amount = parseMinor(_amount.text);
    if (amount == null) {
      setState(
        () => _error = const FormatException('Tutarı 0,00 biçiminde gir.'),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).saveEntry(
            FinanceEntryInput(
              direction: _direction,
              financialDate: _date,
              amountBasis: _basis,
              amountMinor: amount,
              vatRateBp: _vat == 'none' ? null : int.parse(_vat) * 100,
              customerId: widget.existing?.customer?.id,
              category:
                  _category.text.trim().isEmpty ? null : _category.text.trim(),
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            ),
            id: widget.existing?.id,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            widget.existing == null ? 'Finans kaydı' : 'Finans kaydını düzenle',
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(FtTokens.space4),
          children: <Widget>[
            if (_error != null)
              FtErrorState(message: _friendlyFinanceError(_error)),
            SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment(
                  value: 'in',
                  label: Text('Gelir'),
                  icon: Icon(Icons.south_west),
                ),
                ButtonSegment(
                  value: 'out',
                  label: Text('Gider'),
                  icon: Icon(Icons.north_east),
                ),
              ],
              selected: <String>{
                _direction,
              },
              onSelectionChanged: (Set<String> s) =>
                  setState(() => _direction = s.first),
            ),
            const SizedBox(height: FtTokens.space4),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Tutar (₺)',
                hintText: '0,00',
              ),
            ),
            const SizedBox(height: FtTokens.space3),
            DropdownButtonFormField<String>(
              initialValue: _basis,
              decoration: const InputDecoration(labelText: 'Girilen tutar'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'gross', child: Text('KDV dahil')),
                DropdownMenuItem(value: 'net', child: Text('KDV hariç')),
              ],
              onChanged: (String? v) {
                if (v != null) setState(() => _basis = v);
              },
            ),
            const SizedBox(height: FtTokens.space3),
            DropdownButtonFormField<String>(
              initialValue: _vat,
              decoration: const InputDecoration(labelText: 'KDV oranı'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: '20', child: Text('%20')),
                DropdownMenuItem(value: '10', child: Text('%10')),
                DropdownMenuItem(value: '1', child: Text('%1')),
                DropdownMenuItem(value: '0', child: Text('%0')),
                DropdownMenuItem(
                  value: 'none',
                  child: Text('KDV uygulanmıyor'),
                ),
              ],
              onChanged: (String? v) {
                if (v != null) setState(() => _vat = v);
              },
            ),
            const SizedBox(height: FtTokens.space3),
            TextFormField(
              initialValue: _date,
              decoration: const InputDecoration(
                labelText: 'Tarih',
                hintText: 'YYYY-AA-GG',
              ),
              onChanged: (String v) => _date = v,
            ),
            const SizedBox(height: FtTokens.space3),
            TextField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: 'Kategori (isteğe bağlı)',
              ),
            ),
            const SizedBox(height: FtTokens.space3),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              decoration:
                  const InputDecoration(labelText: 'Not (isteğe bağlı)'),
            ),
            const SizedBox(height: FtTokens.space5),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Kaydediliyor…' : 'Kaydet'),
            ),
          ],
        ),
      );
}

class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({this.existing, super.key});

  final Payment? existing;
  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : formatMinor(widget.existing!.amountMinor),
  );
  late final TextEditingController _method =
      TextEditingController(text: widget.existing?.method ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.existing?.note ?? '');
  late String _date = widget.existing?.financialDate ?? _today();
  final List<FinanceEntry> _entries = <FinanceEntry>[];
  final List<_AllocationDraft> _allocations = <_AllocationDraft>[];
  int _entryPage = 1;
  int _entryLastPage = 1;
  bool _loadingEntries = false;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    for (final PaymentAllocation allocation
        in widget.existing?.allocations ?? const <PaymentAllocation>[]) {
      _allocations.add(
        _AllocationDraft(
          entryId: allocation.entryId,
          amount:
              TextEditingController(text: formatMinor(allocation.amountMinor)),
        ),
      );
    }
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(_loadEntries()));
  }

  Future<void> _loadEntries() async {
    if (_loadingEntries || _entryPage > _entryLastPage) return;
    setState(() => _loadingEntries = true);
    try {
      final result = await ref.read(financeRepositoryProvider).entries(
            page: _entryPage,
            perPage: 100,
          );
      if (!mounted) return;
      setState(() {
        _entries.addAll(
          result.$1.where(
            (FinanceEntry entry) => entry.direction == 'in' && !entry.isVoided,
          ),
        );
        _entryPage = result.$2 + 1;
        _entryLastPage = result.$3;
      });
    } on Object catch (_) {
      // Dağıtımsız ödeme girişi yine kullanılabilir.
    } finally {
      if (mounted) setState(() => _loadingEntries = false);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _method.dispose();
    _note.dispose();
    for (final _AllocationDraft draft in _allocations) {
      draft.amount.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final int? amount = parseMinor(_amount.text);
    final List<Map<String, int>> allocations = <Map<String, int>>[];
    int allocatedTotal = 0;
    bool invalidAllocation = false;
    for (final _AllocationDraft draft in _allocations) {
      final int? allocated = parseMinor(draft.amount.text);
      if (draft.entryId == null || allocated == null || allocated < 1) {
        invalidAllocation = true;
        break;
      }
      allocatedTotal += allocated;
      allocations.add(<String, int>{
        'finance_entry_id': draft.entryId!,
        'amount_minor': allocated,
      });
    }
    if (amount == null ||
        invalidAllocation ||
        allocatedTotal > amount ||
        allocations
                .map((Map<String, int> item) => item['finance_entry_id'])
                .toSet()
                .length !=
            allocations.length) {
      setState(
        () => _error = const FormatException(
          'Tutarları ve dağıtım hedeflerini kontrol et. Aynı kaydı iki kez seçme; dağıtım toplamı ödemeyi aşamaz.',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).savePayment(
            PaymentInput(
              financialDate: _date,
              amountMinor: amount,
              method: _method.text.trim().isEmpty ? null : _method.text.trim(),
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
              customerId: widget.existing?.customer?.id,
              allocations: allocations,
            ),
            id: widget.existing?.id,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _allocationRow(int index) {
    final _AllocationDraft draft = _allocations[index];
    final Set<int> selectedElsewhere = _allocations
        .asMap()
        .entries
        .where((MapEntry<int, _AllocationDraft> item) => item.key != index)
        .map((MapEntry<int, _AllocationDraft> item) => item.value.entryId)
        .whereType<int>()
        .toSet();
    FinanceEntry? current;
    for (final FinanceEntry entry in _entries) {
      if (entry.id == draft.entryId) current = entry;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: FtTokens.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: draft.entryId,
                  decoration: const InputDecoration(labelText: 'Gelir kaydı'),
                  items: <DropdownMenuItem<int>>[
                    if (draft.entryId != null && current == null)
                      DropdownMenuItem<int>(
                        value: draft.entryId!,
                        child: Text('Kayıt #${draft.entryId} · mevcut dağıtım'),
                      ),
                    for (final FinanceEntry entry in _entries.where(
                      (FinanceEntry item) =>
                          !selectedElsewhere.contains(item.id),
                    ))
                      DropdownMenuItem<int>(
                        value: entry.id,
                        child: Text(
                          '#${entry.id} · ${entry.category ?? 'Gelir'} · ${formatMinor(entry.grossMinor)} ₺',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (int? value) =>
                      setState(() => draft.entryId = value),
                ),
              ),
              IconButton(
                tooltip: 'Dağıtımı kaldır',
                onPressed: () => setState(
                  () => _allocations.removeAt(index).amount.dispose(),
                ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: FtTokens.space2),
          TextField(
            controller: draft.amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Dağıtılan tutar (₺)',
              hintText: '0,00',
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            widget.existing == null ? 'Yeni ödeme' : 'Ödemeyi düzenle',
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(FtTokens.space4),
          children: <Widget>[
            if (_error != null)
              FtErrorState(message: _friendlyFinanceError(_error)),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Ödeme tutarı (₺)',
                hintText: '0,00',
              ),
            ),
            const SizedBox(height: FtTokens.space3),
            TextFormField(
              initialValue: _date,
              decoration: const InputDecoration(
                labelText: 'Tarih',
                hintText: 'YYYY-AA-GG',
              ),
              onChanged: (String v) => _date = v,
            ),
            const SizedBox(height: FtTokens.space3),
            TextField(
              controller: _method,
              decoration:
                  const InputDecoration(labelText: 'Yöntem (isteğe bağlı)'),
            ),
            const SizedBox(height: FtTokens.space3),
            Text('Dağıtım', style: Theme.of(context).textTheme.titleMedium),
            for (int index = 0; index < _allocations.length; index++)
              _allocationRow(index),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _entries.isEmpty
                    ? null
                    : () => setState(
                          () => _allocations.add(
                            _AllocationDraft(amount: TextEditingController()),
                          ),
                        ),
                icon: const Icon(Icons.add),
                label: const Text('Kayıt dağıtımı ekle'),
              ),
            ),
            if (_loadingEntries) const LinearProgressIndicator(),
            if (_entryPage <= _entryLastPage && !_loadingEntries)
              TextButton(
                onPressed: () => unawaited(_loadEntries()),
                child: const Text('Daha fazla gelir kaydı yükle'),
              ),
            const SizedBox(height: FtTokens.space3),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              decoration:
                  const InputDecoration(labelText: 'Not (isteğe bağlı)'),
            ),
            const SizedBox(height: FtTokens.space5),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Kaydediliyor…' : 'Ödemeyi kaydet'),
            ),
          ],
        ),
      );
}

String _today() {
  final DateTime now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

class _AllocationDraft {
  _AllocationDraft({this.entryId, required this.amount});

  int? entryId;
  final TextEditingController amount;
}

/// Decimal metni kayan nokta kullanmadan kuruşa çevirir.
int? parseMinor(String raw) {
  final String value = raw.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) return null;
  final List<String> parts = value.split('.');
  final int? units = int.tryParse(parts.first);
  if (units == null) return null;
  final String fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
  final int? minor = int.tryParse(fraction);
  if (minor == null || units > (0x7fffffff - minor) ~/ 100) return null;
  return units * 100 + minor;
}

String formatMinor(int minor) {
  final int units = minor ~/ 100;
  final String grouped = units
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '$grouped,${minor.remainder(100).toString().padLeft(2, '0')}';
}

Future<String?> _askVoidReason(BuildContext context) async {
  final TextEditingController controller = TextEditingController();
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: const Text('Kaydı iptal et?'),
      content: TextField(
        controller: controller,
        maxLength: 255,
        decoration: const InputDecoration(
          labelText: 'İptal nedeni (isteğe bağlı)',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('İptal et'),
        ),
      ],
    ),
  );
  final String? reason = confirmed == true ? controller.text.trim() : null;
  controller.dispose();
  return confirmed == true ? reason : null;
}

void _showError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_friendlyFinanceError(error))));
String _friendlyFinanceError(Object? error) => error is FormatException
    ? error.message
    : 'İşlem tamamlanamadı. Bilgileri ve erişim yetkini kontrol edip tekrar dene.';

Future<String?> _showEntry(BuildContext context, FinanceEntry entry) =>
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(entry.direction == 'in' ? 'Gelir kaydı' : 'Gider kaydı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${entry.category ?? 'Kategori yok'} · ${entry.financialDate ?? 'Tarih yok'}',
              ),
              const SizedBox(height: FtTokens.space2),
              Text(
                'Net ${formatMinor(entry.netMinor)} ₺ · KDV ${formatMinor(entry.vatMinor)} ₺ · Brüt ${formatMinor(entry.grossMinor)} ₺',
              ),
              if (entry.note != null) Text(entry.note!),
              if (entry.isVoided)
                const Padding(
                  padding: EdgeInsets.only(top: FtTokens.space2),
                  child: FtBadge(label: 'İptal edildi'),
                ),
            ],
          ),
        ),
        actions: entry.isVoided
            ? <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
              ]
            : <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'void'),
                  child: const Text('İptal et'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'edit'),
                  child: const Text('Düzenle'),
                ),
              ],
      ),
    );

Future<String?> _showPayment(BuildContext context, Payment payment) =>
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Ödeme ayrıntısı'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${payment.financialDate ?? 'Tarih yok'} · ${payment.method ?? 'Yöntem yok'}',
              ),
              const SizedBox(height: FtTokens.space2),
              Text(
                'Toplam ${formatMinor(payment.amountMinor)} ₺ · Dağıtılan ${formatMinor(payment.allocatedMinor)} ₺ · Kalan ${formatMinor(payment.remainingMinor)} ₺',
              ),
              for (final PaymentAllocation allocation in payment.allocations)
                Padding(
                  padding: const EdgeInsets.only(top: FtTokens.space2),
                  child: Text(
                    'Kayıt #${allocation.entryId ?? '—'} · ${formatMinor(allocation.amountMinor)} ₺',
                  ),
                ),
              if (payment.isVoided)
                const Padding(
                  padding: EdgeInsets.only(top: FtTokens.space2),
                  child: FtBadge(label: 'İptal edildi'),
                ),
            ],
          ),
        ),
        actions: payment.isVoided
            ? <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
              ]
            : <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'void'),
                  child: const Text('İptal et'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'edit'),
                  child: const Text('Düzenle'),
                ),
              ],
      ),
    );
