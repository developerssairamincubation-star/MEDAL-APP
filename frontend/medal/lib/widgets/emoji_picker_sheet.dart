// lib/widgets/emoji_picker_sheet.dart
// Small built-in emoji picker (no extra package): category tabs + a tappable grid.
// showEmojiPicker returns the chosen emoji, or null when dismissed.

import 'package:flutter/material.dart';

const Map<String, List<String>> _emojiCategories = {
  '😀': [
    '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '🙂', '🙃', '😉', '😊', '😇', '🥰', '😍', '🤩',
    '😘', '😋', '😛', '😜', '🤪', '🤔', '🤨', '😐', '😑', '😶', '🙄', '😏', '😣', '😥', '😮', '😴',
    '😌', '😔', '😪', '🤤', '😷', '🤒', '🤕', '🤢', '🤮', '🥵', '🥶', '😵', '🤯', '😎', '🤓', '🧐',
    '😕', '😟', '🙁', '😮‍💨', '😲', '😳', '🥺', '😦', '😧', '😨', '😰', '😢', '😭', '😱', '😖', '😞',
    '😓', '😩', '😫', '🥱', '😤', '😡', '😠', '🤬', '😈', '💀', '💩', '🤡',
  ],
  '👍': [
    '👍', '👎', '👌', '✌️', '🤞', '🤟', '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️', '✋', '🤚', '🖐️',
    '👋', '🤝', '🙏', '💪', '👏', '🙌', '👐', '🤲', '✍️', '🙋', '🙅', '🙆', '🤷', '🤦', '🧑‍🤝‍🧑', '👀',
  ],
  '❤️': [
    '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍', '🤎', '💔', '❣️', '💕', '💞', '💓', '💗', '💖',
    '💘', '💝', '⭐', '🌟', '✨', '⚡', '🔥', '💥', '🎉', '🎊', '🏆', '🥇', '✅', '❌', '❗', '❓',
    '⚠️', '🚫', '💯', '🔔',
  ],
  '🏙️': [
    '🏠', '🏢', '🏫', '🏥', '🏙️', '🌆', '🌉', '🛣️', '🚦', '🚧', '🚗', '🚌', '🚑', '🚒', '🚓', '🚲',
    '🛵', '🏍️', '🚰', '💧', '🚽', '🗑️', '♻️', '🌳', '🌲', '🌿', '🌧️', '⛈️', '🌊', '☀️', '🌙', '💡',
    '🔌', '📢', '📍', '📷', '📝', '📌', '🔧', '🛠️', '🚯', '🐕', '🐀', '🦟',
  ],
};

Future<String?> showEmojiPicker(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _EmojiPickerSheet(),
  );
}

class _EmojiPickerSheet extends StatelessWidget {
  const _EmojiPickerSheet();

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.45;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: DefaultTabController(
          length: _emojiCategories.length,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              TabBar(
                indicatorColor: const Color(0xFF0467B6),
                tabs: [
                  for (final c in _emojiCategories.keys)
                    Tab(child: Text(c, style: const TextStyle(fontSize: 20))),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final emojis in _emojiCategories.values)
                      GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 48,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                        itemCount: emojis.length,
                        itemBuilder: (context, i) => InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => Navigator.pop(context, emojis[i]),
                          child: Center(
                            child: Text(emojis[i], style: const TextStyle(fontSize: 26)),
                          ),
                        ),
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
