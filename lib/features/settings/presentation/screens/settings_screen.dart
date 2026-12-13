import 'package:flutter/material.dart';
import '../../../../core/services/audio_settings.dart';

import '../../../../core/widgets/game_background.dart';
import '../../../../core/widgets/game_close_button.dart';
import '../../../../core/widgets/glass_panel.dart';
import '../../../../core/routes/app_routes.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double musicVolume = AudioSettings.effectiveMusicVolume;
  bool soundEffects = AudioSettings.media.value;
  bool vibration = false;

  Widget toggleRow({
    required String label,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, size: 17, color: const Color(0xFFFF8500)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: const Color(0xFFFF8500),
          activeTrackColor: const Color(0xFF7A3C0A),
          inactiveThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFF30251B),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: Stack(
          children: [
            Positioned(
              left: 18,
              top: 18,
              child: GameCloseButton(
                onTap: Navigator.of(context).pop,
              ),
            ),
            Center(
              child: GlassPanel(
                width: 600,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('SETTINGS',
                        style: TextStyle(
                            fontFamily: 'Dirty Brush',
                            fontSize: 27,
                            color: Color(0xFFFF8500))),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              const Text('GAME',
                                  style: TextStyle(
                                      color: Color(0xFFFF8500),
                                      fontFamily: 'Dirty Brush',
                                      fontSize: 17)),
                              Row(children: [
                                const Icon(Icons.music_note, size: 17, color: Color(0xFFFF8500)),
                                const SizedBox(width: 9),
                                const Expanded(
                                    child: Text('MUSIC',
                                        style: TextStyle(
                                            color: Colors.white, fontSize: 14,
                                            fontWeight: FontWeight.bold))),
                                Text('${(musicVolume * 100).round()}%'),
                              ]),
                              Slider(
                                value: musicVolume,
                                activeColor: const Color(0xFFFF8500),
                                inactiveColor: const Color(0xFF70401F),
                                label: '${(musicVolume * 100).round()}%',
                                semanticFormatterCallback: (value) =>
                                    'Music volume ${(value * 100).round()} percent',
                                onChanged: (value) {
                                  setState(() => musicVolume = value);
                                  AudioSettings.setMusicVolume(value);
                                },
                              ),
                              toggleRow(
                                label: 'Sound effects',
                                icon: Icons.volume_up_outlined,
                                value: soundEffects,
                                onChanged: (value) {
                                  setState(() => soundEffects = value);
                                  AudioSettings.setMedia(value);
                                },
                              ),
                              toggleRow(
                                label: 'Vibration',
                                icon: Icons.vibration,
                                value: vibration,
                                onChanged: (value) {
                                  setState(() {
                                    vibration = value;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 28),
                        Expanded(
                            child: Column(children: [
                          const Text('ACCOUNT & ABOUT',
                              style: TextStyle(
                                  color: Color(0xFFFF8500),
                                  fontFamily: 'Dirty Brush',
                                  fontSize: 17)),
                          _settingsLink(
                              'Account settings',
                              Icons.manage_accounts_outlined,
                              AppRoutes.generalSettings),
                          _settingsLink('Profile', Icons.person_outline,
                              AppRoutes.profile),
                          _settingsLink('How to play', Icons.menu_book_outlined,
                              AppRoutes.gameTutorial),
                          _settingsLink('Privacy policy', Icons.shield_outlined,
                              AppRoutes.privacy),
                          _settingsLink('Terms of service',
                              Icons.description_outlined, AppRoutes.terms),
                        ])),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingsLink(String label, IconData icon, String route) => InkWell(
        onTap: () => Navigator.pushNamed(context, route),
        child: SizedBox(
          height: 31,
          child: Row(children: [
            Icon(icon, size: 17, color: const Color(0xFFFF8500)),
            const SizedBox(width: 9),
            Expanded(child: Text(label.toUpperCase(), maxLines: 1, style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.bold))),
            const Icon(Icons.chevron_right, size: 17, color: Color(0xFFFF8500)),
          ]),
        ),
      );
}
