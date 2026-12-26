import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'case_book.dart';

/// Add or change a payment or a request. Only the amount matters, and even
/// that can be left empty.
class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.caseFile,
    required this.kind,
    this.entry,
  });

  final CaseFile caseFile;
  final EntryKind kind;
  final CaseEntry? entry;

  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  /// Made once, so a double tap on Save cannot add two entries.
  late final String _id = widget.entry?.id ?? newId();
  late final _amount = TextEditingController(
    text: widget.entry?.minor == null
        ? ''
        : formatMoney(
            widget.entry!.minor!,
            widget.entry!.currency,
          ).replaceAll(RegExp(r'[^0-9.,]'), ''),
  );
  late final _reference = TextEditingController(
    text: widget.entry?.reference ?? '',
  );
  late String _currency = widget.entry?.currency ?? 'USD';
  late DateTime? _at = widget.entry?.at;
  late RecoveryMethod? _method = widget.entry?.method;
  late String? _to = widget.entry?.recipientId;
  late bool _about = widget.entry?.approximate ?? false;
  late bool _inTotal = widget.entry?.inPreviousTotal ?? _hasTotal;
  String? _error;

  bool get _payment => widget.kind == EntryKind.payment;
  bool get _hasTotal =>
      _payment &&
      widget.entry?.previousTotal != true &&
      widget.caseFile.payments.any((p) => p.previousTotal);

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _save() {
    final text = _amount.text.trim();
    final minor = text.isEmpty ? null : parseMoney(text, _currency);
    if (text.isNotEmpty && minor == null) {
      setState(() => _error = 'Type an amount like 150 or 150.50.');
      return;
    }
    final old = widget.entry;
    if (minor != null && old != null && minor < old.returnedMinor) {
      setState(() => _error = 'More than this already came back.');
      return;
    }
    Navigator.pop(
      context,
      CaseEntry(
        id: _id,
        kind: widget.kind,
        minor: minor,
        currency: _currency,
        approximate: _about && minor != null,
        at: _at,
        method: _method,
        recipientId: _to,
        reason: old?.reason,
        paidAs: old?.paidAs,
        fromRequest: old?.fromRequest,
        disputed: old?.disputed ?? false,
        previousTotal: old?.previousTotal ?? false,
        inPreviousTotal: _hasTotal && _inTotal,
        returns: old?.returns ?? const [],
        reference: _payment ? _reference.text.trim() : '',
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _at ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _at = picked);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(switch ((_payment, widget.entry == null)) {
        (true, true) => 'Add a payment',
        (true, false) => 'Change this payment',
        (false, true) => 'Add a request',
        (false, false) => 'Change this request',
      }),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: textTheme.bodyLarge,
            decoration: InputDecoration(
              labelText: 'Amount',
              helperText: 'Leave empty if you don’t know.',
              helperMaxLines: 3,
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _currency,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Currency'),
            items: [
              for (final code in {
                'USD',
                'EUR',
                'GBP',
                'CAD',
                'MXN',
                'INR',
                'PKR',
                _currency,
              })
                DropdownMenuItem(value: code, child: Text(code)),
            ],
            onChanged: widget.entry?.returns.isEmpty ?? true
                ? (v) => setState(() => _currency = v ?? 'USD')
                : null,
          ),
          if (_payment)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _about,
              onChanged: (v) => setState(() => _about = v ?? false),
              title: const Text('This is a guess'),
            ),
          if (_hasTotal)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _inTotal,
              onChanged: (v) => setState(() => _inTotal = v ?? false),
              title: const Text('It is part of the total I entered'),
            ),
          DropdownButtonFormField<RecoveryMethod?>(
            initialValue: _method,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'How (optional)'),
            items: [
              const DropdownMenuItem(child: Text('Not chosen')),
              for (final m in RecoveryMethod.values)
                DropdownMenuItem(
                  value: m,
                  child: Text(m.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => _method = v,
          ),
          if (widget.caseFile.recipients.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              initialValue: _to,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Who (optional)'),
              items: [
                const DropdownMenuItem(child: Text('Not chosen')),
                // Numbered, because two people can have one name.
                for (final (i, r) in widget.caseFile.recipients.indexed)
                  DropdownMenuItem(
                    value: r.id,
                    child: Text(
                      '${i + 1}. ${r.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => _to = v,
            ),
          ],
          if (_payment) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _reference,
              maxLength: 80,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Transaction number',
                helperText: 'Optional. It’s on the receipt.',
                helperMaxLines: 3,
                counterText: '',
              ),
            ),
          ],
          TextButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              _at == null
                  ? 'Add the date (optional)'
                  : DateFormat('MMM d, y').format(_at!),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// How much of one payment came back. Returns whole minor units.
class ReturnDialog extends StatefulWidget {
  const ReturnDialog({super.key, required this.payment});

  final CaseEntry payment;

  @override
  State<ReturnDialog> createState() => _ReturnDialogState();
}

class _ReturnDialogState extends State<ReturnDialog> {
  final _amount = TextEditingController();
  String? _error;

  int get _left => widget.payment.minor! - widget.payment.returnedMinor;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final minor = parseMoney(_amount.text, widget.payment.currency);
    if (minor == null || minor > _left) {
      setState(
        () => _error =
            'Type an amount up to '
            '${formatMoney(_left, widget.payment.currency)}.',
      );
      return;
    }
    Navigator.pop(context, minor);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('How much came back?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Count it only when it is in your own bank account, and the bank '
          'says it has cleared.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Amount that came back',
            errorText: _error,
            errorMaxLines: 3,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
