import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/data/bookmark_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('toggle adds and removes bookmark per task', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = BookmarkStore(prefs);
    expect(store.load('t1'), isEmpty);
    await store.toggle('t1', 'm1');
    await store.toggle('t1', 'm2');
    await store.toggle('t2', 'm3');
    expect(store.load('t1'), ['m1', 'm2']);
    expect(store.isBookmarked('t1', 'm1'), isTrue);
    expect(store.load('t2'), ['m3']);
    await store.toggle('t1', 'm1');
    expect(store.load('t1'), ['m2']);
  });
}
