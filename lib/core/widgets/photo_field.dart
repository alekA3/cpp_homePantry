// Передперегляд вибраного або збереженого фото у формах.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../cloud/media_provider.dart';

class PantryPhoto extends StatelessWidget {
  const PantryPhoto({
    super.key,
    this.selection,
    this.url,
    this.size = 84,
    this.icon = Icons.image_outlined,
  });
  final PhotoSelection? selection;
  final String? url;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(icon, size: size * .45);
    final selected = selection;
    final photo = url;
    final image = selected != null
        ? Image.memory(
            selected.bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          )
        : StoredPhoto(url: photo, fallback: fallback);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: SizedBox.square(dimension: size, child: image),
      ),
    );
  }
}

// Приватні файли читаються через поточний сеанс, без публічного URL.
class StoredPhoto extends StatelessWidget {
  const StoredPhoto({super.key, required this.url, required this.fallback});

  final String? url;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final reference = url?.trim();
    if (reference == null || reference.isEmpty) return fallback;
    final media = context.read<MediaProvider?>();
    if (media != null && media.isPrivatePhoto(reference)) {
      return _PrivatePhoto(
        key: ValueKey(reference),
        load: () => media.downloadPrivatePhoto(reference),
        fallback: fallback,
      );
    }
    return Image.network(
      reference,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _PrivatePhoto extends StatefulWidget {
  const _PrivatePhoto({super.key, required this.load, required this.fallback});
  final Future<Uint8List> Function() load;
  final Widget fallback;

  @override
  State<_PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<_PrivatePhoto> {
  late final _download = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _download,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) return widget.fallback;
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}

class PhotoField extends StatelessWidget {
  const PhotoField({
    super.key,
    this.selection,
    this.url,
    required this.onPick,
    required this.onRemove,
    this.progress,
  });
  final PhotoSelection? selection;
  final String? url;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;
  final double? progress;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PantryPhoto(selection: selection, url: url),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(
              selection != null || url != null
                  ? 'Замінити фото'
                  : 'Вибрати фото',
            ),
          ),
          if (selection != null || url != null)
            TextButton(onPressed: onRemove, child: const Text('Видалити фото')),
        ],
      ),
      if (progress != null)
        LinearProgressIndicator(
          value: progress == 0 ? null : progress,
          semanticsLabel: 'Завантаження фотографії',
        ),
    ],
  );
}
