// "Yeni sürüm hazır" kartı (ana ekranın üstünde) ve Ayarlar'daki sürüm satırı.
import 'package:material_ui/material_ui.dart';

import '../update.dart';
import 'common.dart';

class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        final u = updater;
        final show =
            u.available ||
            u.state == UpdateState.downloading ||
            u.state == UpdateState.installing ||
            (u.state == UpdateState.error &&
                u.latest.isNotEmpty &&
                isNewer(u.latest, u.current));
        if (!show) return const SizedBox.shrink();

        final downloading = u.state == UpdateState.downloading;
        final installing = u.state == UpdateState.installing;
        final error = u.state == UpdateState.error;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            decoration: BoxDecoration(
              color: AppColors.brand.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: AppColors.brand,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sistem M ${u.latest} hazır',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            installing
                                ? 'Android kurulum penceresinde Güncelle\'ye dokun.'
                                : downloading
                                ? 'İndiriliyor… %${u.percent}'
                                : error
                                ? u.message
                                : 'Şu an ${u.current} kullanıyorsun.',
                            style: TextStyle(
                              fontSize: 13,
                              color: error
                                  ? AppColors.warning
                                  : AppColors.textDim,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (!downloading && !installing)
                      FilledButton(
                        onPressed: u.install,
                        child: Text(error ? 'Yeniden dene' : 'Güncelle'),
                      ),
                  ],
                ),
                if (downloading) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: u.percent / 100,
                      minHeight: 5,
                      color: AppColors.brand,
                      backgroundColor: AppColors.surface,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Ayarlar → sürüm satırı.
class UpdateTile extends StatelessWidget {
  const UpdateTile({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        final u = updater;
        final sub = switch (u.state) {
          UpdateState.checking => 'Denetleniyor…',
          UpdateState.available => 'Yeni sürüm hazır: ${u.latest}',
          UpdateState.downloading => 'İndiriliyor… %${u.percent}',
          UpdateState.installing => 'Kurulum penceresi açıldı',
          UpdateState.none || UpdateState.error => u.message,
          UpdateState.idle => 'Yeni sürümler kendiliğinden denetlenir.',
        };
        return ListTile(
          leading: const Icon(Icons.system_update_outlined),
          title: Text('Sistem M ${u.current}'),
          subtitle: Text(
            sub,
            style: TextStyle(
              color: u.state == UpdateState.error
                  ? AppColors.warning
                  : u.available
                  ? AppColors.brand
                  : AppColors.textDim,
            ),
          ),
          trailing: u.available
              ? FilledButton(
                  onPressed: u.busy ? null : u.install,
                  child: const Text('Güncelle'),
                )
              : OutlinedButton(
                  onPressed: u.busy ? null : () => u.check(manual: true),
                  child: const Text('Denetle'),
                ),
        );
      },
    );
  }
}
