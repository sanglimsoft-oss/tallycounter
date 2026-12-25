import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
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
    // The counter counted last, to carry on with.
    final last = ref.watch(
      tallyProvider.select((d) => d.log.isEmpty ? null : d.log.last.counterId),
    );
    final recent = counters.where((c) => c.id == last).firstOrNull;
    void create() => _push(context, const EditPage());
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
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.add,
          tooltip: context.tr('Add counter', '카운터 추가'),
          onPressed: create,
        ),
        title: context.tr('New counter', '새 카운터'),
        caption: recent?.name,
        onTap: create,
        trailing: recent == null
            ? null
            : IconButton(
                tooltip: context.tr('Continue counting', '이어 세기'),
                icon: const Icon(Icons.play_arrow),
                onPressed: () => _push(context, CountPage(id: recent.id)),
              ),
      ),
      body: counters.isEmpty
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(SlGap.xl),
                child: Text(
                  context.tr(
                    'No counters yet. Add one to start counting.',
                    '아직 카운터가 없습니다. 새로 만들어 세어 보세요.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(SlGap.m),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 76 + MediaQuery.textScalerOf(context).scale(80),
                mainAxisSpacing: SlGap.s,
                crossAxisSpacing: SlGap.s,
              ),
              itemCount: counters.length,
              itemBuilder: (context, index) => _CounterTile(
                key: ValueKey(counters[index].id),
                counter: counters[index],
                index: index,
                count: counters.length,
              ),
            ),
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// A counter on the home grid. Hold and drag it onto another to reorder.
class _CounterTile extends ConsumerWidget {
  const _CounterTile({
    super.key,
    required this.counter,
    required this.index,
    required this.count,
  });

  final Counter counter;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final goal = counter.goal;
    final controller = ref.read(tallyProvider.notifier);
    final tile = Material(
      color: colors.surfaceContainer,
      borderRadius: slCorners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _push(context, CountPage(id: counter.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 14,
                    color: counterColor(counter.color),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    tooltip: context.tr('More', '더 보기'),
                    onSelected: (choice) {
                      switch (choice) {
                        case 'edit':
                          _push(context, EditPage(id: counter.id));
                        case 'earlier':
                          controller.reorder(index, index - 1);
                        case 'later':
                          controller.reorder(index, index + 1);
                        case 'delete':
                          _delete(context, ref);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(context.tr('Edit', '수정')),
                      ),
                      if (index > 0)
                        PopupMenuItem(
                          value: 'earlier',
                          child: Text(context.tr('Move earlier', '앞으로 옮기기')),
                        ),
                      if (index < count - 1)
                        PopupMenuItem(
                          value: 'later',
                          child: Text(context.tr('Move later', '뒤로 옮기기')),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(context.tr('Delete', '삭제')),
                      ),
                    ],
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${counter.value}',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w200,
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                counter.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (goal != null)
                Text(
                  counter.goalReached
                      ? context.tr('Goal $goal reached', '목표 $goal 달성')
                      : context.tr('Goal $goal', '목표 $goal'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (drag) => drag.data != index,
      onAcceptWithDetails: (drag) => controller.reorder(drag.data, index),
      builder: (context, _, _) => LayoutBuilder(
        builder: (context, box) => LongPressDraggable<int>(
          data: index,
          feedback: SizedBox.fromSize(size: box.biggest, child: tile),
          childWhenDragging: Opacity(opacity: 0.4, child: tile),
          child: tile,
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
