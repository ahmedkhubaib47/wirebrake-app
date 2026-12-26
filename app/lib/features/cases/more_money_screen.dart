import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';
import 'case_widgets.dart';

/// "They want more money." One tap on a reason gives the advice. Amounts
/// are optional and only make the sentence more exact.
class MoreMoneyScreen extends ConsumerStatefulWidget {
  const MoreMoneyScreen({super.key});

  @override
  ConsumerState<MoreMoneyScreen> createState() => _MoreMoneyScreenState();
}

class _MoreMoneyScreenState extends ConsumerState<MoreMoneyScreen> {
  final _asked = TextEditingController();
  final _sent = TextEditingController();

  /// One visit makes at most one request, however often it is tapped.
  String _requestId = 'ask-${newId()}';
  bool _amounts = false;
  String? _askedError;
  String? _sentError;

  static const _totalId = 'before-USD';

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Coming back to a request that is still open continues it.
    final open = _book.current.openRequests.lastOrNull;
    if (open != null) {
      _requestId = open.id;
      if (open.minor case final minor?) {
        _asked.text = formatMoney(minor, open.currency).replaceAll(r'$', '');
        _amounts = true;
      }
    }
    final total = _book.current.entry(_totalId);
    if (total?.minor case final minor?) {
      _sent.text = formatMoney(minor).replaceAll(r'$', '');
      _amounts = true;
    }
  }

  @override
  void dispose() {
    _asked.dispose();
    _sent.dispose();
    super.dispose();
  }

  void _choose(DemandReason reason) => _book.change((c) {
    final open = c.entry(_requestId);
    return c
        .copyWith(reason: reason)
        .put(
          open?.copyWith(reason: reason) ??
              CaseEntry(
                id: _requestId,
                kind: EntryKind.request,
                at: DateTime.now(),
                reason: reason,
              ),
        );
  });

  void _saveAmounts() {
    int? read(TextEditingController field) =>
        field.text.trim().isEmpty ? null : parseMoney(field.text);
    final asked = read(_asked), sent = read(_sent);
    setState(() {
      _askedError = _asked.text.trim().isNotEmpty && asked == null
          ? 'Type an amount like 150 or 150.50.'
          : null;
      _sentError = _sent.text.trim().isNotEmpty && sent == null
          ? 'Type an amount like 1000.'
          : null;
    });
    if (_askedError != null || _sentError != null) return;
    FocusScope.of(context).unfocus();
    _book.change((c) {
      final request =
          c.entry(_requestId) ??
          CaseEntry(
            id: _requestId,
            kind: EntryKind.request,
            at: DateTime.now(),
            reason: c.reason,
          );
      var next = c.put(
        asked == null
            ? request.copyWith(forgetAmount: true)
            : request.copyWith(minor: asked),
      );
      if (_itemized(c)) return next;
      next = sent == null
          ? next.remove(_totalId)
          : next.put(
              CaseEntry(
                id: _totalId,
                kind: EntryKind.payment,
                minor: sent,
                previousTotal: true,
              ),
            );
      return next;
    });
  }

  /// Payments are already listed one by one, so a total is not asked for.
  bool _itemized(CaseFile c) => c.payments.any((p) => !p.previousTotal);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final c = book.current ?? _book.current;
    final chosen = c.reason != null || c.pressures.isNotEmpty;
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('They want more money')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            const WhatHappenedCard(),
            if (chosen) ...[
              AdviceView(caseFile: c),
              const SizedBox(height: 20),
            ],
            Text('Why do they say you must pay?', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            for (final reason in DemandReason.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BigButton(
                  label: reason.label,
                  icon: c.reason == reason
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  filled: c.reason == reason,
                  onPressed: () => _choose(reason),
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'Is any of this happening? (optional)',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in Pressure.values)
                  FilterChip(
                    label: Text(p.label),
                    selected: c.pressures.contains(p),
                    onSelected: (on) => _book.change(
                      (c) => c.copyWith(
                        pressures: on
                            ? {...c.pressures, p}
                            : c.pressures.difference({p}),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (!_amounts)
              TextButton.icon(
                onPressed: () => setState(() => _amounts = true),
                icon: const Icon(Icons.attach_money),
                label: const Text('Add amounts (optional)'),
              )
            else
              SectionCard(
                title: 'Amounts (optional)',
                icon: Icons.attach_money,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _asked,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: textTheme.bodyLarge,
                      decoration: InputDecoration(
                        labelText: 'They want now',
                        prefixText: r'$ ',
                        errorText: _askedError,
                        errorMaxLines: 3,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_itemized(c))
                      Text(
                        'Your earlier payments are already listed.',
                        style: textTheme.bodyLarge,
                      )
                    else
                      TextField(
                        controller: _sent,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: textTheme.bodyLarge,
                        decoration: InputDecoration(
                          labelText: 'You sent before, in total',
                          prefixText: r'$ ',
                          errorText: _sentError,
                          errorMaxLines: 3,
                        ),
                      ),
                    const SizedBox(height: 14),
                    BigButton(
                      label: 'Show the total',
                      icon: Icons.calculate_outlined,
                      filled: false,
                      onPressed: _saveAmounts,
                    ),
                    TextButton.icon(
                      onPressed: () => context.push('/case-file'),
                      icon: const Icon(Icons.list_alt),
                      label: const Text('List each payment instead'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            const ActionButton(NextAction.wait, filled: false),
            const KeepCaseCard(),
          ],
        ),
      ),
    );
  }
}
