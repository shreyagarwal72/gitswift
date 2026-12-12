import 'package:flutter/material.dart';
import '../ui/components.dart';
import '../ui/shell.dart';
import '../ui/tokens.dart';
import '../widgets/common.dart';

/// Shows a spinner while [load] runs, then the screen [builder] makes.
/// Used when a link needs data before its screen can open.
class LinkLoader<T> extends StatefulWidget {
  final String title;
  final Future<T> Function() load;
  final Widget Function(T data) builder;

  const LinkLoader({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
  });

  @override
  State<LinkLoader<T>> createState() => _LinkLoaderState<T>();
}

class _LinkLoaderState<T> extends State<LinkLoader<T>> {
  late Future<T> _future = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasData) return widget.builder(snapshot.data as T);
          return GsScaffold(
            title: widget.title,
            body: snapshot.hasError
                ? ListView(
                    padding: const EdgeInsets.all(Gs.l),
                    children: [
                      GsState(
                        friendlyError(snapshot.error),
                        onRetry: () =>
                            setState(() => _future = widget.load()),
                      ),
                    ],
                  )
                : const Center(child: GsSpinner(size: 32)),
          );
        },
      );
}
