import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import '../../core/tr.dart';
import '../../data/controller.dart';
import '../../data/platform.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = [
      for (final e in ref.watch(tallyProvider).log)
        if (e.counterId == id) e,
    ];
    final name = ref.watch(counterProvider(id))?.name ?? '';
    final days = dailyTotals(entries);
    final empty = Center(
      child: Text(context.tr('No history yet', '아직 기록이 없습니다')),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('History', '기록')),
          actions: [
            Builder(
              builder: (button) => IconButton(
                tooltip: context.tr('Export CSV', 'CSV 내보내기'),
                icon: const Icon(Icons.ios_share),
                onPressed: entries.isEmpty
                    ? null
                    : () => _export(button, ref, entries, name),
              ),
            ),
            IconButton(
              tooltip: context.tr('Clear history', '기록 지우기'),
              icon: const Icon(Icons.delete_outline),
              onPressed: entries.isEmpty ? null : () => _clear(context, ref),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('By time', '시각별')),
              Tab(text: context.tr('By day', '날짜별')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            if (entries.isEmpty)
              empty
            else
              ListView.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final e = entries[entries.length - 1 - index];
                  final change = e.delta > 0 ? '+${e.delta}' : '${e.delta}';
                  return ListTile(
                    title: Text(switch (e.kind) {
                      EntryKind.count => change,
                      EntryKind.set => context.tr(
                        'Value set $change',
                        '값 수정 $change',
                      ),
                      EntryKind.reset => context.tr('Reset', '초기화'),
                      EntryKind.undo => context.tr(
                        'Undo ($change)',
                        '되돌리기 ($change)',
                      ),
                      EntryKind.restore => context.tr('Reset undone', '초기화 취소'),
                    }),
                    subtitle: Text(
                      '${formatDay(e.time)} ${formatTime(e.time)}',
                    ),
                    trailing: Text(
                      '${e.value}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  );
                },
              ),
            if (days.isEmpty)
              empty
            else
              ListView.builder(
                itemCount: days.length,
                itemBuilder: (context, index) => ListTile(
                  title: Text(formatDay(days[index].day)),
                  trailing: Text(
                    '${days[index].total}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(
    BuildContext button,
    WidgetRef ref,
    List<LogEntry> entries,
    String name,
  ) async {
    final messenger = ScaffoldMessenger.of(button);
    final failed = button.tr('Could not export', '내보내지 못했습니다');
    // iPad anchors the share sheet to the button.
    final box = button.findRenderObject()! as RenderBox;
    try {
      await ref.read(shareCsvProvider)(
        toCsv(entries, {id: name}),
        box.localToGlobal(Offset.zero) & box.size,
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Clear history?', '기록을 지울까요?')),
        content: Text(
          context.tr(
            'The history of this counter is deleted. The count stays.',
            '이 카운터의 기록을 삭제합니다. 현재 값은 그대로입니다.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (yes == true) ref.read(tallyProvider.notifier).clearHistory(id);
  }
}
