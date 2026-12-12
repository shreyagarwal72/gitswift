import 'detail_screen.dart' show openUrl;
import 'package:flutter/material.dart';
import '../ui/components.dart';
import '../ui/icons.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

typedef LinkItem = ({String title, String subtitle, String url});

/// A titled list whose rows open on github.com.
class LinkListScreen extends StatelessWidget {
  final String title;
  final GsGlyph glyph;
  final Future<List<LinkItem>> items;
  const LinkListScreen(
      {super.key,
      required this.title,
      required this.glyph,
      required this.items});

  @override
  Widget build(BuildContext context) => GsScaffold(
        title: title,
        body: FutureBuilder<List<LinkItem>>(
          future: items,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: GsSpinner(size: 32));
            }
            final list = snapshot.data ?? [];
            return ListView(
              padding: const EdgeInsets.all(Gs.l),
              children: [
                if (snapshot.hasError)
                  GsState(friendlyError(snapshot.error))
                else if (list.isEmpty)
                  const GsState('Nothing here yet')
                else
                  GsGroup(children: [
                    for (final i in list)
                      GsRow(
                        glyph: glyph,
                        title: i.title,
                        subtitle: i.subtitle,
                        onTap: () => openUrl(i.url),
                      ),
                  ]),
              ],
            );
          },
        ),
      );
}
