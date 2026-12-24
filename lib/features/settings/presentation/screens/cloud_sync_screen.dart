import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../core/network/auth_api_service.dart';
import '../../../../core/network/sync_service.dart';
import '../../../../core/wear/wear_companion_service.dart';
import 'account_security_screen.dart';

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
  bool _allowInsecureHttp = false;
  bool _isSyncing = false;
  _SyncState _syncState = _SyncState.ready;
  int _lastSyncTs = 0;
  ServerCompatibilityResult? _compat;
  bool _checkingCompat = false;

  @override
  void initState() {
    super.initState();
    _urlController.addListener(_onUrlChanged);
    _load();
  }

  void _onUrlChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _load() async {
    final url = await _syncService.getBaseUrl();
    final token = await _syncService.getToken();
    final lastTs = await _syncService.getLastSync();
    final allowInsecure = await _syncService.getAllowInsecureHttp();
    if (!mounted) return;
    setState(() {
      _urlController.text = url;
      _tokenController.text = token ?? '';
      _lastSyncTs = lastTs;
      _allowInsecureHttp = allowInsecure;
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

  bool _validateUrlOrNotify(String url) {
    if (url.isEmpty) return true;
    if (!SyncService.isValidServerUrl(url)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.setASyncInvalidUrl),
        ),
      );
      return false;
    }
    if (SyncService.isInsecureHttpUrl(url) && !_allowInsecureHttp) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.setASyncHttpsEnforced),
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _toggleAllowInsecureHttp(bool enabled) async {
    await _syncService.setAllowInsecureHttp(enabled);
    if (!mounted) return;
    setState(() => _allowInsecureHttp = enabled);
  }

  Future<void> _saveCredentials() async {
    final url = _urlController.text.trim();
    if (!_validateUrlOrNotify(url)) return;

    await _syncService.setAllowInsecureHttp(_allowInsecureHttp);
    await _syncService.setBaseUrl(url);
    await _syncService.setToken(_tokenController.text.trim());
    await _checkCompat();
    // Automatically mirror the server URL to any paired Wear OS watch over Bluetooth Data Layer
    await WearCompanionService.instance.syncServerConfigToWatch();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setASyncCredentialsSaved)),
      );
    }
  }

  Future<void> _triggerSync({bool forceFull = false}) async {
    final url = _urlController.text.trim();
    final token = _tokenController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setASyncEnterUrlFirst)),
      );
      return;
    }
    if (!_validateUrlOrNotify(url)) return;
    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setASyncEnterTokenFirst)),
      );
      return;
    }

    await _syncService.setAllowInsecureHttp(_allowInsecureHttp);
    await _syncService.setBaseUrl(url);
    await _syncService.setToken(token);

    setState(() {
      _isSyncing = true;
      _syncState = forceFull ? _SyncState.fullSyncing : _SyncState.deltaSyncing;
    });

    try {
      final result = await _syncService.syncNow(forceFullSync: forceFull);
      final lastTs = await _syncService.getLastSync();
      if (!mounted) return;
      setState(() {
        _isSyncing = false;
        _lastSyncTs = lastTs;
        _syncState = result.success ? _SyncState.complete : _SyncState.failed;
      });
      if (result.success) {
        widget.onDataChanged();
        await _checkCompat();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                forceFull
                    ? context.l10n.setASyncFullComplete
                    : context.l10n.setASyncDeltaComplete,
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _syncState = _SyncState.error;
        });
      }
    }
  }

  Future<void> _showOAuthPkceDialog() async {
    final url = _urlController.text.trim();
    if (url.isEmpty || !_validateUrlOrNotify(url)) {
      if (url.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.setASyncEnterUrlBeforeOAuth)),
        );
      }
      return;
    }

    await _syncService.setAllowInsecureHttp(_allowInsecureHttp);
    await _syncService.setBaseUrl(url);

    String selectedProvider = 'voidauth';
    OAuthStartResult? activeSession;
    final codeController = TextEditingController();
    bool busy = false;
    String? dialogError;

    if (!mounted) {
      codeController.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(ctx.l10n.setASyncOAuthTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedProvider,
                decoration: InputDecoration(
                  labelText: ctx.l10n.setASyncIdentityProvider,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                items: const [
                  DropdownMenuItem(
                      value: 'voidauth', child: Text('OIDC / VoidAuth')),
                  DropdownMenuItem(value: 'google', child: Text('Google')),
                  DropdownMenuItem(value: 'discord', child: Text('Discord')),
                ],
                onChanged: activeSession != null
                    ? null
                    : (val) {
                        if (val != null)
                          setDialogState(() => selectedProvider = val);
                      },
              ),
              const SizedBox(height: 12),
              if (activeSession == null)
                FilledButton.tonalIcon(
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.open_in_browser_rounded, size: 18),
                  label: Text(ctx.l10n.setASyncLaunchBrowser),
                  onPressed: busy
                      ? null
                      : () async {
                          setDialogState(() {
                            busy = true;
                            dialogError = null;
                          });
                          try {
                            final session =
                                await AuthApiService.instance.startOAuthFlow(
                              baseUrl: url,
                              provider: selectedProvider,
                            );
                            await AuthApiService.instance.openExternalBrowser(
                              session.authorizationUrl,
                            );
                            setDialogState(() {
                              activeSession = session;
                              busy = false;
                            });
                          } catch (e) {
                            setDialogState(() {
                              dialogError =
                                  e.toString().replaceFirst('Exception: ', '');
                              busy = false;
                            });
                          }
                        },
                )
              else ...[
                Text(
                  ctx.l10n.setASyncOAuthPasteDesc,
                  style: const TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: codeController,
                  decoration: InputDecoration(
                    labelText: ctx.l10n.setASyncCallbackLabel,
                    hintText: 'pawsitive://oauth/callback?code=...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
              if (dialogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  dialogError!,
                  style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.l10n.cancel)),
            if (activeSession != null)
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setDialogState(() {
                          busy = true;
                          dialogError = null;
                        });
                        try {
                          final ok = await AuthApiService.instance
                              .completeOAuthCallback(
                            baseUrl: url,
                            session: activeSession!,
                            codeOrCallbackUrl: codeController.text,
                          );
                          if (ok) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _load();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(
                                        context.l10n.setASyncOAuthSuccess)),
                              );
                            }
                          } else {
                            setDialogState(() {
                              dialogError = ctx.l10n.setASyncOAuthFailed;
                              busy = false;
                            });
                          }
                        } catch (e) {
                          setDialogState(() {
                            dialogError =
                                e.toString().replaceFirst('Exception: ', '');
                            busy = false;
                          });
                        }
                      },
                child: Text(ctx.l10n.setASyncCompleteSignIn),
              ),
          ],
        ),
      ),
    ).whenComplete(() {
      codeController.clear();
      codeController.dispose();
    });
  }

  Future<void> _showQuickLoginQrDialog() async {
    final payloadController = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(ctx.l10n.setASyncQuickLoginTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                ctx.l10n.setASyncQuickLoginDesc,
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: payloadController,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: ctx.l10n.setASyncQuickLoginLabel,
                  hintText:
                      'pawsitive://login?server=https://...&token=paw_pat_...',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorText!,
                  style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(ctx.l10n.cancel)),
            FilledButton(
              onPressed: () async {
                final parsed = AuthApiService.parseQuickLoginPayload(
                    payloadController.text);
                if (parsed == null) {
                  setDialogState(() {
                    errorText = ctx.l10n.setASyncQuickLoginInvalid;
                  });
                  return;
                }
                if (SyncService.isInsecureHttpUrl(parsed.serverUrl) &&
                    !_allowInsecureHttp) {
                  setDialogState(() {
                    errorText = ctx.l10n.setASyncQuickLoginInsecure;
                  });
                  return;
                }
                Navigator.pop(ctx);
                _urlController.text = parsed.serverUrl;
                _tokenController.text = parsed.token;
                await _saveCredentials();
              },
              child: Text(ctx.l10n.setASyncApply),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      payloadController.clear();
      payloadController.dispose();
    });
  }

  @override
  void dispose() {
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  String _formatLastSync(BuildContext context, int ts) {
    if (ts <= 0) return context.l10n.setASyncNeverSynced;
    final dt = DateTime.fromMillisecondsSinceEpoch(ts).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  String _localizedSyncStatus(BuildContext context) {
    switch (_syncState) {
      case _SyncState.ready:
        return context.l10n.setASyncStatusReady;
      case _SyncState.fullSyncing:
        return context.l10n.setASyncStatusFull;
      case _SyncState.deltaSyncing:
        return context.l10n.setASyncStatusDelta;
      case _SyncState.complete:
        return context.l10n.setASyncStatusComplete;
      case _SyncState.failed:
        return context.l10n.setASyncStatusFailed;
      case _SyncState.error:
        return context.l10n.setASyncStatusError;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isUsingInsecureHttp =
        SyncService.isInsecureHttpUrl(_urlController.text);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settingsCloudSync)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Connection Status Banner Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_compat?.reachable == true
                              ? Colors.green
                              : scheme.primary)
                          .withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _compat?.reachable == true
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_outlined,
                      color: _compat?.reachable == true
                          ? Colors.green
                          : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _compat?.reachable == true
                              ? context.l10n.setASyncConnectedServer(
                                  _compat!.serverVersion ?? '')
                              : context.l10n.setASyncLocalOffline,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.setASyncLastSync(
                              _formatLastSync(context, _lastSyncTs)),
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
                    tooltip: context.l10n.setASyncTestHealthTooltip,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (isUsingInsecureHttp || _allowInsecureHttp) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.amber.shade800, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isUsingInsecureHttp
                          ? context.l10n.setASyncCleartextWarning
                          : context.l10n.setASyncInsecureOptInInfo,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Endpoint & Token Card
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.setASyncServerConfig,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: context.l10n.setASyncServerUrlLabel,
                      hintText: 'https://pawsitive.yourdomain.com',
                      prefixIcon: const Icon(Icons.dns_outlined),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _tokenController,
                    obscureText: _obscureToken,
                    decoration: InputDecoration(
                      labelText: context.l10n.setASyncPatLabel,
                      prefixIcon: const Icon(Icons.vpn_key_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureToken
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureToken = !_obscureToken),
                      ),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      context.l10n.setASyncAllowInsecureTitle,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      context.l10n.setASyncAllowInsecureSubtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _allowInsecureHttp,
                    onChanged: _isSyncing ? null : _toggleAllowInsecureHttp,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSyncing ? null : _saveCredentials,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(context.l10n.save),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isSyncing
                              ? null
                              : () => _triggerSync(forceFull: false),
                          icon: _isSyncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: Text(context.l10n.setASyncNowButton),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed:
                        _isSyncing ? null : () => _triggerSync(forceFull: true),
                    icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: Text(context.l10n.setASyncForceFullButton),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSyncing ? null : _showOAuthPkceDialog,
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: const Text('OAuth2 PKCE'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _isSyncing ? null : _showQuickLoginQrDialog,
                          icon: const Icon(Icons.qr_code_scanner_rounded,
                              size: 18),
                          label: Text(context.l10n.setASyncQrQuickLoginButton),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _localizedSyncStatus(context),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _syncState == _SyncState.complete
                          ? Colors.green
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: Icon(Icons.security_rounded, color: scheme.primary),
              title: Text(
                context.l10n.setASyncPatsSessionsTitle,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(context.l10n.setASyncPatsSessionsSubtitle),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AccountSecurityScreen()),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

enum _SyncState { ready, fullSyncing, deltaSyncing, complete, failed, error }
