import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Tractor photos stored as compressed bytes in `tractor_photos/{id}`.
///
/// A tractor's `imageUrl` is either a normal https link or `photo:{id}`
/// pointing at one of these docs. Kept out of the tractor doc so tractor
/// lists stay small.
class TractorPhotoService {
  static const scheme = 'photo:';

  /// Firestore docs are capped at 1 MB; leave headroom for the other fields.
  static const maxBytes = 800 * 1024;

  static final Map<String, Future<Uint8List?>> _cache = {};

  final FirebaseFirestore _db;

  TractorPhotoService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  static bool isStoredPhoto(String imageUrl) => imageUrl.startsWith(scheme);

  CollectionReference<Map<String, dynamic>> get _photos => _db.collection('tractor_photos');

  /// Saves [bytes] and returns the `photo:{id}` reference to put in `imageUrl`.
  Future<String> upload(Uint8List bytes, String ownerId) async {
    final ref = _photos.doc();
    await ref.set({
      'ownerId': ownerId,
      'data': Blob(bytes),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _cache['$scheme${ref.id}'] = Future.value(bytes);
    return '$scheme${ref.id}';
  }

  /// Failed or missing loads aren't cached, so the photo is retried next time.
  Future<Uint8List?> load(String imageUrl) {
    return _cache[imageUrl] ??= _photos.doc(imageUrl.substring(scheme.length)).get().then(
      (doc) {
        final bytes = (doc.data()?['data'] as Blob?)?.bytes;
        if (bytes == null) _cache.remove(imageUrl);
        return bytes;
      },
      onError: (Object _) {
        _cache.remove(imageUrl);
        return null;
      },
    );
  }

  Future<void> delete(String imageUrl) async {
    if (!isStoredPhoto(imageUrl)) return;
    _cache.remove(imageUrl);
    await _photos.doc(imageUrl.substring(scheme.length)).delete();
  }
}
