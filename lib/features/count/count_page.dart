import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import '../../core/tr.dart';
import '../../data/controller.dart';
import '../../data/counter_colors.dart';
import '../../data/platform.dart';
import '../edit/edit_page.dart';
import '../history/history_page.dart';

const _addKeys = [
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.add,
  LogicalKeyboardKey.equal,
  LogicalKeyboardKey.numpadAdd,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.pageDown,
  LogicalKeyboardKey.mediaPlayPause,
  LogicalKeyboardKey.mediaTrackNext,
];

const _subtractKeys = [
  LogicalKeyboardKey.minus,
  LogicalKeyboardKey.numpadSubtract,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.pageUp,
  LogicalKeyboardKey.mediaTrackPrevious,
];

class CountPage extends ConsumerStatefulWidget {
  const CountPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CountPage> createState() => _CountPageState();
}

class _CountPageState extends ConsumerState<CountPage> {
  /// The counter on screen; the tiles switch it without leaving the page, so
  /// the screen lock and volume buttons stay held.
  late var _id = widget.id;
  late final _wakelock = ref.read(wakelockProvider);
  late final _volume = ref.read(volumeKeysProvider);
  var _current = false;
  var _awake = false;
  var _capturing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.isCurrentOf(context) ?? true;
    _sync();
  }

  /// Holds the screen and the volume buttons only while this page is on top.
  void _sync() {
    final settings = ref.read(tallyProvider).settings;
    final awake = _current && settings.keepAwake;
    if (awake != _awake) _wakelock(_awake = awake);
    final capture = _current && settings.volumeKeys && hasVolumeKeys;
    if (capture != _capturing) {
      _capturing = capture;
      _volume.listen(
        capture
            ? (up) => _count(up ? CountAction.add : CountAction.subtract)
            : null,
      );
    }
  }

  @override
  void dispose() {
    if (_awake) _wakelock(false);
    if (_capturing) _volume.listen(null);
    super.dispose();
  }

  void _count(CountAction action) {
    if (!mounted) return;
    _react(ref.read(tallyProvider.notifier).apply(_id, action));
  }

  Future<void> _typeValue(Counter counter) async {
    final value = await showDialog<int>(
      context: context,
      builder: (context) => _ValueDialog(value: counter.value),
    );
    if (value == null || !mounted) return;
    _react(ref.read(tallyProvider.notifier).setValue(counter.id, value));
  }

  void _react(CountResult result) {
    if (result == CountResult.none) return;
    final settings = ref.read(tallyProvider).settings;
    final goal = result == CountResult.goal;
    if (settings.vibrate) ref.read(vibrateProvider)(strong: goal);
    final sound = settings.sound;
    if (sound != null) ref.read(soundProvider)(goal ? Tone.goal : sound);
    if (goal) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(context.tr('Goal reached!', '목표를 달성했습니다!'))),
        );
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    // Enter and space belong to a button that has the keyboard focus.
    if (!node.hasPrimaryFocus &&
        (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter)) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    final CountAction action;
    if (key == LogicalKeyboardKey.backspace ||
        (command && key == LogicalKeyboardKey.keyZ)) {
      action = CountAction.undo;
    } else if (command) {
      return KeyEventResult.ignored;
    } else if (_addKeys.contains(key)) {
      action = CountAction.add;
    } else if (_subtractKeys.contains(key)) {
      action = CountAction.subtract;
    } else {
      return KeyEventResult.ignored;
    }
    // Holding a key down counts once.
    if (event is KeyDownEvent) _count(action);
    return KeyEventResult.handled;
  }

  Future<void> _confirmReset(Counter counter) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Reset the count?', '초기화할까요?')),
        content: Text(
          context.tr(
            'The count goes back to ${counter.start}.',
            '값이 ${counter.start}(으)로 돌아갑니다.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('Reset', '초기화')),
          ),
        ],
      ),
    );
    if (yes == true) _count(CountAction.reset);
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    ref.listen(tallyProvider.select((d) => d.settings), (_, _) => _sync());
    final counter = ref.watch(counterProvider(_id));
    if (counter == null) return Scaffold(appBar: AppBar());
    final data = ref.watch(tallyProvider);
    final last = data.log.reversed.where((e) => e.counterId == _id).firstOrNull;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reached = counter.goalReached;
    final goal = counter.goal;
    final undo = counter.undoSteps.isEmpty
        ? null
        : () => _count(CountAction.undo);
    final scaler = MediaQuery.textScalerOf(context);
    final tileHeight = 60 + scaler.scale(28);
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Icon(Icons.circle, size: 14, color: counterColor(counter.color)),
              const SizedBox(width: SlGap.s),
              Expanded(
                child: Text(counter.name, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: context.tr('Set value', '값 입력'),
              icon: const Icon(Icons.dialpad),
              onPressed: () => _typeValue(counter),
            ),
            IconButton(
              tooltip: context.tr('Edit', '수정'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _push(EditPage(id: counter.id)),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: SlGap.m),
              child: Column(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: context.tr(
                        'Add ${counter.step}',
                        '${counter.step} 더하기',
                      ),
                      child: Material(
                        color: colors.surfaceContainer,
                        borderRadius: slCorners,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('add'),
                          canRequestFocus: false,
                          onTap: () => _count(CountAction.add),
                          child: Padding(
                            padding: const EdgeInsets.all(SlGap.m),
                            child: Column(
                              children: [
                                Expanded(
                                  child: SizedBox.expand(
                                    child: FittedBox(
                                      child: Text(
                                        '${counter.value}',
                                        key: const Key('value'),
                                        style: theme.textTheme.displayLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w200,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    context.tr(
                                      'Tap for +${counter.step}',
                                      '눌러서 +${counter.step}',
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (goal != null) ...[
                    const SizedBox(height: SlGap.s),
                    Row(
                      children: [
                        if (reached) ...[
                          const Icon(Icons.check_circle),
                          const SizedBox(width: SlGap.s),
                        ],
                        Expanded(
                          child: Text(
                            reached
                                ? context.tr(
                                    'Goal $goal reached',
                                    '목표 $goal 달성',
                                  )
                                : context.tr('Goal $goal', '목표 $goal'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text('${((counter.progress ?? 0) * 100).floor()}%'),
                      ],
                    ),
                    const SizedBox(height: SlGap.xs),
                    LinearProgressIndicator(value: counter.progress),
                  ],
                  if (data.counters.length > 1 &&
                      box.maxHeight >= 200 + tileHeight + scaler.scale(60)) ...[
                    const SizedBox(height: SlGap.s),
                    SizedBox(
                      height: tileHeight,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: data.counters.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: SlGap.s),
                        itemBuilder: (context, index) {
                          final other = data.counters[index];
                          return SizedBox(
                            width: 104,
                            child: SlTile(
                              value: '${other.value}',
                              label: other.name,
                              selected: other.id == _id,
                              onTap: () => setState(() => _id = other.id),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: SlGap.s),
                  Row(
                    children: [
                      Expanded(
                        child: Tooltip(
                          message: context.tr('Subtract', '빼기'),
                          child: OutlinedButton(
                            onPressed: () => _count(CountAction.subtract),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('−${counter.step}'),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: SlGap.s),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: counter.value == counter.start
                              ? null
                              : () => _confirmReset(counter),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(context.tr('Reset', '초기화')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: ActionDock(
          action: ActionDot(
            icon: Icons.undo,
            tooltip: context.tr('Undo', '되돌리기'),
            onPressed: undo,
          ),
          title: context.tr('Undo', '되돌리기'),
          caption: last == null
              ? null
              : context.tr(
                  'Last ${formatTime(last.time)}',
                  '마지막 ${formatTime(last.time)}',
                ),
          onTap: undo,
          trailing: IconButton(
            tooltip: context.tr('History', '기록'),
            icon: const Icon(Icons.history),
            onPressed: () => _push(HistoryPage(id: counter.id)),
          ),
        ),
      ),
    );
  }
}

class _ValueDialog extends StatefulWidget {
  const _ValueDialog({required this.value});

  final int value;

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  late final _text = TextEditingController(text: '${widget.value}')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.value}'.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_text.text.trim());

  void _submit() {
    if (_value != null) Navigator.of(context).pop(_value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Set value', '값 입력')),
    content: TextField(
      key: const Key('value-field'),
      controller: _text,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[0-9-]')),
        LengthLimitingTextInputFormatter(10),
      ],
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('Cancel', '취소')),
      ),
      FilledButton(
        onPressed: _value == null ? null : _submit,
        child: Text(context.tr('Save', '저장')),
      ),
    ],
  );
}
