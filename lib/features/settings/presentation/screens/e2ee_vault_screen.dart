import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../../../core/crypto/e2ee_service.dart';
import '../../../../core/network/sync_service.dart';

class E2eeVaultScreen extends StatefulWidget {
  final VoidCallback onDataChanged;

  const E2eeVaultScreen({
    super.key,
    required this.onDataChanged,
  });

  @override
  State<E2eeVaultScreen> createState() => _E2eeVaultScreenState();
}

class _E2eeVaultScreenState extends State<E2eeVaultScreen> {
  final SyncService _syncService = SyncService.instance;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refreshRegistry();
  }

  Future<void> _refreshRegistry() async {
    final url = await _syncService.getBaseUrl();
    final token = await _syncService.getToken();
    await E2eeService.instance.boot();
    if (url.isNotEmpty && token != null && token.isNotEmpty) {
      await E2eeService.instance.checkServerRegistry(baseUrl: url, token: token);
    }
  }

  Future<void> _runFullSyncAfterUnlock() async {
    setState(() => _busy = true);
    try {
      final res = await _syncService.syncNow(forceFullSync: true);
      if (res.success) widget.onDataChanged();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showEnableE2eeDialog() {
    final passController = TextEditingController();
    final confirmController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enable E2EE Vault'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose a strong passphrase (minimum 8 characters). '
              'Save this passphrase securely — the server cannot recover your journal without it or your recovery kit.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final p1 = passController.text;
              final p2 = confirmController.text;
              if (p1.length < 8) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Passphrase must be at least 8 characters')),
                );
                return;
              }
              if (p1 != p2) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Passphrases do not match')),
                );
                return;
              }
              Navigator.pop(ctx);
              setState(() => _busy = true);
              try {
                await _syncService.enableJournalEncryption(p1);
                if (mounted) {
                  widget.onDataChanged();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('E2EE Vault created and synced!')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to enable vault: $e')),
                  );
                }
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
            child: const Text('Enable'),
          ),
        ],
      ),
    ).whenComplete(() {
      passController.clear();
      confirmController.clear();
      passController.dispose();
      confirmController.dispose();
    });
  }

  void _showUnlockE2eeDialog() {
    final passController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlock E2EE Vault'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter your vault passphrase to unlock your journal on this device:'),
            const SizedBox(height: 16),
            TextField(
              controller: passController,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final p = passController.text;
              if (p.isEmpty) return;
              Navigator.pop(ctx);
              final url = await _syncService.getBaseUrl();
              final token = (await _syncService.getToken()) ?? '';
              final ok = await E2eeService.instance.unlockWithPassphrase(
                baseUrl: url,
                token: token,
                passphrase: p,
              );
              if (!mounted) return;
              if (ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Vault unlocked! Synchronizing...')),
                );
                await _runFullSyncAfterUnlock();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Incorrect passphrase or unable to reach server')),
                );
              }
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    ).whenComplete(() {
      passController.clear();
      passController.dispose();
    });
  }

  void _showLinkE2eeDialog() {
    final kitController = TextEditingController();
    final passController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Link Vault with Recovery Kit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste your Recovery Kit JSON downloaded from the Web Dashboard or another device, and enter the vault passphrase:',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: kitController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Recovery Kit JSON',
                  hintText: '{"version": 1, "phrase": { ... }}',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Passphrase',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final kitJson = kitController.text.trim();
              final p = passController.text;
              if (kitJson.isEmpty || p.isEmpty) return;
              Navigator.pop(ctx);
              final ok = await E2eeService.instance.unlockWithRecoveryKit(
                recoveryKitJson: kitJson,
                passphrase: p,
              );
              if (!mounted) return;
              if (ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Vault linked and unlocked! Syncing...')),
                );
                await _runFullSyncAfterUnlock();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Failed to unlock with provided kit/passphrase')),
                );
              }
            },
            child: const Text('Link & Unlock'),
          ),
        ],
      ),
    ).whenComplete(() {
      kitController.clear();
      passController.clear();
      kitController.dispose();
      passController.dispose();
    });
  }

  Future<void> _showRecoveryKitDialog() async {
    final url = await _syncService.getBaseUrl();
    final token = (await _syncService.getToken()) ?? '';
    try {
      var normalizedBase = url.trim();
      while (normalizedBase.endsWith('/')) {
        normalizedBase = normalizedBase.substring(0, normalizedBase.length - 1);
      }
      if (normalizedBase.endsWith('/api/v1')) {
        normalizedBase = normalizedBase.substring(0, normalizedBase.length - 7);
      }
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final slots = (data['slots'] as List<dynamic>?) ?? [];
        final phraseSlot = slots.firstWhere((s) => s['slot'] == 'phrase', orElse: () => null);
        if (phraseSlot != null) {
          final kit = {
            'version': 1,
            'created_at': DateTime.now().millisecondsSinceEpoch,
            'kdf': 'PBKDF2-SHA-256',
            'iterations': (phraseSlot['data']['iterations'] as num?)?.toInt() ?? 650000,
            'phrase': phraseSlot['data'],
          };
          final kitStr = const JsonEncoder.withIndent('  ').convert(kit);
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Recovery Kit'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Save this JSON snippet in a password manager or secure notes:'),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SelectableText(
                        kitStr,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy JSON'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: kitStr));
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Recovery kit copied to clipboard')),
                    );
                  },
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load recovery kit from server')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('End-to-End Encryption')),
      body: ValueListenableBuilder<VaultStatus>(
        valueListenable: E2eeService.instance.statusNotifier,
        builder: (context, status, _) {
          final isUnlocked = status == VaultStatus.unlocked;
          final isLocked = status == VaultStatus.locked;

          final Color statusColor = isUnlocked
              ? Colors.green
              : isLocked
                  ? Colors.amber
                  : theme.colorScheme.onSurfaceVariant;
          final IconData statusIcon = isUnlocked
              ? Icons.verified_user_rounded
              : isLocked
                  ? Icons.lock_clock_rounded
                  : Icons.lock_open_rounded;
          final String statusTitle = isUnlocked
              ? 'Vault Unlocked & Active'
              : isLocked
                  ? 'Vault Locked'
                  : 'Vault Inactive';
          final String statusDesc = isUnlocked
              ? 'Zero-knowledge encryption (AES-256-GCM). Your journal notes, moods, photos, tags, categories, and reminders are encrypted on-device before syncing.'
              : isLocked
                  ? 'An E2EE vault exists on the server for your account, but is locked on this phone. Unlock with your passphrase to resume cloud sync.'
                  : 'End-to-End Encryption is not enabled yet. Enable it to wrap all synced journal data with a passphrase only you know.';

          return ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
            children: [
              if (_busy) const LinearProgressIndicator(),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(statusIcon, color: statusColor, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  statusTitle,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isUnlocked
                                      ? 'AES-256-GCM Active'
                                      : isLocked
                                          ? 'Requires Passphrase / Kit'
                                          : 'Plaintext Sync',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        statusDesc,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (!isUnlocked && !isLocked) ...[
                        FilledButton.icon(
                          icon: const Icon(Icons.shield_rounded),
                          label: const Text('Enable E2EE Vault'),
                          onPressed: _busy ? null : _showEnableE2eeDialog,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.vpn_key_rounded),
                          label: const Text('Link Existing Vault'),
                          onPressed: _busy ? null : _showLinkE2eeDialog,
                        ),
                      ] else if (isLocked) ...[
                        FilledButton.icon(
                          icon: const Icon(Icons.key_rounded),
                          label: const Text('Unlock Vault'),
                          onPressed: _busy ? null : _showUnlockE2eeDialog,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.vpn_key_rounded),
                          label: const Text('Unlock with Recovery Kit'),
                          onPressed: _busy ? null : _showLinkE2eeDialog,
                        ),
                      ] else ...[
                        OutlinedButton.icon(
                          icon: const Icon(Icons.file_download_outlined),
                          label: const Text('Export / View Recovery Kit'),
                          onPressed: _busy ? null : _showRecoveryKitDialog,
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          icon: const Icon(Icons.lock_outline_rounded),
                          label: const Text('Lock Vault on this Device'),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  await E2eeService.instance.lock();
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(content: Text('Vault locked on this device.')),
                                    );
                                  }
                                },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
