import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tallycounter_core/tallycounter_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../data/app_data.dart';
import '../../data/controller.dart';
import '../../data/platform.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final korean = Localizations.localeOf(context).languageCode == 'ko';
    String t(String en, String ko) => korean ? ko : en;
    final name = t(AppInfo.nameEn, AppInfo.nameKo);
    final settings = ref.watch(tallyProvider.select((d) => d.settings));
    void set(Settings next) =>
        ref.read(tallyProvider.notifier).setSettings(next);
    String toneName(Tone? tone) => switch (tone) {
      null => t('Off', '끔'),
      Tone.click => t('Click', '딸깍'),
      Tone.beep => t('Beep', '삑'),
      Tone.wood => t('Wood', '나무'),
      Tone.bell => t('Bell', '종'),
      Tone.goal => t('Chime', '차임'),
    };
    return Scaffold(
      appBar: AppBar(title: Text(t('Settings', '설정'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(t('Vibration', '진동')),
            value: settings.vibrate,
            onChanged: (on) => set(settings.copyWith(vibrate: on)),
          ),
          ListTile(
            title: Text(t('Sound', '소리')),
            trailing: DropdownButton<String>(
              value: settings.sound?.name ?? 'off',
              items: [
                for (final tone in [null, ...tapTones])
                  DropdownMenuItem(
                    value: tone?.name ?? 'off',
                    child: Text(toneName(tone)),
                  ),
              ],
              onChanged: (name) {
                final tone = Tone.values.asNameMap()[name];
                set(settings.copyWith(sound: () => tone));
                if (tone != null) ref.read(soundProvider)(tone);
              },
            ),
          ),
          SwitchListTile(
            title: Text(t('Keep screen on', '화면 꺼짐 방지')),
            subtitle: Text(t('While counting', '세기 화면이 열려 있는 동안')),
            value: settings.keepAwake,
            onChanged: (on) => set(settings.copyWith(keepAwake: on)),
          ),
          if (hasVolumeKeys)
            SwitchListTile(
              title: Text(t('Count with volume buttons', '볼륨 버튼으로 세기')),
              subtitle: Text(t('Up adds, down subtracts', '올림은 더하기, 내림은 빼기')),
              value: settings.volumeKeys,
              onChanged: (on) => set(settings.copyWith(volumeKeys: on)),
            ),
          const Divider(),
          ListTile(
            title: Text(t('Source code', '소스 코드')),
            subtitle: const Text(AppInfo.sourceUrl),
            onTap: () => _open(context, Uri.parse(AppInfo.sourceUrl)),
          ),
          ListTile(
            title: Text(t('More open-source apps', '다른 오픈소스 앱')),
            subtitle: const Text(AppInfo.organizationUrl),
            onTap: () => _open(context, Uri.parse(AppInfo.organizationUrl)),
          ),
          ListTile(
            title: Text(t('Contact', '문의')),
            subtitle: const Text(AppInfo.supportEmail),
            onTap: () => _open(
              context,
              Uri(
                scheme: 'mailto',
                path: AppInfo.supportEmail,
                query: 'subject=${Uri.encodeComponent(name)}',
              ),
            ),
          ),
          ListTile(
            title: Text(t('Open-source licenses', '오픈소스 라이선스')),
            onTap: () =>
                showLicensePage(context: context, applicationName: name),
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(uri.scheme == 'mailto' ? uri.path : '$uri')),
      );
    }
  }
}
