import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../../../../core/network/sync_service.dart';
import '../../../../core/security/biometric_service.dart';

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

        final pickedFiles = await BiometricService.instance.runWithLockSuppressed(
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

        for (int i = 0; i < pickedFiles.length && (images.length + newPaths.length) < 4; i++) {
          final file = pickedFiles[i];
          final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.jpg';
          final savedName = 'img_${DateTime.now().microsecondsSinceEpoch}_$i$ext';
          final savedFile = await File(file.path).copy(p.join(imgDir.path, savedName));
          newPaths.add(savedFile.path);
        }

        if (newPaths.isNotEmpty) {
          onImagesChanged([...images, ...newPaths]);
        }
      } else {
        final pickedFile = await BiometricService.instance.runWithLockSuppressed(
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

        final ext = p.extension(pickedFile.path).isNotEmpty ? p.extension(pickedFile.path) : '.jpg';
        final savedName = 'img_${DateTime.now().microsecondsSinceEpoch}$ext';
        final savedFile = await File(pickedFile.path).copy(p.join(imgDir.path, savedName));

        onImagesChanged([...images, savedFile.path]);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add photo: $e')),
        );
      }
    }
  }

  void _showAddPhotoSheet(BuildContext context) {
    final theme = Theme.of(context);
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
                'Add Memory Photo',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: const Text('Take Photo (Camera)'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(context, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from Gallery'),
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
    try {
      final f = File(removedPath);
      if (f.existsSync()) {
        f.deleteSync();
      }
    } catch (_) {}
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
                    Icon(Icons.photo_camera_back_outlined, size: 20, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      'Photos & Memories',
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
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.2),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Add up to 4 photos to this day',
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
                  itemCount: images.length + (!readOnly && images.length < 4 ? 1 : 0),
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
                            border: Border.all(color: colorScheme.outlineVariant),
                            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
                          ),
                          child: Icon(Icons.add_a_photo_outlined, color: colorScheme.primary),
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
                                cacheWidth: (96 * MediaQuery.devicePixelRatioOf(context)).round(),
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
                                child: const Icon(Icons.close, size: 14, color: Colors.white),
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
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              onPressed: () => widget.onDelete!(_currentIndex),
              tooltip: 'Delete Photo',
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

  const PhotoMemoryImage({
    super.key,
    required this.imgPath,
    this.fit = BoxFit.cover,
    this.errorWidget,
    this.cacheWidth,
  });

  @override
  State<PhotoMemoryImage> createState() => _PhotoMemoryImageState();
}

class _PhotoMemoryImageState extends State<PhotoMemoryImage> {
  Future<Map<String, String?>>? _resolutionFuture;

  bool get _isRemote =>
      widget.imgPath.startsWith('/api/') ||
      widget.imgPath.startsWith('http://') ||
      widget.imgPath.startsWith('https://');

  @override
  void initState() {
    super.initState();
    _resolutionFuture = _resolvePhotoInfo();
  }

  @override
  void didUpdateWidget(covariant PhotoMemoryImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imgPath != widget.imgPath) {
      _resolutionFuture = _resolvePhotoInfo();
    }
  }

  Future<Map<String, String?>> _resolvePhotoInfo() async {
    if (!_isRemote) {
      final exists = await File(widget.imgPath).exists();
      return exists ? {'local_path': widget.imgPath} : {};
    }

    final photoId = widget.imgPath.split('/').last.split('?').first;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final localCandidate = p.join(appDir.path, 'entry_images', '$photoId.jpg');
      if (await File(localCandidate).exists()) {
        return {'local_path': localCandidate};
      }
    } catch (_) {}

    final baseUrl = await SyncService.instance.getBaseUrl();
    final token = await SyncService.instance.getToken();
    final rootUrl = baseUrl.endsWith('/api/v1')
        ? baseUrl.substring(0, baseUrl.length - 7)
        : baseUrl.endsWith('/api/v1/')
            ? baseUrl.substring(0, baseUrl.length - 8)
            : baseUrl;
    final sep = widget.imgPath.contains('?') ? '&' : '?';
    final tokenQuery = (token != null && token.isNotEmpty) ? '${sep}access_token=$token' : '';
    final fullUrl = widget.imgPath.startsWith('http')
        ? widget.imgPath
        : '$rootUrl${widget.imgPath}$tokenQuery';

    return {'url': fullUrl};
  }

  @override
  Widget build(BuildContext context) {
    final effectiveCacheWidth = widget.cacheWidth;

    return FutureBuilder<Map<String, String?>>(
      future: _resolutionFuture,
      builder: (ctx, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.photo_outlined)),
          );
        }
        final data = snapshot.data;
        final localPath = data?['local_path'];
        if (localPath != null) {
          return Image.file(
            File(localPath),
            fit: widget.fit,
            cacheWidth: effectiveCacheWidth,
            errorBuilder: (_, __, ___) =>
                widget.errorWidget ?? const Center(child: Icon(Icons.broken_image_rounded)),
          );
        }

        final url = data?['url'];
        if (url != null && url.isNotEmpty) {
          return Image.network(
            url,
            fit: widget.fit,
            cacheWidth: effectiveCacheWidth,
            errorBuilder: (_, __, ___) =>
                widget.errorWidget ?? const Center(child: Icon(Icons.broken_image_rounded)),
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return const Center(child: CircularProgressIndicator(strokeWidth: 2));
            },
          );
        }

        return widget.errorWidget ?? const Center(child: Icon(Icons.broken_image_rounded));
      },
    );
  }
}
