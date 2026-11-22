import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'document_detail_screen.dart';
import 'document_repository.dart';

/// Implementasi nyata SCR-019 (Document List).
class DocumentListScreen extends StatefulWidget {
  const DocumentListScreen({super.key});

  @override
  State<DocumentListScreen> createState() => _DocumentListScreenState();
}

class _DocumentListScreenState extends State<DocumentListScreen> {
  final _repo = DocumentRepository();
  final _tabs = const ['Semua', 'uploaded', 'completed', 'failed'];
  final _tabLabels = const ['Semua', 'Belum dibubuhi', 'Selesai', 'Gagal'];
  int _activeTab = 0;
  List<dynamic> _documents = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final status = _tabs[_activeTab] == 'Semua' ? null : _tabs[_activeTab];
      final docs = await _repo.list(status: status);
      setState(() => _documents = docs);
    } catch (_) {
      setState(() => _documents = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text('Dokumen', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final active = i == _activeTab;
                return GestureDetector(
                  onTap: () {
                    setState(() => _activeTab = i);
                    _load();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : Colors.white,
                      border: Border.all(color: active ? AppColors.primary : AppColors.border),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(_tabLabels[i], style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.textSecondary)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _documents.isEmpty
                    ? const Center(child: Text('Belum ada dokumen', style: TextStyle(color: AppColors.textSecondary)))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _documents.length,
                        itemBuilder: (context, i) {
                          final d = _documents[i] as Map<String, dynamic>;
                          return _docCard(d);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _docCard(Map<String, dynamic> d) {
    final status = d['status'] as String;
    final badge = _badgeFor(status);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => DocumentDetailScreen(documentId: d['id'] as String)));
        if (mounted) _load();
      },
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Container(
            width: 42, height: 52,
            decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(7)),
            child: const Icon(Icons.description_outlined, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d['file_name'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text('${d['page_count']} halaman', style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                badge,
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
      ),
    );
  }

  Widget _badgeFor(String status) {
    Color color; Color bg; String label; IconData icon;
    switch (status) {
      case 'completed':
        color = AppColors.success; bg = AppColors.successTint; label = 'Selesai'; icon = Icons.check_circle; break;
      case 'failed':
      case 'rejected':
        color = AppColors.error; bg = AppColors.errorTint; label = 'Gagal'; icon = Icons.cancel; break;
      case 'stamping_in_progress':
        color = AppColors.info; bg = AppColors.infoTint; label = 'Diproses'; icon = Icons.access_time_filled; break;
      default:
        color = AppColors.warning; bg = AppColors.warningTint; label = 'Belum dibubuhi'; icon = Icons.description_outlined;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }
}
