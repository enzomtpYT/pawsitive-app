import 'package:flutter/material.dart';
import '../../../../core/network/sync_service.dart';

class CloudSyncScreen extends StatefulWidget {
  final VoidCallback onDataChanged;

  const CloudSyncScreen({
    super.key,
    required this.onDataChanged,
  });

  @override
  State<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends State<CloudSyncScreen> {
  final SyncService _syncService = SyncService.instance;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();

  bool _obscureToken = true;
  bool _isSyncing = false;
  String _syncStatus = 'Ready';
  int _lastSyncTs = 0;
  ServerCompatibilityResult? _compat;
  bool _checkingCompat = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final url = await _syncService.getBaseUrl();
    final token = await _syncService.getToken();
    final lastTs = await _syncService.getLastSync();
    if (!mounted) return;
    setState(() {
      _urlController.text = url;
      _tokenController.text = token ?? '';
      _lastSyncTs = lastTs;
    });
    _checkCompat();
  }

  Future<void> _checkCompat() async {
    if (!mounted) return;
    setState(() => _checkingCompat = true);
    final res = await _syncService.checkServerCompatibility();
    if (mounted) {
      setState(() {
        _compat = res;
        _checkingCompat = false;
      });
    }
  }

  Future<void> _saveCredentials() async {
    await _syncService.setBaseUrl(_urlController.text.trim());
    await _syncService.setToken(_tokenController.text.trim());
    await _checkCompat();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cloud Sync credentials saved')),
      );
    }
  }

  Future<void> _triggerSync({bool forceFull = false}) async {
    final url = _urlController.text.trim();
    final token = _tokenController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Server URL first.')),
      );
      return;
    }
    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Auth Token / API Key.')),
      );
      return;
    }

    await _syncService.setBaseUrl(url);
    await _syncService.setToken(token);

    setState(() {
      _isSyncing = true;
      _syncStatus = forceFull ? 'Running full sync...' : 'Syncing delta...';
    });

    try {
      final result = await _syncService.syncNow(forceFullSync: forceFull);
      final lastTs = await _syncService.getLastSync();
      if (!mounted) return;
      setState(() {
        _isSyncing = false;
        _lastSyncTs = lastTs;
        _syncStatus = result.success ? 'Sync complete' : 'Sync failed';
      });
      if (result.success) {
        widget.onDataChanged();
        await _checkCompat();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                forceFull
                    ? 'Full sync complete! All entries and settings synchronized.'
                    : 'Sync successful! Entries updated.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _syncStatus = 'Error: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  String _formatLastSync(int ts) {
    if (ts <= 0) return 'Never synced';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Cloud Sync')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Connection Status Banner Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_compat?.reachable == true ? Colors.green : scheme.primary)
                          .withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _compat?.reachable == true
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_outlined,
                      color: _compat?.reachable == true ? Colors.green : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _compat?.reachable == true
                              ? 'Connected · Server v${_compat!.serverVersion}'
                              : 'Local / Offline',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Last sync: ${_formatLastSync(_lastSyncTs)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: _checkingCompat
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    onPressed: _checkingCompat ? null : _checkCompat,
                    tooltip: 'Test server health',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Endpoint & Token Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Server Configuration',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Server URL',
                      hintText: 'https://pawsitive.yourdomain.com',
                      prefixIcon: const Icon(Icons.dns_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _tokenController,
                    obscureText: _obscureToken,
                    decoration: InputDecoration(
                      labelText: 'Personal Access Token (paw_pat_...)',
                      prefixIcon: const Icon(Icons.vpn_key_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscureToken = !_obscureToken),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSyncing ? null : _saveCredentials,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('Save'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isSyncing ? null : () => _triggerSync(forceFull: false),
                          icon: _isSyncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: const Text('Sync Now'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _isSyncing ? null : () => _triggerSync(forceFull: true),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: const Text('Force Full Re-Sync'),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _syncStatus,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _syncStatus.contains('complete')
                          ? Colors.green
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
