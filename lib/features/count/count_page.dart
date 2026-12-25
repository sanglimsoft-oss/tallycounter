import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    final result = ref.read(tallyProvider.notifier).apply(widget.id, action);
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
    final counter = ref.watch(counterProvider(widget.id));
    if (counter == null) return Scaffold(appBar: AppBar());
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reached = counter.goalReached;
    final goal = counter.goal;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Icon(Icons.circle, size: 14, color: counterColor(counter.color)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(counter.name, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: context.tr('History', '기록'),
              icon: const Icon(Icons.history),
              onPressed: () => _push(HistoryPage(id: counter.id)),
            ),
            IconButton(
              tooltip: context.tr('Edit', '수정'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _push(EditPage(id: counter.id)),
            ),
          ],
        ),
        body: SafeArea(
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
                    color: reached
                        ? colors.primaryContainer
                        : colors.surfaceContainerHighest,
                    child: InkWell(
                      key: const Key('add'),
                      canRequestFocus: false,
                      onTap: () => _count(CountAction.add),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Expanded(
                              child: SizedBox.expand(
                                child: FittedBox(
                                  child: Text(
                                    '${counter.value}',
                                    key: const Key('value'),
                                    style: theme.textTheme.displayLarge,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              '+${counter.step}',
                              style: theme.textTheme.titleLarge,
                            ),
                            if (goal != null) ...[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(value: counter.progress),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (reached) ...[
                                    const Icon(Icons.check_circle),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Text(
                                      reached
                                          ? context.tr(
                                              'Goal $goal reached',
                                              '목표 $goal 달성',
                                            )
                                          : context.tr(
                                              'Goal $goal',
                                              '목표 $goal',
                                            ),
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    _Action(
                      icon: Icons.remove,
                      label: '−${counter.step}',
                      tooltip: context.tr('Subtract', '빼기'),
                      onPressed: () => _count(CountAction.subtract),
                    ),
                    _Action(
                      icon: Icons.undo,
                      label: context.tr('Undo', '되돌리기'),
                      onPressed: counter.undoSteps.isEmpty
                          ? null
                          : () => _count(CountAction.undo),
                    ),
                    _Action(
                      icon: Icons.restart_alt,
                      label: context.tr('Reset', '초기화'),
                      onPressed: counter.value == counter.start
                          ? null
                          : () => _confirmReset(counter),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.tonal(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 64),
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      onPressed: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        ],
      ),
    );
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: tooltip == null
            ? button
            : Tooltip(message: tooltip!, child: button),
      ),
    );
  }
}
