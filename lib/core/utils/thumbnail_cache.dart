import 'dart:async';
import '../../core/utils/embroidery_parser.dart';

/// Simple semaphore to limit concurrent isolate spawns.
/// With 500+ files, spawning an isolate per file simultaneously
/// thrashes the Dart VM. We cap at [maxConcurrent] at a time.
class Semaphore {
  final int maxConcurrent;
  int _current = 0;
  final Queue<Completer<void>> _waiters = Queue();

  Semaphore(this.maxConcurrent);

  Future<void> acquire() async {
    if (_current < maxConcurrent) {
      _current++;
      return;
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    await completer.future;
  }

  void release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeFirst();
      next.complete();
    } else {
      _current--;
    }
  }
}

// We need dart:collection Queue
class Queue<T> {
  final List<T> _list = [];
  void add(T item) => _list.add(item);
  T removeFirst() => _list.removeAt(0);
  bool get isNotEmpty => _list.isNotEmpty;
}

/// In-memory LRU cache for parsed embroidery patterns.
/// Stores up to [maxSize] entries — enough for a full gallery session
/// without re-parsing on scroll-back.
class ThumbnailCache {
  ThumbnailCache._();
  static final ThumbnailCache instance = ThumbnailCache._();

  static const int maxSize = 200;

  /// Max 3 concurrent parse isolates — prevents thread storm on 500+ files
  final Semaphore semaphore = Semaphore(3);

  final Map<String, EmbroideryPattern> _cache = {};
  final List<String> _order = []; // LRU tracking

  EmbroideryPattern? get(String path) {
    if (_cache.containsKey(path)) {
      // Move to end (most recently used)
      _order.remove(path);
      _order.add(path);
      return _cache[path];
    }
    return null;
  }

  void put(String path, EmbroideryPattern pattern) {
    if (_cache.containsKey(path)) {
      _order.remove(path);
    } else if (_cache.length >= maxSize) {
      // Evict least recently used
      final lru = _order.removeAt(0);
      _cache.remove(lru);
    }
    _cache[path] = pattern;
    _order.add(path);
  }

  void clear() {
    _cache.clear();
    _order.clear();
  }
}
