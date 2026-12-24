import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../../../../core/crypto/e2ee_service.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../core/network/sync_service.dart';
import '../../../../core/security/biometric_service.dart';
import '../../../../core/security/media_path_guard.dart';

class PhotoMemoriesCard extends StatelessWidget {
  final List<String> images;
  final ValueChanged<List<String>> onImagesChanged;
  final bool readOnly;

  const PhotoMemoriesCard({
    super.key,
    required this.images,
    required this.onImagesChanged,
    this.readOnly = false,
  });

  Future<void> _pickPhoto(BuildContext context, ImageSource source) async {
    final picker = ImagePicker();
    try {
      if (source == ImageSource.gallery) {
        final remaining = 4 - images.length;
        if (remaining <= 0) return;

        final pickedFiles =
            await BiometricService.instance.runWithLockSuppressed(
          () => picker.pickMultiImage(
            limit: remaining,
            maxWidth: 1920,
            maxHeight: 1920,
            imageQuality: 85,
          ),
        );
        if (pickedFiles.isEmpty) return;

        final newPaths = <String>[];
        final appDir = await getApplicationDocumentsDirectory();
        final imgDir = Directory(p.join(appDir.path, 'entry_images'));
        if (!await imgDir.exists()) {
          await imgDir.create(recursive: true);
        }

        for (int i = 0;
            i < pickedFiles.length && (images.length + newPaths.length) < 4;
            i++) {
          final file = pickedFiles[i];
          final ext = p.extension(file.path).isNotEmpty
              ? p.extension(file.path)
              : '.jpg';
          final savedName =
              'img_${DateTime.now().microsecondsSinceEpoch}_$i$ext';
          final savedFile =
              await File(file.path).copy(p.join(imgDir.path, savedName));
          newPaths.add(savedFile.path);
        }

        if (newPaths.isNotEmpty) {
          onImagesChanged([...images, ...newPaths]);
        }
      } else {
        final pickedFile =
            await BiometricService.instance.runWithLockSuppressed(
          () => picker.pickImage(
            source: ImageSource.camera,
            maxWidth: 1920,
            maxHeight: 1920,
            imageQuality: 85,
          ),
        );
        if (pickedFile == null) return;

        final appDir = await getApplicationDocumentsDirectory();
        final imgDir = Directory(p.join(appDir.path, 'entry_images'));
        if (!await imgDir.exists()) {
          await imgDir.create(recursive: true);
        }

        final ext = p.extension(pickedFile.path).isNotEmpty
            ? p.extension(pickedFile.path)
            : '.jpg';
        final savedName = 'img_${DateTime.now().microsecondsSinceEpoch}$ext';
        final savedFile =
            await File(pickedFile.path).copy(p.join(imgDir.path, savedName));

        onImagesChanged([...images, savedFile.path]);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.entryFailedAddPhoto('$e'))),
        );
      }
    }
  }

  void _showAddPhotoSheet(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.entryAddMemoryPhoto,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: Text(l10n.entryTakePhotoCamera),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(context, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(l10n.entryChooseFromGallery),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(context, ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _removePhoto(int index) {
    final updated = List<String>.from(images);
    final removedPath = updated.removeAt(index);
    PhotoMemoryImage.evictFromCache(removedPath);
    if (MediaPathGuard.isRemoteImageRef(removedPath)) {
      // Sprint 3: Delete orphaned remote photo on server & purge local cached thumbnail
      SyncService.instance.deleteRemotePhoto(removedPath);
      final photoId = MediaPathGuard.extractValidatedPhotoId(removedPath);
      if (photoId != null) {
        MediaPathGuard.resolveEntryImagesDirPath().then((imgDirPath) {
          if (imgDirPath == null) return;
          final candidate = p.join(imgDirPath, '$photoId.jpg');
          if (!MediaPathGuard.isPathWithinEntryImages(candidate, imgDirPath))
            return;
          try {
            final f = File(candidate);
            if (f.existsSync()) f.deleteSync();
          } catch (_) {}
        });
      }
    } else {
      // C9: Only delete files strictly confined inside `<appDocs>/entry_images/`
      MediaPathGuard.resolveEntryImagesDirPath().then((imgDirPath) {
        if (imgDirPath == null) return;
        if (!MediaPathGuard.isPathWithinEntryImages(removedPath, imgDirPath))
          return;
        try {
          final f = File(p.canonicalize(removedPath));
          if (f.existsSync()) {
            f.deleteSync();
          }
        } catch (_) {}
      });
    }
    onImagesChanged(updated);
  }

  void _openFullPreview(BuildContext context, int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => _PhotoViewerScreen(
          images: images,
          initialIndex: initialIndex,
          onDelete: readOnly
              ? null
              : (idx) {
                  _removePhoto(idx);
                  Navigator.pop(ctx);
                },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.photo_camera_back_outlined,
                        size: 20, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      context.l10n.entryPhotosMemoriesTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${images.length}/4',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (images.isEmpty && !readOnly)
              InkWell(
                onTap: () => _showAddPhotoSheet(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 90,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                      style: BorderStyle.solid,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    color: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined,
                          color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        context.l10n.entryAddUpTo4Photos,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (images.isNotEmpty)
              SizedBox(
                height: 96,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount:
                      images.length + (!readOnly && images.length < 4 ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (ctx, index) {
                    if (!readOnly && index == images.length) {
                      // Add Button Slot
                      return InkWell(
                        onTap: () => _showAddPhotoSheet(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 86,
                          height: 96,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: colorScheme.outlineVariant),
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.25),
                          ),
                          child: Icon(Icons.add_a_photo_outlined,
                              color: colorScheme.primary),
                        ),
                      );
                    }

                    final imgPath = images[index];
                    return Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _openFullPreview(context, index),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 86,
                              height: 96,
                              child: PhotoMemoryImage(
                                imgPath: imgPath,
                                fit: BoxFit.cover,
                                cacheWidth: (96 *
                                        MediaQuery.devicePixelRatioOf(context))
                                    .round(),
                                errorWidget: Container(
                                  color: colorScheme.surfaceContainerHighest,
                                  child: const Icon(Icons.broken_image_rounded),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!readOnly)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => _removePhoto(index),
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black54,
                                ),
                                padding: const EdgeInsets.all(4),
                                child: const Icon(Icons.close,
                                    size: 14, color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PhotoViewerScreen extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final ValueChanged<int>? onDelete;

  const _PhotoViewerScreen({
    required this.images,
    required this.initialIndex,
    this.onDelete,
  });

  @override
  State<_PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<_PhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          '${_currentIndex + 1} / ${widget.images.length}',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          if (widget.onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              onPressed: () => widget.onDelete!(_currentIndex),
              tooltip: context.l10n.entryDeletePhotoTooltip,
            ),
        ],
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.images.length,
        onPageChanged: (idx) => setState(() => _currentIndex = idx),
        itemBuilder: (ctx, index) {
          return Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: PhotoMemoryImage(
                imgPath: widget.images[index],
                fit: BoxFit.contain,
                errorWidget: const Icon(
                  Icons.broken_image_rounded,
                  color: Colors.white54,
                  size: 64,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class PhotoMemoryImage extends StatefulWidget {
  final String imgPath;
  final BoxFit fit;
  final Widget? errorWidget;
  final int? cacheWidth;
  final http.Client? httpClient;

  const PhotoMemoryImage({
    super.key,
    required this.imgPath,
    this.fit = BoxFit.cover,
    this.errorWidget,
    this.cacheWidth,
    this.httpClient,
  });

  static final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  static const int _maxMemoryCacheEntries = 40;
  static bool _vaultListenerAttached = false;

  static void _ensureVaultCacheInvalidation() {
    if (_vaultListenerAttached) return;
    _vaultListenerAttached = true;
    E2eeService.instance.statusNotifier.addListener(() {
      if (E2eeService.instance.status != VaultStatus.unlocked) {
        _memoryCache.clear();
      }
    });
  }

  static void clearMemoryCache() {
    _memoryCache.clear();
  }

  static void evictFromCache(String imgPath) {
    _memoryCache.remove(imgPath.trim());
  }

  static void _putCache(String key, Uint8List bytes) {
    _memoryCache.remove(key);
    _memoryCache[key] = bytes;
    while (_memoryCache.length > _maxMemoryCacheEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  @override
  State<PhotoMemoryImage> createState() => _PhotoMemoryImageState();
}

class _PhotoMemoryImageState extends State<PhotoMemoryImage> {
  Future<Uint8List?>? _bytesFuture;

  bool get _isRemote => MediaPathGuard.isRemoteImageRef(widget.imgPath);

  @override
  void initState() {
    super.initState();
    PhotoMemoryImage._ensureVaultCacheInvalidation();
    E2eeService.instance.statusNotifier.addListener(_onVaultStatusChanged);
    _bytesFuture = _resolvePhotoBytes();
  }

  @override
  void dispose() {
    E2eeService.instance.statusNotifier.removeListener(_onVaultStatusChanged);
    super.dispose();
  }

  void _onVaultStatusChanged() {
    if (!mounted) return;
    setState(() {
      _bytesFuture = _resolvePhotoBytes();
    });
  }

  @override
  void didUpdateWidget(covariant PhotoMemoryImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imgPath != widget.imgPath) {
      _bytesFuture = _resolvePhotoBytes();
    }
  }

  Future<Uint8List?> _resolvePhotoBytes() async {
    final cacheKey = widget.imgPath.trim();
    if (cacheKey.isEmpty) return null;

    final cached = PhotoMemoryImage._memoryCache[cacheKey];
    if (cached != null) return cached;

    if (!_isRemote) {
      // C9: Strictly confine local file reads to `<appDocs>/entry_images/`
      final imgDirPath = await MediaPathGuard.resolveEntryImagesDirPath();
      if (imgDirPath == null ||
          !MediaPathGuard.isPathWithinEntryImages(cacheKey, imgDirPath)) {
        return null;
      }
      final file = File(p.canonicalize(cacheKey));
      if (!await file.exists()) return null;
      try {
        final rawBytes = await file.readAsBytes();
        final clearBytes =
            await E2eeService.instance.decryptPhotoBytes(rawBytes);
        PhotoMemoryImage._putCache(cacheKey, clearBytes);
        return clearBytes;
      } catch (_) {
        return null;
      }
    }

    // Remote photo: check validated local cache first
    final photoId = MediaPathGuard.extractValidatedPhotoId(cacheKey);
    if (photoId != null) {
      try {
        final imgDirPath = await MediaPathGuard.resolveEntryImagesDirPath();
        if (imgDirPath != null) {
          final localCandidate = p.join(imgDirPath, '$photoId.jpg');
          if (MediaPathGuard.isPathWithinEntryImages(
              localCandidate, imgDirPath)) {
            final localFile = File(localCandidate);
            if (await localFile.exists()) {
              final rawBytes = await localFile.readAsBytes();
              final clearBytes =
                  await E2eeService.instance.decryptPhotoBytes(rawBytes);
              PhotoMemoryImage._putCache(cacheKey, clearBytes);
              return clearBytes;
            }
          }
        }
      } catch (_) {}
    }

    // Fetch via Authorization: Bearer header (NEVER `?access_token=` in URL!)
    final baseUrl = await SyncService.instance.getBaseUrl();
    if (baseUrl.trim().isEmpty ||
        !(await SyncService.instance.isBaseUrlAllowed(baseUrl))) {
      return null;
    }
    if (!MediaPathGuard.isAllowedRemoteImageUrl(cacheKey, baseUrl)) {
      return null;
    }

    final token = await SyncService.instance.getToken();
    var rootUrl = baseUrl.trim();
    while (rootUrl.endsWith('/')) {
      rootUrl = rootUrl.substring(0, rootUrl.length - 1);
    }
    if (rootUrl.endsWith('/api/v1')) {
      rootUrl = rootUrl.substring(0, rootUrl.length - 7);
    }

    final cleanedRef = MediaPathGuard.stripAccessTokenQuery(cacheKey);
    final fullUrl =
        cleanedRef.startsWith('http://') || cleanedRef.startsWith('https://')
            ? cleanedRef
            : '$rootUrl$cleanedRef';

    final client = widget.httpClient ?? http.Client();
    try {
      final res = await client.get(
        Uri.parse(fullUrl),
        headers: {
          if (token != null && token.trim().isNotEmpty)
            'Authorization': 'Bearer ${token.trim()}',
        },
      ).timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final clearBytes =
            await E2eeService.instance.decryptPhotoBytes(res.bodyBytes);
        PhotoMemoryImage._putCache(cacheKey, clearBytes);
        return clearBytes;
      }
    } catch (_) {
      return null;
    } finally {
      if (widget.httpClient == null) {
        client.close();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveCacheWidth = widget.cacheWidth;

    return FutureBuilder<Uint8List?>(
      future: _bytesFuture,
      builder: (ctx, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.photo_outlined)),
          );
        }
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: widget.fit,
            cacheWidth: effectiveCacheWidth,
            errorBuilder: (_, __, ___) =>
                widget.errorWidget ??
                const Center(child: Icon(Icons.broken_image_rounded)),
          );
        }

        return widget.errorWidget ??
            const Center(child: Icon(Icons.broken_image_rounded));
      },
    );
  }
}
