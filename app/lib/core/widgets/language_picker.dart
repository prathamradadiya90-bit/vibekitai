import 'package:flutter/material.dart';
import '../constants/writing_languages.dart';

Future<String?> chooseWritingLanguage(BuildContext context, String selected) {
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      var query = '';
      return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: FractionallySizedBox(
          heightFactor: .8,
          child: StatefulBuilder(builder: (context, update) {
            final matches = writingLanguages
                .where((name) =>
                    name.toLowerCase().contains(query.trim().toLowerCase()))
                .toList();
            return Column(children: [
              Text('Writing language',
                  style: Theme.of(context).textTheme.titleLarge),
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search languages'),
                    onChanged: (value) => update(() => query = value),
                  )),
              if (matches.isEmpty) const Text('No matching languages'),
              Expanded(
                  child: ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, i) {
                        final name = matches[i];
                        return ListTile(
                            title: Text(name),
                            selected: name == selected,
                            subtitle: name == 'Gujlish'
                                ? const Text(
                                    'Gujarati + English in Latin script')
                                : null,
                            trailing: name == selected
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () => Navigator.pop(context, name));
                      })),
            ]);
          }),
        ),
      );
    },
  );
}

class LanguagePicker extends StatelessWidget {
  final String selectedLanguage;
  final ValueChanged<String> onChanged;
  const LanguagePicker(
      {super.key, required this.selectedLanguage, required this.onChanged});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        icon: const Icon(Icons.translate_rounded, size: 18),
        label: Text(selectedLanguage),
        onPressed: () async {
          final language =
              await chooseWritingLanguage(context, selectedLanguage);
          if (context.mounted && language != null) onChanged(language);
        },
      );
}
