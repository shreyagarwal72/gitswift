import 'package:flutter/widgets.dart';
import '../ui/surface.dart';
import '../services/net_util.dart';
import '../services/offline_queue.dart';
import '../ui/tokens.dart';

/// Shown while saved copies are on screen or changes are waiting to sync.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([offlineNow, OfflineSync.instance]),
        builder: (context, _) {
          final pending = OfflineSync.instance.pendingCount;
          final rejected = OfflineSync.instance.rejectedCount;
          if (!offlineNow.value && pending == 0 && rejected == 0) {
            return const SizedBox.shrink();
          }
          final g = Gs.of(context);
          final text = [
            if (offlineNow.value) 'Offline: showing saved data',
            if (pending > 0) '$pending change${pending == 1 ? '' : 's'} pending',
            if (rejected > 0)
              '$rejected saved change${rejected == 1 ? '' : 's'} refused by GitHub (tap to hide)',
          ].join(' · ');
          return SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              child: GsSurface(
                color: g.sunken,
                borderRadius: BorderRadius.circular(Gs.radius),
                child: GestureDetector(
                  onTap: rejected > 0
                      ? OfflineSync.instance.dismissRejected
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(Gs.s),
                    child: Text(text,
                        textAlign: TextAlign.center, style: g.caption),
                  ),
                ),
              ),
            ),
          );
        },
      );
}
