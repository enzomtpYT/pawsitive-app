import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/l10n_context.dart';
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

  String _formatTs(BuildContext context, int? ms) {
    if (ms == null || ms <= 0) return context.l10n.setASecNever;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return DateFormat.yMMMd(locale)
        .add_Hm()
        .format(DateTime.fromMillisecondsSinceEpoch(ms).toLocal());
  }

  String _localizedScopeLabel(
      BuildContext context, String scopeId, String fallback) {
    switch (scopeId) {
      case 'diary:sync':
        return context.l10n.setAScopeDiarySyncLabel;
      case 'diary:read':
        return context.l10n.setAScopeDiaryReadLabel;
      case 'telemetry:write':
        return context.l10n.setAScopeTelemetryWriteLabel;
      case 'telemetry:read':
        return context.l10n.setAScopeTelemetryReadLabel;
      case 'backup:export':
        return context.l10n.setAScopeBackupExportLabel;
      case '*':
        return context.l10n.setAScopeFullAccessLabel;
      default:
        return fallback;
    }
  }

  String _localizedScopeDesc(
      BuildContext context, String scopeId, String fallback) {
    switch (scopeId) {
      case 'diary:sync':
        return context.l10n.setAScopeDiarySyncDesc;
      case 'diary:read':
        return context.l10n.setAScopeDiaryReadDesc;
      case 'telemetry:write':
        return context.l10n.setAScopeTelemetryWriteDesc;
      case 'telemetry:read':
        return context.l10n.setAScopeTelemetryReadDesc;
      case 'backup:export':
        return context.l10n.setAScopeBackupExportDesc;
      case '*':
        return context.l10n.setAScopeFullAccessDesc;
      default:
        return fallback;
    }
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
          title: Text(ctx.l10n.setASecNewPatTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: ctx.l10n.setASecTokenLabel,
                  hintText: ctx.l10n.setASecTokenHint,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                ctx.l10n.setASecPermissionsScopes,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              for (final scope in AuthApiService.availableScopes)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _localizedScopeLabel(ctx, scope.id, scope.label),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _localizedScopeDesc(ctx, scope.id, scope.description),
                    style: const TextStyle(fontSize: 11.5),
                  ),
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
                  labelText: ctx.l10n.setASecExpiration,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                items: [
                  DropdownMenuItem(
                      value: 30, child: Text(ctx.l10n.setASecExpiry30Days)),
                  DropdownMenuItem(
                      value: 90, child: Text(ctx.l10n.setASecExpiry90Days)),
                  DropdownMenuItem(
                      value: 365, child: Text(ctx.l10n.setASecExpiry1Year)),
                  DropdownMenuItem(
                      value: null, child: Text(ctx.l10n.setASecExpiryNever)),
                ],
                onChanged: (val) => setDialogState(() => expiryDays = val),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.l10n.cancel)),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty || selectedScopes.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(ctx.l10n.setASecEnterLabelAndScope)),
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
                    SnackBar(
                        content:
                            Text(context.l10n.setASecTokenCreateFailed('$e'))),
                  );
                }
              },
              child: Text(ctx.l10n.setASecCreate),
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
        title: Text(ctx.l10n.setASecTokenCreatedTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ctx.l10n.setASecTokenCreatedDesc),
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
            label: Text(ctx.l10n.setASecCopyToken),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: created.rawToken));
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(ctx.l10n.setASecTokenCopied)),
              );
            },
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.setASecDone),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRevokeToken(ApiTokenItem tokenItem) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.setASecRevokeTokenTitle(tokenItem.name)),
        content: Text(ctx.l10n.setASecRevokeTokenDesc),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.setASecRevoke),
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
          SnackBar(
              content: Text(context.l10n.setASecTokenRevoked(tokenItem.name))),
        );
      }
    }
  }

  Future<void> _confirmRevokeAllSessions() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.setASecRevokeAllTitle),
        content: Text(ctx.l10n.setASecRevokeAllDesc),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.setASecRevokeAll),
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
          SnackBar(
              content: Text(context.l10n.setASecRevokedSessionsCount(count))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setASecRevokeSessionsFailed('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.setASecScreenTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.l10n.setASecRefreshTooltip,
            onPressed: _refreshAll,
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Personal Access Tokens Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.setASecPatsTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(context.l10n.setASecNewTokenButton),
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
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.error),
                    )
                  else if (_tokens.isEmpty)
                    Text(
                      context.l10n.setASecNoTokens,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    )
                  else
                    ..._tokens.map((t) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          t.isRevoked
                              ? Icons.vpn_key_off_outlined
                              : Icons.vpn_key_rounded,
                          color: t.isRevoked ? scheme.outline : scheme.primary,
                        ),
                        title: Text(t.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          context.l10n.setASecTokenSubtitle(
                            t.tokenPrefix,
                            t.scopes.join(', '),
                            _formatTs(context, t.lastUsedAt),
                          ),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        isThreeLine: true,
                        trailing: t.isRevoked
                            ? Chip(
                                label: Text(
                                  context.l10n.setASecRevokedChip,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              )
                            : IconButton(
                                icon: Icon(Icons.delete_outline_rounded,
                                    color: scheme.error),
                                tooltip: context.l10n.setASecRevokeTokenTooltip,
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
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.setASecActiveSessionsTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      OutlinedButton.icon(
                        icon: Icon(Icons.logout_rounded,
                            size: 16, color: scheme.error),
                        label: Text(
                          context.l10n.setASecRevokeAll,
                          style: TextStyle(color: scheme.error),
                        ),
                        onPressed:
                            _loadingSessions ? null : _confirmRevokeAllSessions,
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
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.error),
                    )
                  else if (_sessions.isEmpty)
                    Text(
                      context.l10n.setASecNoSessions,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    )
                  else
                    ..._sessions.map((s) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading:
                            Icon(Icons.devices_rounded, color: scheme.primary),
                        title: Text(
                          s.clientId?.isNotEmpty == true
                              ? s.clientId!
                              : s.tokenClass,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          context.l10n.setASecSessionSubtitle(
                            _formatTs(context, s.createdAt),
                            _formatTs(context, s.expiresAt),
                          ),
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
