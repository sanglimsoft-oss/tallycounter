import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import '../../core/tr.dart';
import '../../data/controller.dart';
import '../../data/counter_colors.dart';

/// Creates a counter, or edits the one with [id].
class EditPage extends ConsumerStatefulWidget {
  const EditPage({super.key, this.id});

  final String? id;

  @override
  ConsumerState<EditPage> createState() => _EditPageState();
}

class _EditPageState extends ConsumerState<EditPage> {
  final _form = GlobalKey<FormState>();
  late final Counter? _old = widget.id == null
      ? null
      : ref.read(counterProvider(widget.id!));
  late final _name = TextEditingController(text: _old?.name);
  late final _step = TextEditingController(text: '${_old?.step ?? 1}');
  late final _goal = TextEditingController(text: '${_old?.goal ?? ''}');
  late final _start = TextEditingController(text: '${_old?.start ?? 0}');
  late var _color =
      _old?.color ??
      ref.read(tallyProvider).counters.length % counterColors.length;
  late var _negative = _old?.allowNegative ?? false;

  @override
  void dispose() {
    for (final c in [_name, _step, _goal, _start]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check(String? text, {required bool optional, int? min}) {
    if (optional && (text ?? '').isEmpty) return null;
    final value = int.tryParse(text ?? '');
    if (value == null || value.abs() > maxValue) {
      return context.tr('Enter a whole number', '정수를 입력해 주세요');
    }
    if (min != null && value < min) {
      return context.tr('At least $min', '$min 이상이어야 합니다');
    }
    return null;
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final controller = ref.read(tallyProvider.notifier);
    final number = ref.read(tallyProvider).counters.length + 1;
    var name = _name.text.trim();
    if (name.isEmpty) name = context.tr('Counter $number', '카운터 $number');
    final step = int.parse(_step.text);
    final start = int.parse(_start.text);
    final goal = int.tryParse(_goal.text);
    // Read again: the counter may have changed since this page opened.
    final current = widget.id == null
        ? null
        : ref.read(counterProvider(widget.id!));
    controller.put(
      current?.edit(
            name: name,
            color: _color,
            step: step,
            start: start,
            goal: goal,
            allowNegative: _negative,
          ) ??
          Counter(
            id: widget.id ?? controller.newId(),
            name: name,
            color: _color,
            step: step,
            start: start,
            goal: goal,
            allowNegative: _negative,
          ),
    );
    Navigator.of(context).pop();
  }

  Widget _number(
    TextEditingController controller,
    String label, {
    String? helper,
    bool optional = false,
    int? min,
  }) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[-0-9]'))],
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        border: const OutlineInputBorder(),
      ),
      validator: (text) => _check(text, optional: optional, min: min),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final least = _negative ? null : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.id == null
              ? context.tr('New counter', '새 카운터')
              : context.tr('Edit counter', '카운터 수정'),
        ),
        actions: [
          TextButton(onPressed: _submit, child: Text(context.tr('Save', '저장'))),
        ],
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: context.tr('Name', '이름'),
                  border: const OutlineInputBorder(),
                ),
              ),
              Wrap(
                children: [
                  for (var i = 0; i < counterColors.length; i++)
                    IconButton(
                      tooltip: context.tr('Color ${i + 1}', '색 ${i + 1}'),
                      isSelected: _color == i,
                      iconSize: 32,
                      color: counterColors[i],
                      icon: const Icon(Icons.circle),
                      selectedIcon: const Icon(Icons.check_circle),
                      onPressed: () => setState(() => _color = i),
                    ),
                ],
              ),
              _number(_step, context.tr('Step', '단계'), min: 1),
              _number(
                _goal,
                context.tr('Goal (optional)', '목표 (선택)'),
                helper: context.tr(
                  'For example laps, sets or glasses of water',
                  '예: 바퀴 수, 세트 수, 마신 물 잔 수',
                ),
                optional: true,
                min: least,
              ),
              _number(
                _start,
                context.tr('Start value', '시작값'),
                helper: context.tr(
                  'Reset returns to this value',
                  '초기화하면 이 값으로 돌아갑니다',
                ),
                min: least,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Allow negative values', '음수 허용')),
                value: _negative,
                onChanged: (on) => setState(() => _negative = on),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
