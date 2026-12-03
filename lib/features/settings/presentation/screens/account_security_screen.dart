import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/auth_api_service.dart';

class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  final AuthApiService _authApi = AuthApiService.instance;

  List<ApiTokenItem> _tokens = [];
  List<ActiveSessionItem> _sessions = [];
  bool _loadingTokens = true;
  bool _loadingSessions = true;
  String? _tokensError;
  String? _sessionsError;

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadTokens(), _loadSessions()]);
  }

  Future<void> _loadTokens() async {
    setState(() {
      _loadingTokens = true;
      _tokensError = null;
    });
    try {
      final list = await _authApi.listTokens();
      if (!mounted) return;
      setState(() {
        _tokens = list;
        _loadingTokens = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tokensError = e.toString().replaceFirst('Exception: ', '');
        _loadingTokens = false;
      });
    }
  }

  Future<void> _loadSessions() async {
    setState(() {
      _loadingSessions = true;
      _sessionsError = null;
    });
    try {
      final list = await _authApi.listSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loadingSessions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sessionsError = e.toString().replaceFirst('Exception: ', '');
        _loadingSessions = false;
      });
    }
  }

  String _formatTs(int? ms) {
    if (ms == null || ms <= 0) return 'Never';
    return DateFormat.yMMMd().add_Hm().format(DateTime.fromMillisecondsSinceEpoch(ms).toLocal());
  }

  void _showCreateTokenDialog() {
    final nameController = TextEditingController();
    final selectedScopes = <String>{'diary:sync'};
    int? expiryDays = 365;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('New Personal Access Token'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Token Label',
                  hintText: 'e.g. Pixel 9 Sync or Backup Script',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Permissions (Scopes)', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              for (final scope in AuthApiService.availableScopes)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(scope.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(scope.description, style: const TextStyle(fontSize: 11.5)),
                  value: selectedScopes.contains(scope.id),
                  onChanged: (checked) {
                    setDialogState(() {
                      if (checked == true) {
                        selectedScopes.add(scope.id);
                      } else {
                        selectedScopes.remove(scope.id);
                      }
                    });
                  },
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: expiryDays,
                decoration: InputDecoration(
                  labelText: 'Expiration',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 days')),
                  DropdownMenuItem(value: 90, child: Text('90 days')),
                  DropdownMenuItem(value: 365, child: Text('1 year')),
                  DropdownMenuItem(value: null, child: Text('Never expires')),
                ],
                onChanged: (val) => setDialogState(() => expiryDays = val),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty || selectedScopes.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Enter a label and choose at least one scope.')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                try {
                  final created = await _authApi.createToken(
                    name: name,
                    scopes: selectedScopes.toList(),
                    expiresInDays: expiryDays,
                  );
                  if (!mounted) return;
                  await _loadTokens();
                  if (!mounted) return;
                  _showCreatedTokenDialog(created);
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Token creation failed: $e')),
                  );
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    ).whenComplete(() => nameController.dispose());
  }

  void _showCreatedTokenDialog(CreatedApiToken created) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Token Created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Copy this token now — for your security it will never be shown again:',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                created.rawToken,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Token'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: created.rawToken));
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Token copied to clipboard')),
              );
            },
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRevokeToken(ApiTokenItem tokenItem) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Revoke "${tokenItem.name}"?'),
        content: const Text(
          'Any device or script using this Personal Access Token will immediately lose access.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await _authApi.revokeToken(tokenItem.id);
    if (!mounted) return;
    if (ok) {
      await _loadTokens();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Revoked token "${tokenItem.name}"')),
        );
      }
    }
  }

  Future<void> _confirmRevokeAllSessions() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke All Active Sessions?'),
        content: const Text(
          'This signs out all browser and mobile OAuth sessions immediately. Scoped Personal Access Tokens remain active until individually revoked.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Revoke All'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final count = await _authApi.revokeAllSessions();
      if (!mounted) return;
      await _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Revoked $count active session${count == 1 ? '' : 's'}.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to revoke sessions: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tokens & Sessions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh tokens and sessions',
            onPressed: _refreshAll,
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Personal Access Tokens Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Personal Access Tokens',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New Token'),
                        onPressed: _showCreateTokenDialog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loadingTokens)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_tokensError != null)
                    Text(
                      _tokensError!,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
                    )
                  else if (_tokens.isEmpty)
                    Text(
                      'No Personal Access Tokens created yet.',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    )
                  else
                    ..._tokens.map((t) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          t.isRevoked ? Icons.vpn_key_off_outlined : Icons.vpn_key_rounded,
                          color: t.isRevoked ? scheme.outline : scheme.primary,
                        ),
                        title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${t.tokenPrefix}… · ${t.scopes.join(', ')}\nLast used: ${_formatTs(t.lastUsedAt)}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        isThreeLine: true,
                        trailing: t.isRevoked
                            ? const Chip(label: Text('Revoked', style: TextStyle(fontSize: 11)))
                            : IconButton(
                                icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
                                tooltip: 'Revoke token',
                                onPressed: () => _confirmRevokeToken(t),
                              ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Active Sessions Card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Active Sessions',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      OutlinedButton.icon(
                        icon: Icon(Icons.logout_rounded, size: 16, color: scheme.error),
                        label: Text('Revoke All', style: TextStyle(color: scheme.error)),
                        onPressed: _loadingSessions ? null : _confirmRevokeAllSessions,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loadingSessions)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_sessionsError != null)
                    Text(
                      _sessionsError!,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
                    )
                  else if (_sessions.isEmpty)
                    Text(
                      'No active refresh sessions reported.',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    )
                  else
                    ..._sessions.map((s) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.devices_rounded, color: scheme.primary),
                        title: Text(
                          s.clientId?.isNotEmpty == true ? s.clientId! : s.tokenClass,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Created: ${_formatTs(s.createdAt)}\nExpires: ${_formatTs(s.expiresAt)}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        isThreeLine: true,
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
