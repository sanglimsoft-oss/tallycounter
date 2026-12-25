import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tallycounter_core/tallycounter_core.dart';

import '../../core/app_info.dart';
import '../../core/tr.dart';
import '../../data/controller.dart';
import '../../data/counter_colors.dart';
import '../count/count_page.dart';
import '../edit/edit_page.dart';
import '../settings/settings_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(tallyProvider.select((d) => d.counters));
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(AppInfo.nameEn, AppInfo.nameKo)),
        actions: [
          IconButton(
            tooltip: context.tr('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _push(context, const SettingsPage()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _push(context, const EditPage()),
        icon: const Icon(Icons.add),
        label: Text(context.tr('New counter', '새 카운터')),
      ),
      body: counters.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  context.tr(
                    'No counters yet. Add one to start counting.',
                    '아직 카운터가 없습니다. 새로 만들어 세어 보세요.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              buildDefaultDragHandles: false,
              itemCount: counters.length,
              onReorderItem: ref.read(tallyProvider.notifier).reorder,
              itemBuilder: (context, index) => _CounterTile(
                key: ValueKey(counters[index].id),
                counter: counters[index],
                index: index,
              ),
            ),
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class _CounterTile extends ConsumerWidget {
  const _CounterTile({super.key, required this.counter, required this.index});

  final Counter counter;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final goal = counter.goal;
    return InkWell(
      onTap: () => _push(context, CountPage(id: counter.id)),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
        child: Row(
          children: [
            Icon(Icons.circle, size: 16, color: counterColor(counter.color)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    counter.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (goal != null)
                    Text(
                      counter.goalReached
                          ? context.tr('Goal $goal reached', '목표 $goal 달성')
                          : context.tr('Goal $goal', '목표 $goal'),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${counter.value}',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
            ),
            PopupMenuButton<bool>(
              tooltip: context.tr('More', '더 보기'),
              onSelected: (edit) => edit
                  ? _push(context, EditPage(id: counter.id))
                  : _delete(context, ref),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: true,
                  child: Text(context.tr('Edit', '수정')),
                ),
                PopupMenuItem(
                  value: false,
                  child: Text(context.tr('Delete', '삭제')),
                ),
              ],
            ),
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.drag_handle,
                  semanticLabel: context.tr('Reorder', '순서 변경'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _delete(BuildContext context, WidgetRef ref) {
    final messenger = ScaffoldMessenger.of(context);
    final message = context.tr(
      '"${counter.name}" deleted',
      '"${counter.name}" 삭제됨',
    );
    final label = context.tr('Undo', '되돌리기');
    final restore = ref.read(tallyProvider.notifier).delete(counter.id);
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
          persist: false,
          action: SnackBarAction(label: label, onPressed: restore),
        ),
      );
  }
}
